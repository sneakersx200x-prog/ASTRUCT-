// What the app says when it could not find out whether there is an update.
//
// The rule these tests pin is one sentence: silence means "you are on the
// newest build", so a check that failed has to say so, once, with its reason and
// the build the phone is on. A failure that reads as silence is how a phone
// stays on an old build with nobody knowing.
import 'dart:io';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/crash_log.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/update/check_log.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/release_source.dart';
import 'package:astruct/update/update_gate.dart';
import 'package:astruct/update/update_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ReleaseInfo _release(String tag) => ReleaseInfo(
  version: tagVersion(tag),
  build: parseBuild(tag),
  downloadUrl: 'https://example.test/astruct.apk',
  sha256: 'd' * 64,
  size: 1024,
);

ReleaseCheck _ok(String tag) => ReleaseCheck.ok(_release(tag));

LastCheck _line(DateTime at, {required bool ok, String? failure}) => LastCheck(
  at: at,
  ok: ok,
  failure: failure,
  version: ok ? '1.0.0' : null,
  source: 'app',
);

void main() {
  setUp(UpdateGate.resetForTest);
  tearDown(UpdateGate.resetForTest);

  final DateTime now = DateTime.utc(2026, 12, 28, 12);

  group('how often the line is said', () {
    test('nothing to say after a check that worked', () {
      expect(
        UpdateGate.failureLineDue(<LastCheck>[
          _line(now.subtract(const Duration(hours: 5)), ok: true),
        ]),
        isFalse,
      );
    });

    test('said once, on the first failure after one that worked', () {
      expect(
        UpdateGate.failureLineDue(<LastCheck>[
          _line(now.subtract(const Duration(hours: 5)), ok: true),
          _line(now, ok: false, failure: CheckFailure.server),
        ]),
        isTrue,
      );
    });

    test('two failures in a row are one line, not two', () {
      expect(
        UpdateGate.failureLineDue(<LastCheck>[
          _line(now.subtract(const Duration(hours: 5)), ok: true),
          _line(now.subtract(const Duration(hours: 3)), ok: false,
              failure: CheckFailure.server),
          _line(now, ok: false, failure: CheckFailure.server),
        ]),
        isFalse,
        reason: 'the streak was already said',
      );
    });

    test('a check that worked starts the next streak', () {
      expect(
        UpdateGate.failureLineDue(<LastCheck>[
          _line(now.subtract(const Duration(hours: 9)), ok: false,
              failure: CheckFailure.timeout),
          _line(now.subtract(const Duration(hours: 6)), ok: true),
          _line(now, ok: false, failure: CheckFailure.noNetwork),
        ]),
        isTrue,
      );
    });

    test('a failure the background alarm wrote does not swallow the line',
        () {
      final List<LastCheck> log = <LastCheck>[
        _line(now.subtract(const Duration(hours: 5)), ok: true),
        LastCheck(
          at: now.subtract(const Duration(hours: 1)),
          ok: false,
          failure: CheckFailure.server,
          source: 'bg',
        ),
        _line(now, ok: false, failure: CheckFailure.server),
      ];
      expect(UpdateGate.failureLineDue(log), isTrue);
    });
  });

  group('the answer the phone heard', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('update-line-test');
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a check that found nothing carries its reason, not just null',
        () async {
      final CheckOutcome? outcome = await UpdateGate.checkWithAnswer(
        logPath: dir.path,
        ask: () async => const ReleaseCheck.failed(CheckFailure.server),
      );
      expect(outcome, isNotNull);
      expect(outcome!.offer, isNull);
      expect(outcome.failed, isTrue);
      expect(outcome.failure, CheckFailure.server);
    });

    test('a check that worked and found no update is not a failure', () async {
      final CheckOutcome? outcome = await UpdateGate.checkWithAnswer(
        logPath: dir.path,
        ask: () async => _ok('v1.0.0+47'),
      );
      expect(outcome!.offer, isNull);
      expect(outcome.failed, isFalse);
    });

    test('a server error is retried in two hours, not a day', () {
      final LastCheck failed = LastCheck(
        at: now.subtract(const Duration(hours: 2, minutes: 5)),
        ok: false,
        failure: CheckFailure.server,
      );
      expect(UpdateGate.checkDue(failed, now), isTrue);
      expect(
        UpdateGate.checkDue(
          LastCheck(
            at: now.subtract(const Duration(minutes: 30)),
            ok: false,
            failure: CheckFailure.server,
          ),
          now,
        ),
        isFalse,
        reason: 'a half hour is not a retry loop, and not yet two hours',
      );
    });

    test('a release published without its file says so, not "malformed"',
        () async {
      const String body = '{"tag_name":"v9.0.0+99","assets":[]}';
      expect(latestReleaseHasNoApk(body), isTrue);
      final ReleaseCheck check = await checkForLatestRelease(
        fetch: (String url, Duration timeout) async =>
            const FetchBody.answer(body),
      );
      expect(check.failure, CheckFailure.noAsset);
      expect(
        failureWord(CheckFailure.noAsset, ar: false),
        'the release is published without its file',
      );
      expect(
        failureWord(CheckFailure.noAsset, ar: true),
        'الإصدار منشور من غير ملف',
      );
    });
  });

  group('a feed with nothing published', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('update-none-test');
      CrashLog.overridePath = '${dir.path}/faults.txt';
    });

    tearDown(() {
      CrashLog.overridePath = null;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a 404 from releases/latest is "no release", not a failure', () async {
      final ReleaseCheck check = await checkForLatestRelease(
        fetch: (String url, Duration timeout) async =>
            const FetchBody.failed(CheckFailure.notFound),
      );
      expect(check.noRelease, isTrue);
      expect(check.isFailure, isFalse,
          reason: 'a repository holding only prereleases answers 404');
      expect(check.release, isNull);
    });

    test('it is recorded as a fact, and nothing is said on screen', () async {
      final int faultsBefore =
          CrashLog.recent.where((CrashEntry e) => e.kind == 'update').length;
      final CheckOutcome? outcome = await UpdateGate.checkWithAnswer(
        logPath: dir.path,
        ask: () async => const ReleaseCheck.noRelease(),
      );
      expect(outcome, isNotNull);
      expect(outcome!.failed, isFalse, reason: 'this is not a failed check');
      expect(outcome.offer, isNull);

      final List<LastCheck> log = await CheckLog.readAll(intoPath: dir.path);
      expect(log, hasLength(1));
      expect(log.single.ok, isTrue);
      expect(log.single.noRelease, isTrue);
      expect(log.single.failure, isNull);
      expect(UpdateGate.failureLineDue(log), isFalse,
          reason: 'silence means "you are on the newest build"');
      expect(
        CrashLog.recent.where((CrashEntry e) => e.kind == 'update').length,
        faultsBefore,
        reason: 'nothing is published is not a fault',
      );
    });

    test('once a day, not once a launch', () async {
      var asked = 0;
      Future<ReleaseCheck> ask() async {
        asked++;
        return const ReleaseCheck.noRelease();
      }

      await UpdateGate.checkWithAnswer(logPath: dir.path, ask: ask);
      final CheckOutcome? second =
          await UpdateGate.checkWithAnswer(logPath: dir.path, ask: ask);

      expect(second, isNull, reason: 'the day is spent by the first answer');
      expect(asked, 1);
      expect(await CheckLog.readAll(intoPath: dir.path), hasLength(1));
    });
  });

  group('what he reads', () {
    testWidgets('a failed check puts one line on screen, with the reason',
        (WidgetTester tester) async {
      // The app always has an AppScope above the navigator: the line reads the
      // language from it, the same way the notice does.
      await tester.pumpWidget(
        AppScope(
          state: AppState(),
          child: const MaterialApp(home: Scaffold(body: SizedBox.shrink())),
        ),
      );
      final BuildContext context = tester.element(find.byType(Scaffold));
      showUpdateCheckFailed(context, CheckFailure.noNetwork);
      await tester.pump();

      final Finder snack = find.byType(SnackBar);
      expect(snack, findsOneWidget);
      final String text =
          ((tester.widget<SnackBar>(snack).content as Text).data) ?? '';
      expect(text, contains('Could not check for updates'));
      expect(text, contains('no connection'));
      expect(text, contains('build $kAppBuild'));
      expect(
        find.byType(TextButton),
        findsNothing,
        reason: 'it is news, not a task: no button to press',
      );
    });
  });
}
