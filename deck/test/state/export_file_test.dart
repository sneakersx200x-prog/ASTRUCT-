import 'package:astruct/state/export_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the file goes, and what happens when the first way is not open.
///
/// A backup he cannot find is not a backup: the export has to land in the folder
/// he looks in, and when the platform will not put it there the app has to say
/// so and take the other road, not fail quietly.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('astruct/files');
  final List<String> called = <String>[];

  void answer(Map<String, String?> answers, {String? pick}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      called.add(call.method);
      if (call.method == 'pickExport') return pick;
      return answers[call.method];
    });
  }

  setUp(called.clear);
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('the file goes into Downloads when the phone allows it', () async {
    answer(<String, String?>{'saveExport': 'saved'});
    final ExportResult r =
        await exportOut('a.json', '{}', channel: channel);
    expect(r.place, ExportPlace.downloads);
    expect(called, <String>['saveExport']);
  });

  test('a phone that will not write Downloads gets the share sheet instead',
      () async {
    answer(<String, String?>{
      'saveExport': 'unsupported',
      'shareExport': 'shared',
    });
    final ExportResult r = await exportOut('a.json', '{}', channel: channel);
    expect(r.place, ExportPlace.shared);
    expect(called, <String>['saveExport', 'shareExport']);
  });

  test('a write that failed says so, and does not claim it went out', () async {
    answer(<String, String?>{'saveExport': 'write', 'shareExport': 'write'});
    final ExportResult r = await exportOut('a.json', '{}', channel: channel);
    expect(r.ok, isFalse);
    expect(r.failure, 'write');
  });

  test('with no platform side at all, the export is not reported as saved',
      () async {
    // No handler registered at all: this is the web build, or a build whose
    // channel was never wired.
    final ExportResult r = await exportOut('a.json', '{}');
    expect(r.ok, isFalse);
  });

  test('closing the picker is not an error', () async {
    answer(<String, String?>{}, pick: null);
    final PickedText r = await pickExport(channel: channel);
    expect(r.cancelled, isTrue);
    expect(r.text, isNull);
  });

  test('a file that could not be read says which failure', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      throw PlatformException(code: 'unreadable');
    });
    final PickedText r = await pickExport(channel: channel);
    expect(r.cancelled, isFalse);
    expect(r.failure, 'unreadable');
  });

  test('the text of a picked file comes back whole', () async {
    answer(<String, String?>{}, pick: '{"astruct":"astruct-project-export"}');
    final PickedText r = await pickExport(channel: channel);
    expect(r.text, '{"astruct":"astruct-project-export"}');
  });
}
