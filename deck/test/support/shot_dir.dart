import 'dart:io';

/// Where a shot test writes its picture.
///
/// The default is a temp folder: a plain run must not write outside one, and
/// must not fail because a folder a developer made by hand is missing on CI -
/// which is exactly what happened when these tests wrote to `/downloads` and
/// the gate never made it. Set `ASTRUCT_SHOTS_DIR` to collect the images where
/// you can look at them; the gate never sets it.
File shotFile(String name) {
  final String asked = Platform.environment['ASTRUCT_SHOTS_DIR'] ?? '';
  final Directory dir = asked.isEmpty
      ? Directory.systemTemp.createTempSync('astruct-shots')
      : (Directory(asked)..createSync(recursive: true));
  return File('${dir.path}/$name');
}
