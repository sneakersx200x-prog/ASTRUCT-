import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app_version.dart';
import '../diagnostics/app_log.dart';
import '../diagnostics/crash_log.dart';
import 'apk_download.dart';
import 'check_log.dart';
import 'install_apk.dart';
import 'release_check.dart';
import 'release_manifest.dart';
import 'release_source.dart';
import 'update_notice.dart';

/// How the gate asks the network, so a test can answer for it.
typedef ReleaseCheckFn = Future<ReleaseCheck> Function();

/// How the app says it could not find out whether there is an update, so a test
/// can answer for it.
typedef UpdateCheckFailedBuilder = void Function(
  BuildContext context,
  String reason,
);

/// A release the phone does not have, and the file an earlier attempt already
/// downloaded when it still matches the published hash.
class UpdateOffer {
  const UpdateOffer(this.release, {this.downloadedPath});

  final ReleaseInfo release;
  final String? downloadedPath;
}

/// What the phone heard, not only what it has to offer.
///
/// [offer] answers "is there something to install"; [result] answers "what did
/// the check say". The two are not the same answer, and the difference is the
/// whole point: a release that is not newer and a check that never reached the
/// server both leave [offer] null, and only the second one means the app does
/// not know. Collapsing them is how "no update ever appears again" looks
/// exactly like "there is no update".
class CheckOutcome {
  const CheckOutcome(this.result, this.offer);

  final ReleaseCheck result;
  final UpdateOffer? offer;

  /// True when the check did not find out what the newest release is. A feed
  /// that answered "nothing published" did find out, so it is not this.
  bool get failed => result.isFailure;

  /// Why it did not, when it did not. See [CheckFailure].
  String? get failure => result.failure;
}

/// The check inside the app, and the notice it can put in front of him.
///
/// It runs twice, and only twice: once when the app opens, and once when it
/// comes back from the background. It never holds the app up while it waits -
/// the splash and the home screen are already there when the answer comes back -
/// and when there is no answer at all, nothing happens beyond a line in the log.
///
/// The decision is separate from the drawing ([check] answers what has to be
/// shown, [checkAtLaunch] shows it), so the rules can be read without a phone,
/// a network or a release being published.
///
/// The background half lives on the Android side: a scheduled alarm asks the
/// same question while the app is closed and posts a notification. Both read the
/// same release, and both write the same one-line record, so they cannot
/// disagree and the app can say afterwards which of them found nothing and why.
class UpdateGate {
  const UpdateGate._();

  /// A check is in the network right now.
  static bool _running = false;

  /// The notice is on screen. A second one would stack on top of it.
  static bool _noticeUp = false;

  /// When the last check finished, whatever it found.
  static DateTime? _lastFinishedAt;

  /// The version whose notice he closed in this run of the app. The notice
  /// comes back at the next launch - the app does have to say it - but not
  /// because he switched to another app for a minute.
  static String? _dismissedVersion;

  /// How long after an answer a return to the foreground is not a new question.
  static const Duration resumeGap = Duration(seconds: 30);

  /// The shortest gap between two checks on this phone, from either half of
  /// the check. His data is limited and the release list does not change every
  /// hour: one question a day is the whole budget, and it is the same day the
  /// alarm keeps.
  ///
  /// The one exception is an attempt that never reached the server. A phone
  /// with no signal, or one that timed out, spent nothing, so it is allowed
  /// another try sooner rather than being silent for a day because it was in a
  /// lift when the app opened.
  static const Duration checkInterval = Duration(hours: 24);

  /// How soon a phone whose last attempt never reached the network may ask
  /// again. No bytes were spent on that attempt; this is only long enough that
  /// a launch loop cannot turn into a request loop.
  static const Duration offlineRetryGap = Duration(minutes: 15);

  /// How soon a phone whose check reached the server and got nothing usable may
  /// ask again. Two hours, not a day: a 500 at launch is not the news that
  /// there is no update, and a day of waiting for the next try is a day of not
  /// knowing whether the build on his phone is the newest one.
  static const Duration failedRetryGap = Duration(hours: 2);

  /// Whether a check is allowed now, given the last one.
  ///
  /// The record is the one line both halves write (`check_log.dart`), so a
  /// background check an hour ago also holds back the in-app one: the rule is
  /// about the phone's data, not about which half asked.
  static bool checkDue(
    LastCheck? last,
    DateTime now, {
    Duration interval = checkInterval,
    Duration offlineRetry = offlineRetryGap,
  }) {
    if (last == null) return true;
    final age = now.difference(last.at);
    // A clock that moved backwards (a time zone change, a phone whose date was
    // set wrong) must not lock the check out for ever.
    if (age.isNegative) return true;
    if (!last.ok) {
      final offline =
          last.failure == CheckFailure.noNetwork ||
          last.failure == CheckFailure.timeout;
      return age >= (offline ? offlineRetry : failedRetryGap);
    }
    return age >= interval;
  }

  /// Whether this answer is one the app has to put in front of him.
  ///
  /// Three things can make it no: an answer the app could not read, a release
  /// that is not newer than the build on the phone - the common case, every
  /// launch after an update - and a version he already closed the notice on in
  /// this run of the app. A notice about the version he is already running is
  /// the one failure that would make the notice worthless.
  static bool noticeDue(
    ReleaseCheck result, {
    String installedVersion = kAppVersion,
    int installedBuild = kAppBuild,
    String? dismissed,
  }) {
    final latest = result.release;
    if (latest == null) return false;
    if (!isNewerRelease(
      latest.version,
      installedVersion,
      latestBuild: latest.build,
      installedBuild: installedBuild,
    )) {
      return false;
    }
    if (latest.stamp == dismissed) return false;
    return true;
  }

  /// Asks what the newest release is, records the answer, and returns what the
  /// app has to show - null when it has to show nothing.
  ///
  /// [ask] is the seam a test answers through. [logPath] is the folder the
  /// check record is written to, so the budget rule can be exercised without a
  /// phone.
  static Future<UpdateOffer?> check({
    ReleaseCheckFn? ask,
    String? logPath,
    bool onResume = false,
    DateTime Function()? clock,
  }) async {
    final CheckOutcome? outcome = await checkWithAnswer(
      ask: ask,
      logPath: logPath,
      onResume: onResume,
      clock: clock,
    );
    return outcome?.offer;
  }

  /// The same check, with the answer the phone got as well as the offer.
  ///
  /// Null when the check did not run at all: the budget is spent, another check
  /// is in the network, a notice is on screen, or the app just came back from
  /// the background a moment after an answer.
  static Future<CheckOutcome?> checkWithAnswer({
    ReleaseCheckFn? ask,
    String? logPath,
    bool onResume = false,
    DateTime Function()? clock,
  }) async {
    final now = clock ?? DateTime.now;
    if (_running || _noticeUp) return null;
    if (onResume) {
      final last = _lastFinishedAt;
      if (last != null && now().difference(last) < resumeGap) return null;
    }
    // The phone's budget, before anything goes on the network: the newest line
    // in the log, whichever half wrote it. A launch an hour after the alarm
    // checked asks nothing.
    if (!checkDue(await CheckLog.read(intoPath: logPath), now())) return null;
    _running = true;
    try {
      return await _run(
        ask ?? checkForLatestRelease,
        logPath: logPath,
        clock: clock,
      );
    } finally {
      _running = false;
      _lastFinishedAt = now();
    }
  }

  /// Whether the "I could not check" line has to be said now.
  ///
  /// Once per streak: the first failed launch check after one that worked, and
  /// not the ones after it. A line on every launch is a line he learns to
  /// ignore, and no line at all is the silence this exists to break. Only the
  /// launch half's own lines are counted: the background alarm writes to the
  /// same file, and a failure there must not swallow the one line the app says.
  static bool failureLineDue(List<LastCheck> log) {
    final List<LastCheck> mine = <LastCheck>[
      for (final LastCheck l in log)
        if (l.source == null || l.source == 'app') l,
    ];
    if (mine.isEmpty || mine.last.ok) return false;
    int streak = 0;
    for (int i = mine.length - 1; i >= 0 && !mine[i].ok; i--) {
      streak++;
    }
    return streak == 1;
  }

  static Future<CheckOutcome> _run(
    ReleaseCheckFn ask, {
    String? logPath,
    DateTime Function()? clock,
  }) async {
    final result = await ask();
    // Written before anything is shown, so the trail exists even when the
    // notice is about to take the app away.
    await CheckLog.record(result, intoPath: logPath, clock: clock);
    final latest = result.release;
    if (latest == null && result.noRelease) {
      // The feed answered and nothing is published: the check log has the line,
      // and there is no fault to record. A fault record for a repository that
      // has not published yet would cry wolf on every launch between rounds.
      AppLog.add('update check: ${CheckLog.noReleaseDetail}');
      return CheckOutcome(result, null);
    }
    if (latest == null) {
      // A check that found nothing is not a fault, but a check that keeps
      // finding nothing is the one failure nobody can see: "no update ever
      // appears again" looks exactly like "there is no update". So the reason
      // goes into the fault record as well as the check log, where the
      // diagnostics screen reads it.
      final String reason = result.failure ?? 'unknown';
      AppLog.add('update check: $reason');
      CrashLog.record('update check failed: $reason', null, kind: 'update');
      return CheckOutcome(result, null);
    }
    if (!noticeDue(result, dismissed: _dismissedVersion)) {
      // Nothing to offer this build, so a file an earlier attempt left is not an
      // update for it.
      unawaited(clearDownloadedApks());
      return CheckOutcome(result, null);
    }
    // A file an earlier attempt downloaded is reused when it still matches the
    // published hash. His connection is not free, and closing the app before
    // installing should not cost him the same 25 MB twice. A file that no longer
    // matches is deleted here rather than offered.
    final ready = await verifiedApk(latest.sha256, expectedSize: latest.size);
    unawaited(clearDownloadedApks(keep: ready));
    return CheckOutcome(result, UpdateOffer(latest, downloadedPath: ready));
  }

  /// The launch half: asks, then puts the notice in front of him when there is
  /// something to say.
  ///
  /// It waits for the navigator to be there rather than assuming it - the check
  /// is fired from `main` before the first frame, and a notice that arrives
  /// before the app has a screen would be dropped in silence.
  static Future<void> checkAtLaunch(
    GlobalKey<NavigatorState> navigator, {
    ReleaseCheckFn? ask,
    String? logPath,
    bool onResume = false,
    UpdateNoticeBuilder? show,
    UpdateCheckFailedBuilder? showFailed,
  }) async {
    final CheckOutcome? outcome =
        await checkWithAnswer(ask: ask, logPath: logPath, onResume: onResume);
    if (outcome == null) return;
    final UpdateOffer? offer = outcome.offer;
    if (offer == null) {
      // Nothing to install. That is either "he is on the newest build" or "the
      // phone did not find out", and the two must not read the same from the
      // outside: silence means up to date, so a failure has to say so once.
      if (!outcome.failed) return;
      if (!failureLineDue(await CheckLog.readAll(intoPath: logPath))) return;
      final BuildContext? failedContext = await _contextFor(navigator);
      if (failedContext == null) return;
      (showFailed ?? showUpdateCheckFailed)(
        failedContext,
        outcome.failure ?? 'unknown',
      );
      return;
    }
    final context = await _contextFor(navigator);
    if (context == null) return;
    _noticeUp = true;
    try {
      await (show ?? showUpdateNotice)(context, offer);
    } finally {
      _noticeUp = false;
    }
    // Anything that closes the notice is a refusal, whichever way he did it: the
    // button, the back gesture or the barrier. It is what stops the notification
    // for this version, and it keeps the notice off a resume in this same run. A
    // successful install never returns here: the system installer takes the app
    // away.
    _dismissedVersion = offer.release.stamp;
    await recordDeclinedVersion(offer.release.stamp);
  }

  /// The navigator's context, once the app has one. Ten seconds is longer than
  /// a splash, and a phone that never gets there gets no notice rather than a
  /// crash.
  static Future<BuildContext?> _contextFor(
    GlobalKey<NavigatorState> navigator, {
    Duration wait = const Duration(seconds: 10),
    Duration step = const Duration(milliseconds: 100),
  }) async {
    final deadline = DateTime.now().add(wait);
    while (DateTime.now().isBefore(deadline)) {
      final context = navigator.currentContext;
      if (context != null && context.mounted) return context;
      await Future<void>.delayed(step);
    }
    return null;
  }

  /// For a test that ran a check: forget it, so the next case starts clean.
  @visibleForTesting
  static void resetForTest() {
    _running = false;
    _noticeUp = false;
    _lastFinishedAt = null;
    _dismissedVersion = null;
  }
}
