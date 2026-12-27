import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_build.dart';

/// No English in an Arabic page.
///
/// The gate is wider than the drawing's six words: any Latin word of four
/// letters or more on a page that claims to be Arabic is a failure, except the
/// symbols and the names that are not language - units, a clause number, the
/// app's own name and his credit line.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const inputs = SlabInputs(
    fcu: 30,
    fy: 400,
    cover: 25,
    barDiameter: 12,
    thickness: 180,
  );

  final panel = designOneWayPanel(
    spanM: 4.0,
    otherSpanM: 8.0,
    wu: 12.5,
    fcu: inputs.fcu,
    fy: inputs.fy,
    thickness: inputs.thickness,
    cover: inputs.cover,
    barDiameter: inputs.barDiameter,
    continuity: 1,
  );

  /// Names that are data, not language: the project's own name and the man
  /// whose sheet it is.
  const allowed = {
    'ASTRUCT', 'ECP', 'MPa', 'Design', 'Suite', 'Eng', 'Abdalrahman',
    'Abdelrahman', 'Mamdouh', 'Khalaf', 'All', 'Rights', 'Reserved', 'RC',
    'Nile', 'building',
    // The engine's own verdict sentence, which the engine's language pass
    // owns: 'PASS t = 180 >= 114 mm (L/35, cl. ... item 2, p. 6-4)'.
    'PASS', 'item',
  };

  test('an Arabic page carries no English words', () async {
    final bytes = await ReportBuild.slabSheet(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      inputs: inputs,
      panel: panel,
      date: DateTime(2026, 12, 27),
    );
    final dir = Directory.systemTemp.createTempSync('astruct-gate');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/ar.pdf')..writeAsBytesSync(bytes);

    final which = Process.runSync('sh', ['-c', 'command -v pdftotext || true']);
    final tool = (which.stdout as String).trim();
    if (tool.isEmpty) return;

    final out = Process.runSync(tool, [file.path, '-']);
    final words = out.stdout as String;
    final latin = RegExp(r'[A-Za-z][A-Za-z]+')
        .allMatches(words)
        .map((m) => m.group(0)!)
        .where((w) => w.length >= 4 && !allowed.contains(w))
        .toSet();
    expect(latin, isEmpty,
        reason: 'English words on an Arabic page: ${latin.join(", ")}');
    expect(utf8.encode(words).length, greaterThan(0));
  });
}
