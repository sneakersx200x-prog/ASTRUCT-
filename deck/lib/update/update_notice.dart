import 'dart:async';

import 'package:flutter/material.dart';

import '../app_version.dart';
import '../diagnostics/app_log.dart';
import '../diagnostics/crash_log.dart';
import 'package:astruct/l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'apk_download.dart';
import 'download_report.dart';
import 'install_apk.dart';
import 'release_check.dart';
import 'release_manifest.dart';
import 'update_gate.dart';

/// How the notice fetches, injected so the states can be tested without a
/// network and without a phone.
typedef ApkDownloader = Future<DownloadResult> Function(
  String url, {
  required void Function(int received, int total) onProgress,
  String expectedSha256,
  int expectedSize,
});

typedef ApkInstaller = Future<InstallOutcome> Function(String path);

/// Whether the file about to be handed to the installer is still the published
/// one. Injected so a test can stand in for a phone's cache.
typedef ApkVerifier = Future<bool> Function(String path);

/// Opens the release page, for the person who will not let this app install
/// anything. A browser download is the route every phone understands.
typedef PageOpener = Future<bool> Function(String url);

/// How the gate puts a notice on screen, so a test can stand in for it.
typedef UpdateNoticeBuilder = Future<void> Function(
  BuildContext context,
  UpdateOffer offer,
);

enum _Phase { offer, downloading, ready, needsPermission, failed }

/// The update notice, and the update itself.
///
/// It downloads the APK inside the app, with a bar that moves, and hands the
/// file to Android's installer. One tap is left for him, at the install screen,
/// and that tap is the platform: no ordinary app installs itself.
///
/// The way out is deliberate. Before the file is on the phone the notice has no
/// cancel - an update is the one thing the app insists on - and once it is
/// downloaded, or once the download failed, or once Android is waiting on a
/// permission, the notice can be dismissed: a gate the app cannot satisfy would
/// leave him with an app he cannot use.
class UpdateNotice extends StatefulWidget {
  const UpdateNotice({
    super.key,
    required this.release,
    this.downloadedPath,
    this.download,
    this.install,
    this.verify,
    this.openSettings,
    this.openPage,
    this.onClosed,
  });

  final ReleaseInfo release;

  /// The file an earlier attempt already downloaded and that still matches the
  /// published hash. When it is here the notice opens on Install instead of
  /// asking him to download the same 25 MB again.
  final String? downloadedPath;
  final ApkDownloader? download;
  final ApkInstaller? install;

  /// Checked again at the moment the installer is opened, not only when the
  /// bytes arrived: the cache is a place a file can change in.
  final ApkVerifier? verify;
  final Future<bool> Function()? openSettings;
  final PageOpener? openPage;

  /// Called when the notice closes without an install, with the version stamp.
  final void Function(String stamp)? onClosed;

  @override
  State<UpdateNotice> createState() => UpdateNoticeState();
}

class UpdateNoticeState extends State<UpdateNotice> {
  late _Phase _phase = widget.downloadedPath == null
      ? _Phase.offer
      : _Phase.ready;
  int _received = 0;
  int _total = 0;
  late String? _path = widget.downloadedPath;
  DownloadResult? _failure;

  /// Bumped on every attempt, so a download that finishes after a newer one
  /// started cannot write over the newer one's state.
  int _attempt = 0;

  /// Gives up on a download that has stopped moving, so the notice cannot sit
  /// on a bar that never moves with no way out.
  Timer? _stall;

  /// What the notice is doing, for a test that reads the state instead of the
  /// pixels.
  String get phase => _phase.name;

  ApkDownloader get _download => widget.download ?? downloadApk;

  ApkInstaller get _install => widget.install ?? installApk;

  ApkVerifier get _verify => widget.verify ?? _publishedStill;

  Future<bool> _publishedStill(String path) => apkMatches(
    path,
    sha256: widget.release.sha256,
    size: widget.release.size,
  );

  @override
  void initState() {
    super.initState();
    // The download starts by itself, so the one thing left for him to do is the
    // one thing the platform requires: the tap on Android's install screen. A
    // notice that asks him to press Download and then Install asks twice for
    // what he already said by opening the app.
    if (_phase == _Phase.offer && widget.release.hasVerifiableDigest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _phase == _Phase.offer) _startDownload();
      });
    }
  }

  Future<bool> Function() get _openSettings =>
      widget.openSettings ?? openInstallPermissionSettings;

  PageOpener get _openPage => widget.openPage ?? openReleasePage;

  @override
  void dispose() {
    _stall?.cancel();
    super.dispose();
  }

  Future<void> _startDownload() async {
    final attempt = ++_attempt;
    _stall?.cancel();
    setState(() {
      _phase = _Phase.downloading;
      _received = 0;
      _total = 0;
      _failure = null;
    });
    _armStall(attempt);
    final result = await _download(
      widget.release.downloadUrl,
      expectedSha256: widget.release.sha256,
      expectedSize: widget.release.size,
      onProgress: (received, total) {
        if (!mounted || _attempt != attempt) return;
        // The timer is a stall detector, not a deadline: every byte that lands
        // gives the download another ninety seconds. A 31 MB file on a slow
        // connection takes minutes and is not stuck, and a timer that never
        // reset would kill it while the bar was still moving.
        _armStall(attempt);
        setState(() {
          _received = received;
          _total = total;
        });
      },
    );
    if (!mounted || _attempt != attempt) return;
    _stall?.cancel();
    if (!result.ok) {
      _record(result.failure, result.detail);
      setState(() {
        _phase = _Phase.failed;
        _failure = result;
      });
      return;
    }
    _path = result.path;
    setState(() => _phase = _Phase.ready);
  }

  /// Gives up when no bytes have arrived for ninety seconds.
  ///
  /// A fire ends the attempt as well as the screen: the downloader cannot be
  /// stopped from here, so its completion is disowned (`_attempt` moves on) and
  /// can neither install nor draw over the failure he is looking at.
  void _armStall(int attempt) {
    _stall?.cancel();
    _stall = Timer(const Duration(seconds: 90), () {
      if (!mounted || _attempt != attempt) return;
      _attempt++;
      setState(() {
        _phase = _Phase.failed;
        _failure = const DownloadResult.failed(
          DownloadFailure.noNetwork,
          'no progress for 90 s',
        );
      });
    });
  }

  Future<void> _handToInstaller() async {
    final path = _path;
    if (path == null) return;
    // The last check before the last door. The file has been in the phone's
    // cache since it arrived; a file that changed in there is not opened.
    if (widget.release.hasVerifiableDigest && !await _verify(path)) {
      if (!mounted) return;
      _record(DownloadFailure.corrupt, 'the file changed before the install');
      setState(() {
        _phase = _Phase.failed;
        _failure = const DownloadResult.failed(
          DownloadFailure.corrupt,
          'the file changed before the install',
        );
      });
      return;
    }
    if (!mounted) return;
    final outcome = await _install(path);
    if (!mounted) return;
    switch (outcome) {
      case InstallOutcome.started:
        setState(() => _phase = _Phase.ready);
      case InstallOutcome.needsPermission:
        setState(() => _phase = _Phase.needsPermission);
      case InstallOutcome.noInstaller:
      case InstallOutcome.failed:
        _record(DownloadFailure.unsupported, 'the installer did not open');
        setState(() {
          _phase = _Phase.failed;
          _failure = const DownloadResult.failed(DownloadFailure.unsupported);
        });
    }
  }

  /// One line per failure, in the words a reader can act on.
  ///
  /// "the update failed" is not something anyone can fix. The reasons are kept
  /// apart on purpose - a digest that does not match, a file that stopped short,
  /// a release with no digest at all and a server that answered 404 are four
  /// different problems, and a phone in his hand is the only place they show up.
  void _record(DownloadFailure failure, String detail) {
    final String reason = downloadFailureReason(failure);
    final String line = detail.isEmpty ? reason : '$reason ($detail)';
    AppLog.add('update download: $line');
    CrashLog.record('update download failed: $line', null, kind: 'update');
  }

  Future<void> _askForPermission() async {
    await _openSettings();
    if (!mounted) return;
    setState(() => _phase = _Phase.ready);
  }

  void _close() {
    widget.onClosed?.call(widget.release.stamp);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    // The notice is a gate before the file is on the phone and a way out after:
    // once it is downloaded, or the download failed, or Android is waiting on a
    // permission, there has to be something to close it with. A release with no
    // usable hash is the one state where the only button is Close.
    final bool canLeave = widget.release.hasVerifiableDigest &&
        (_phase == _Phase.ready ||
            _phase == _Phase.needsPermission ||
            _phase == _Phase.failed);
    return Dialog(
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: t.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _title(ar),
                style: ts(context, size: 16, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                uiTextf('You have {0} · New {1}', <String>[
                  installedStamp,
                  'v${widget.release.stamp}',
                ], ar: ar),
                style: ts(context, size: 11.5, color: t.muted),
              ),
              if (_sentence(ar).isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(_sentence(ar), style: ts(context, size: 12, color: t.text)),
              ],
              if (_phase == _Phase.downloading) ...<Widget>[
                const SizedBox(height: 14),
                _progress(t, ar),
              ],
              if (_phase == _Phase.failed && _reason(ar).isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _reason(ar),
                  style: ts(context, size: 12, color: t.warn),
                ),
              ],
              // The downloader's own words, on screen. A user does not send a
              // log; if the cause is not on the screen it may as well not exist.
              if (_phase == _Phase.failed && _detail().isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  _detail(),
                  style: ts(context, size: 10, color: t.muted),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              // When Android is in the way, the same APK is on the release page
              // and a browser can fetch it. This is the way out that needs no
              // permission from anybody.
              if (_pageOffered()) ...<Widget>[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => _openPage(widget.release.pageUrl),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    uiText('Download from the page', ar: ar),
                    style: ts(context, size: 12, weight: FontWeight.w600),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // A wrap and not a row: "Open settings to allow install" is a
              // long label, and in Arabic it is longer. Two buttons that do not
              // fit are two buttons he cannot press.
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  if (canLeave)
                    TextButton(
                      onPressed: _close,
                      child: Text(
                        uiText('Later', ar: ar),
                        style: ts(context, size: 12.5, color: t.muted),
                      ),
                    ),
                  FilledButton(
                    onPressed: _confirmAction(),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.inverse,
                      foregroundColor: t.onInverse,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      _confirmLabel(ar),
                      style: ts(
                        context,
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: t.onInverse,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The heading. It says what the notice is now, not what it was when it
  /// opened: a file that is already on the phone is ready, and a heading that
  /// still says "available" over a finished download reads as a download that
  /// never finished.
  String _title(bool ar) => _phase == _Phase.ready
      ? uiText('Update ready', ar: ar)
      : uiText('Update available', ar: ar);

  /// True in the two states where the phone, not the download, is what stopped
  /// the update: Android will not install from this app, or the installer would
  /// not open.
  bool _pageOffered() =>
      widget.release.pageUrl.isNotEmpty &&
      (_phase == _Phase.needsPermission ||
          (_phase == _Phase.failed && _failedAtTheInstall()));

  /// One state keeps a sentence, and it is not an explanation: a release
  /// published without a usable digest cannot be downloaded or installed at
  /// all, and the button there is Close. A dead end with no reason is the one
  /// thing worse than a paragraph.
  String _sentence(bool ar) {
    if (!widget.release.hasVerifiableDigest) {
      return uiText(
        'This release was published without a usable hash, so it will not be '
        'downloaded or installed.',
        ar: ar,
      );
    }
    return '';
  }

  String _confirmLabel(bool ar) {
    if (!widget.release.hasVerifiableDigest) return uiText('Close', ar: ar);
    switch (_phase) {
      case _Phase.offer:
        return uiText('Install', ar: ar);
      // The button says what the bar says: a dead button with no number on it
      // reads as a hang.
      case _Phase.downloading:
        return _total > 0
            ? uiTextf('Downloading… {0}', <String>[
                '${(_received / _total * 100).round()}%',
              ], ar: ar)
            : uiText('Downloading…', ar: ar);
      case _Phase.ready:
        return uiText('Install', ar: ar);
      // Why the button opens a settings screen instead of installing: in the
      // label, because there is no paragraph left to say it in.
      case _Phase.needsPermission:
        return uiText('Open settings to allow install', ar: ar);
      case _Phase.failed:
        return uiText('Retry', ar: ar);
    }
  }

  VoidCallback? _confirmAction() {
    if (!widget.release.hasVerifiableDigest) return _close;
    switch (_phase) {
      case _Phase.offer:
      case _Phase.failed:
        return _startDownload;
      case _Phase.downloading:
        return null;
      case _Phase.ready:
        return _handToInstaller;
      case _Phase.needsPermission:
        return _askForPermission;
    }
  }

  /// True when the file arrived and the phone would not open the install
  /// screen, which is a different sentence from a download that stopped.
  bool _failedAtTheInstall() =>
      _failure?.failure == DownloadFailure.unsupported;

  /// The cause, on its own line under the version. Empty when the sentence
  /// already said it.
  String _reason(bool ar) {
    if (_failedAtTheInstall()) return '';
    if (_failure?.failure == DownloadFailure.corrupt) return '';
    if (_failure?.failure == DownloadFailure.size) return '';
    if (_failure?.failure == DownloadFailure.unverified) return '';
    switch (_failure?.failure ?? DownloadFailure.server) {
      case DownloadFailure.noNetwork:
        return uiText('No connection.', ar: ar);
      case DownloadFailure.notFound:
        return uiText('The release file is not there.', ar: ar);
      case DownloadFailure.disk:
        return uiText('No room on the phone for it.', ar: ar);
      case DownloadFailure.write:
        return uiText('The file could not be written.', ar: ar);
      case DownloadFailure.server:
      case DownloadFailure.none:
        return uiText('The server answered with an error.', ar: ar);
      case DownloadFailure.unsupported:
      case DownloadFailure.corrupt:
      case DownloadFailure.size:
      case DownloadFailure.unverified:
        return '';
    }
  }

  /// The downloader's own words, when they say more than the sentence.
  ///
  /// A hash and a byte count are how a developer reads a failure; he asked for
  /// one sentence instead, so the two failures a person can do something about
  /// (a file that did not arrive, a file that arrived wrong) say their sentence
  /// and keep the digest off the screen. It is still in the log.
  String _detail() {
    if (_failure?.failure == DownloadFailure.corrupt ||
        _failure?.failure == DownloadFailure.size) {
      return '';
    }
    final text = (_failure?.detail ?? '').trim();
    return text;
  }

  Widget _progress(AppTokens t, bool ar) {
    final double? fraction =
        _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    final String percent =
        _total > 0 ? '${(fraction! * 100).round()}%' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            backgroundColor: t.surfaceAlt,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          percent.isEmpty
              ? uiText('Starting the download…', ar: ar)
              // The percentage first, because that is the number he asked for;
              // the sizes follow so a slow connection can be read too.
              : uiTextf('{0} · {1} of {2}', <String>[
                  percent,
                  _mb(_received),
                  _mb(_total),
                ], ar: ar),
          style: ts(context, size: 11, color: t.muted),
        ),
      ],
    );
  }

  /// Bytes as the phone's own storage screen would write them.
  String _mb(int bytes) {
    final double mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(mb >= 10 ? 0 : 1)} MB';
  }
}

/// Puts the notice on screen and waits for it to close.
Future<void> showUpdateNotice(
  BuildContext context,
  UpdateOffer offer, {
  ApkDownloader? download,
  ApkInstaller? install,
  Future<bool> Function()? openSettings,
  PageOpener? openPage,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => UpdateNotice(
      release: offer.release,
      downloadedPath: offer.downloadedPath,
      download: download,
      install: install,
      openSettings: openSettings,
      openPage: openPage,
    ),
  );
}

/// What a failed check says, in the reader's language.
///
/// The reason is the phone's own word for what happened (see [CheckFailure]);
/// this turns it into the few a person can act on. An unknown reason still gets
/// a sentence: "the app does not know why" is the truth, and it is better than a
/// blank.
String failureWord(String? reason, {required bool ar}) => uiText(
  switch (reason) {
    CheckFailure.noNetwork => 'no connection',
    CheckFailure.timeout => 'the server did not answer in time',
    CheckFailure.notFound => 'the releases page is not there',
    CheckFailure.server => 'the server answered with an error',
    CheckFailure.malformed => 'the answer was not one the app can read',
    CheckFailure.noAsset => 'the release is published without its file',
    CheckFailure.unsupported => 'this build cannot ask',
    CheckFailure.noVersion => 'the app could not read its own version',
    _ => 'the reason is not known',
  },
  ar: ar,
);

/// The one line the app says when it could not find out whether there is an
/// update.
///
/// Silence has to mean "you are on the newest build", so a failed check cannot
/// be silent too. It says what it could not do, why, and which build he is on,
/// and it leaves by itself: it is news, not a task, so there is no button to
/// press. [UpdateGate] decides when this is said, once per streak.
void showUpdateCheckFailed(BuildContext context, String reason) {
  final bool ar = context.isAr;
  final String sentence = uiTextf(
    'Could not check for updates: {0} · you are on {1}',
    <String>[failureWord(reason, ar: ar), installedStamp],
    ar: ar,
  );
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text(sentence), duration: const Duration(seconds: 9)),
  );
}
