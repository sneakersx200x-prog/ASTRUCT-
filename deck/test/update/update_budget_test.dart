// The claim is "the app asks once a day", and this is the test that counts.
//
// Everything here runs on a simulated clock: the launch is a call, the day is a
// number of minutes, and the only thing measured is how many times the phone
// went to the network. A budget proved against the wall clock is a budget
// nobody can see; a budget proved by counting requests is a number.
import 'dart:io';

import 'package:astruct/update/check_log.dart';
import 'package:astruct/update/release_check.dart';
import 'package:astruct/update/release_manifest.dart';
import 'package:astruct/update/update_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late DateTime now;
  late int requests;

  /// One launch of the app: a fresh process, so the gate's in-memory guards
  /// start clean, and the clock is whatever the day has come to.
  Future<CheckOutcome?> launch(ReleaseCheck Function() answer) {
    UpdateGate.resetForTest();
    return UpdateGate.checkWithAnswer(
      logPath: dir.path,
      clock: () => now,
      ask: () async {
        requests++;
        return answer();
      },
    );
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('update-budget-test');
    now = DateTime.utc(2026, 12, 29, 8);
    requests = 0;
  });

  tearDown(() {
    UpdateGate.resetForTest();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('ten launches in a day are one request, and the next day is the second',
      () async {
    // Day one: ten launches, ninety minutes apart, over thirteen hours.
    for (int i = 0; i < 10; i++) {
      now = now.add(const Duration(minutes: 90));
      await launch(() => const ReleaseCheck.noRelease());
    }
    expect(requests, 1,
        reason: 'a launch inside the day costs no request at all');

    // Day two: one launch, more than a day after the answer that was recorded.
    now = now.add(const Duration(hours: 11));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 2, reason: 'the day is spent, and the next one asks again');

    // And one line a day in the record, not one a launch.
    expect(await CheckLog.readAll(intoPath: dir.path), hasLength(2));
  });

  test('ten launches in half an hour are one request', () async {
    // The shape a phone actually has: open it, close it, open it again while
    // moving between two screens. Thirty minutes, ten launches, three minutes
    // apart.
    for (int i = 0; i < 10; i++) {
      now = now.add(const Duration(minutes: 3));
      await launch(() => const ReleaseCheck.noRelease());
    }
    expect(requests, 1, reason: 'the ten launches are one question');

    // Minute thirty-one: still inside the day the first answer spent.
    now = now.add(const Duration(minutes: 1));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 1);

    // The next day.
    now = now.add(const Duration(hours: 24));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 2);
  });

  test('a close and a relaunch in the same second are one request', () async {
    // The one that breaks a budget whose record is written after the check
    // returns: the second launch reads the record the first has not written
    // yet, and asks again. The record is awaited before the answer is, so the
    // second launch sees it.
    await launch(() => const ReleaseCheck.noRelease());
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 1,
        reason: 'the second launch reads a record, not an empty file');
    expect(await CheckLog.readAll(intoPath: dir.path), hasLength(1));
  });

  test('a launch ten minutes after a failed network asks nothing', () async {
    now = now.add(const Duration(minutes: 1));
    await launch(() => const ReleaseCheck.failed(CheckFailure.noNetwork));
    expect(requests, 1);

    now = now.add(const Duration(minutes: 10));
    await launch(() => const ReleaseCheck.failed(CheckFailure.noNetwork));
    expect(requests, 1, reason: 'ten minutes is inside the fifteen');

    now = now.add(const Duration(minutes: 6));
    await launch(() => const ReleaseCheck.failed(CheckFailure.noNetwork));
    expect(requests, 2, reason: 'sixteen minutes after a spent attempt');
  });

  test('a 404 spends the day like any other answer', () async {
    now = now.add(const Duration(minutes: 1));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 1);

    now = now.add(const Duration(hours: 2));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 1, reason: 'nothing published is not a reason to retry');

    now = now.add(const Duration(hours: 22));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 2, reason: 'a day after the first answer');
  });

  test('a server error is retried in two hours, not a day', () async {
    now = now.add(const Duration(minutes: 1));
    await launch(() => const ReleaseCheck.failed(CheckFailure.server));
    expect(requests, 1);

    now = now.add(const Duration(minutes: 30));
    await launch(() => const ReleaseCheck.failed(CheckFailure.server));
    expect(requests, 1, reason: 'half an hour is not yet two hours');

    now = now.add(const Duration(hours: 2));
    await launch(() => const ReleaseCheck.failed(CheckFailure.server));
    expect(requests, 2);
  });

  test('a release newer than the build is found on the day it is published',
      () async {
    // The other half of the budget: it does not make the app miss an update.
    now = now.add(const Duration(minutes: 1));
    await launch(() => const ReleaseCheck.noRelease());
    expect(requests, 1);

    now = now.add(const Duration(hours: 25));
    final CheckOutcome? outcome = await launch(
      () => ReleaseCheck.ok(ReleaseInfo(
        version: '9.0.0',
        build: 99,
        downloadUrl: 'https://example.test/astruct.apk',
        sha256: 'd' * 64,
        size: 1024,
      )),
    );
    expect(requests, 2);
    expect(outcome!.offer, isNotNull);
    expect(outcome.offer!.release.stamp, '9.0.0+99');
  });
}
