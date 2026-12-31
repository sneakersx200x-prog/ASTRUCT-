import 'dart:io';

import 'package:astruct/diagnostics/crash_log.dart';
import 'package:astruct/update/check_log.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/update_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules that decide whether the phone asks, and whether he is told.
///
/// Both halves of the check spend his data, so the budget is a rule with a
/// number on it and not a feeling: one question a day, and an attempt that
/// never reached the server may try again after fifteen minutes because it
/// spent nothing.
ReleaseInfo _release(String tag) => ReleaseInfo(
  version: tagVersion(tag),
  build: parseBuild(tag),
  downloadUrl: 'https://example.test/astruct.apk',
  sha256: 'd' * 64,
  size: 1024,
);

ReleaseCheck _ok(String tag) => ReleaseCheck.ok(_release(tag));

void main() {
  setUp(UpdateGate.resetForTest);
  tearDown(UpdateGate.resetForTest);

  group('the budget', () {
    final DateTime now = DateTime.utc(2026, 12, 27, 12);

    test('a phone that has never checked asks', () {
      expect(UpdateGate.checkDue(null, now), isTrue);
    });

    test('a check an hour ago holds the next one back for the day', () {
      final LastCheck last =
          LastCheck(at: now.subtract(const Duration(hours: 1)), ok: true);
      expect(UpdateGate.checkDue(last, now), isFalse);
      expect(
        UpdateGate.checkDue(
          LastCheck(at: now.subtract(const Duration(hours: 25)), ok: true),
          now,
        ),
        isTrue,
      );
    });

    test('an attempt that never reached the server may try again sooner', () {
      final LastCheck offline = LastCheck(
        at: now.subtract(const Duration(minutes: 5)),
        ok: false,
        failure: CheckFailure.noNetwork,
      );
      expect(UpdateGate.checkDue(offline, now), isFalse);
      expect(
        UpdateGate.checkDue(
          LastCheck(
            at: now.subtract(const Duration(minutes: 20)),
            ok: false,
            failure: CheckFailure.timeout,
          ),
          now,
        ),
        isTrue,
      );
    });

    test('a server error is not an offline attempt', () {
      expect(
        UpdateGate.checkDue(
          LastCheck(
            at: now.subtract(const Duration(minutes: 20)),
            ok: false,
            failure: CheckFailure.server,
          ),
          now,
        ),
        isFalse,
      );
    });

    test('a clock that moved backwards does not lock the check out', () {
      expect(
        UpdateGate.checkDue(
          LastCheck(at: now.add(const Duration(days: 1)), ok: true),
          now,
        ),
        isTrue,
      );
    });
  });

  group('whether he is told', () {
    test('the same release written with and without the last zero raises nothing',
        () {
      // The tag says 1.0 and the phone says 1.0.0. One release, not two.
      expect(
        UpdateGate.noticeDue(
          _ok('v1.0+41'),
          installedVersion: '1.0.0',
          installedBuild: 41,
        ),
        isFalse,
      );
    });

    test('a newer release raises the notice', () {
      expect(
        UpdateGate.noticeDue(
          _ok('v9.0.0+99'),
          installedVersion: '1.0.0',
          installedBuild: 41,
        ),
        isTrue,
      );
    });

    test('the release he is running raises nothing', () {
      expect(
        UpdateGate.noticeDue(
          _ok('v1.0.0+41'),
          installedVersion: '1.0.0',
          installedBuild: 41,
        ),
        isFalse,
      );
    });

    test('an older release is never offered as a downgrade', () {
      expect(
        UpdateGate.noticeDue(
          _ok('v1.0.0+40'),
          installedVersion: '1.0.0',
          installedBuild: 41,
        ),
        isFalse,
      );
    });

    test('the version he closed the notice on stays closed this run', () {
      expect(
        UpdateGate.noticeDue(
          _ok('v9.0.0+99'),
          installedVersion: '1.0.0',
          installedBuild: 41,
          dismissed: '9.0.0+99',
        ),
        isFalse,
      );
    });

    test('an answer the app could not read raises nothing', () {
      expect(
        UpdateGate.noticeDue(
          const ReleaseCheck.failed(CheckFailure.noNetwork),
          installedVersion: '1.0.0',
          installedBuild: 41,
        ),
        isFalse,
      );
    });
  });

  group('a whole check', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('update-gate-test');
    });

    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a newer release is offered and the answer is recorded', () async {
      final UpdateOffer? offer = await UpdateGate.check(
        logPath: dir.path,
        ask: () async => _ok('v9.0.0+99'),
      );
      expect(offer, isNotNull);
      expect(offer!.release.stamp, '9.0.0+99');

      final LastCheck? last = await CheckLog.read(intoPath: dir.path);
      expect(last!.ok, isTrue);
      expect(last.version, '9.0.0+99');
      expect(last.source, 'app');
    });

    test('the release he already has is recorded and offers nothing',
        () async {
      final UpdateOffer? offer = await UpdateGate.check(
        logPath: dir.path,
        ask: () async => _ok('v1.0.0+41'),
      );
      expect(offer, isNull);
      expect((await CheckLog.read(intoPath: dir.path))!.ok, isTrue);
    });

    test('a check that found nothing is recorded with its reason', () async {
      final UpdateOffer? offer = await UpdateGate.check(
        logPath: dir.path,
        ask: () async => const ReleaseCheck.failed(CheckFailure.noNetwork),
      );
      expect(offer, isNull);
      final LastCheck? last = await CheckLog.read(intoPath: dir.path);
      expect(last!.ok, isFalse);
      expect(last.failure, CheckFailure.noNetwork);
    });

    test('a failed check is recorded in the fault record, not only the log',
        () async {
      CrashLog.overridePath = '${dir.path}/faults.txt';
      addTearDown(() => CrashLog.overridePath = null);
      await UpdateGate.check(
        logPath: dir.path,
        ask: () async => const ReleaseCheck.failed(CheckFailure.notFound),
      );
      await CrashLog.pending;
      // "No update ever appears again" looks exactly like "there is no
      // update"; the reason is what tells the two apart.
      expect(
        CrashLog.recent.map((CrashEntry e) => e.message).join('\n'),
        contains('notfound'),
      );
      expect(CrashLog.recent.last.kind, 'update');
    });

    test('a return to the app moments after an answer asks nothing', () async {
      var asked = 0;
      final DateTime start = DateTime.utc(2026, 12, 27, 12);
      await UpdateGate.check(
        logPath: dir.path,
        clock: () => start,
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      final UpdateOffer? back = await UpdateGate.check(
        logPath: dir.path,
        onResume: true,
        clock: () => start.add(const Duration(seconds: 5)),
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      expect(back, isNull);
      expect(asked, 1, reason: 'a switch away and back is not a new question');
    });

    test('a phone left open across the day asks when it is looked at again',
        () async {
      var asked = 0;
      final DateTime start = DateTime.utc(2026, 12, 27, 12);
      await UpdateGate.check(
        logPath: dir.path,
        clock: () => start,
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      // No second launch ever happened: the app was never closed. The day the
      // phone spent on the first answer is over, so the return to the app is
      // the only moment left at which it can find out.
      final UpdateOffer? later = await UpdateGate.check(
        logPath: dir.path,
        onResume: true,
        clock: () => start.add(const Duration(hours: 25)),
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      expect(asked, 2, reason: 'the day is over, so the question is allowed');
      expect(later, isNotNull);
    });

    test('a second check on the same day does not ask again', () async {
      var asked = 0;
      await UpdateGate.check(
        logPath: dir.path,
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      final UpdateOffer? second = await UpdateGate.check(
        logPath: dir.path,
        ask: () async {
          asked++;
          return _ok('v9.0.0+99');
        },
      );
      expect(second, isNull);
      expect(asked, 1, reason: 'the day is spent by the first answer');
    });
  });
}
