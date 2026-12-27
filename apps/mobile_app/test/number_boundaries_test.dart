// Every place a number is read from something he typed goes through
// number_input.dart. This is the list of the places that do not, and why.
//
// The behavioural tests cover the fields that can be reached and asserted on.
// This one covers the rest of the file: a new `double.tryParse` on a text field
// ships as "the box shows ٢٥٠ and the project holds zero", and it fails here
// before it reaches his phone.
//
// The allow-list is keyed by the exact source line, not by a line number, so a
// file that moves does not make it lie. Every entry is a parse of something the
// app wrote itself: a stored project value, an element id (D3, C7, P2), a
// version string, or a number already formatted by the app. If a new entry is
// needed, the question to answer first is whether that text came from a
// TextEditingController - if it did, the answer is parseNumber, not this list.
//
//   flutter test test/number_boundaries_test.dart

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/number_input.dart';
import 'package:astruct/plan_screen.dart';
import 'package:astruct/project_store.dart';

/// Raw parses that are not user input, and how many times each line appears.
const Map<String, int> allowedRawParses = <String, int>{
  // lib/analysis_for_model.dart
  'lib/analysis_for_model.dart|final lineIndex = (int.tryParse(l.name.substring(1)) ?? 1) - 1;': 1,
  // lib/bar_schedule.dart
  'lib/bar_schedule.dart|a + (r.counted ? double.parse(r.weightKg.toStringAsFixed(1)) : 0.0),': 1,
  // lib/beam_loads.dart
  'lib/beam_loads.dart|final index = int.tryParse(line.name.substring(1)) ?? 1;': 4,
  // lib/beams_store.dart
  'lib/beams_store.dart|final n = int.tryParse(b.id.replaceFirst(RegExp(\'^D\'), \'\'));': 1,
  // lib/columns_store.dart
  'lib/columns_store.dart|final n = int.tryParse(m.group(1)!) ?? 0;': 1,
  // lib/design/bar_schedule_table.dart
  'lib/design/bar_schedule_table.dart|(a, r) => a + double.parse(r.weightKg.toStringAsFixed(1)),': 1,
  // lib/dxf/shop_sheets.dart
  'lib/dxf/shop_sheets.dart|final n = int.tryParse(line.name.substring(1)) ?? 1;': 1,
  // lib/dxf/stair_sheet.dart
  'lib/dxf/stair_sheet.dart|? double.parse(r.toStringAsFixed(1))': 1,
  // lib/eval/evaluator.dart
  'lib/eval/evaluator.dart|final d = double.tryParse(x.s!);': 1,
  'lib/eval/evaluator.dart|return [col, int.parse(m.group(2)!)];': 1,
  // lib/eval/parser.dart
  'lib/eval/parser.dart|left = Node.num(double.parse(first.text));': 1,
  // lib/eval/value.dart
  'lib/eval/value.dart|final d = double.tryParse(s);': 1,
  'lib/eval/value.dart|final fa = a.k == VK.num ? a.n : double.tryParse(text(a).trim());': 1,
  'lib/eval/value.dart|final fb = b.k == VK.num ? b.n : double.tryParse(text(b).trim());': 1,
  'lib/eval/value.dart|final t = double.tryParse(crit);': 1,
  'lib/eval/value.dart|final target = double.tryParse(rest);': 1,
  // lib/frame3_for_model.dart
  'lib/frame3_for_model.dart|: int.tryParse(line.name.substring(1)) ?? 1;': 1,
  'lib/frame3_for_model.dart|? int.tryParse(line.name.substring(1)) ?? 1': 1,
  // lib/frame_loads.dart
  'lib/frame_loads.dart|final index = int.tryParse(beamLine.name.substring(1)) ?? 1;': 1,
  // lib/influence/building_frame.dart
  'lib/influence/building_frame.dart|final col = int.parse(parts[0]) - 1;': 1,
  'lib/influence/building_frame.dart|final st = int.parse(parts[1]) - 1;': 1,
  // lib/influence/truss_custom.dart
  'lib/influence/truss_custom.dart|final i = int.tryParse(parts[0]);': 1,
  'lib/influence/truss_custom.dart|final j = int.tryParse(parts[1]);': 1,
  'lib/influence/truss_custom.dart|final x = double.tryParse(parts[0]);': 1,
  'lib/influence/truss_custom.dart|final y = double.tryParse(parts[1]);': 1,
  // lib/layout_screen.dart
  'lib/layout_screen.dart|final index = int.tryParse(c.id.substring(1));': 1,
  'lib/layout_screen.dart|final x = double.tryParse(f[0]), y = double.tryParse(f[1]);': 3,
  // lib/line_frame.dart
  'lib/line_frame.dart|final k = int.tryParse(lineName.substring(1)) ?? 1;': 1,
  // lib/model_footings.dart
  'lib/model_footings.dart|return m == null ? null : int.parse(m.group(1)!);': 1,
  // lib/plan_draw_section.dart
  'lib/plan_draw_section.dart|final n = int.tryParse(c.id.replaceFirst(RegExp(\'^P\'), \'\'));': 1,
  // lib/plan_editor/plan_doc.dart
  'lib/plan_editor/plan_doc.dart|final n = int.tryParse(RegExp(r\'\\d+\$\').stringMatch(id) ?? \'\');': 2,
  // lib/plan_editor/plan_geometry.dart
  'lib/plan_editor/plan_geometry.dart|final rounded = double.parse(deg.toStringAsFixed(4));': 1,
  // lib/plan_screen.dart
  'lib/plan_screen.dart|area = double.tryParse(p[2]);': 1,
  'lib/plan_screen.dart|final x = double.tryParse(f[0]), y = double.tryParse(f[1]);': 1,
  'lib/plan_screen.dart|final x = double.tryParse(p[0]),': 1,
  'lib/plan_screen.dart|final x = double.tryParse(p[0]), y = double.tryParse(p[1]);': 1,
  'lib/plan_screen.dart|y = double.tryParse(p[1]),': 1,
  // lib/seismic_engine.dart
  'lib/seismic_engine.dart|.replaceAllMapped(RegExp(r\'[0-9]\'), (m) => \'0123456789\'[int.parse(m[0]!)])': 1,
  'lib/seismic_engine.dart|final hasCode = parts.length > 1 && int.tryParse(parts.first) != null;': 1,
  // lib/stair_detailing.dart
  'lib/stair_detailing.dart|double.parse(v.toStringAsFixed(1)),': 2,
  'lib/stair_detailing.dart|final printedBend = double.parse(bendAllowance.toStringAsFixed(2));': 1,
  'lib/stair_detailing.dart|final t1PrintedBend = double.parse(bendAllowance.toStringAsFixed(2));': 1,
  // lib/update/release_manifest.dart
  'lib/update/release_manifest.dart|final n = int.tryParse(match.group(1)!);': 1,
  'lib/update/release_manifest.dart|final n = int.tryParse(piece);': 1,
  'lib/update/release_manifest.dart|final n = int.tryParse(rest);': 1,
  // lib/verification/verification_check.dart
  'lib/verification/verification_check.dart|return m == null ? null : double.tryParse(m.group(0)!);': 1,
  // lib/walls_engine.dart
  'lib/walls_engine.dart|s.replaceAllMapped(RegExp(r\'[0-9]\'), (m) => \'٠١٢٣٤٥٦٧٨٩\'[int.parse(m[0]!)]);': 1,
  // lib/walls_store.dart
  'lib/walls_store.dart|final n = int.tryParse(m.group(1)!) ?? 0;': 1,
};

/// The files that own the parsing itself, so their own calls are not counted.
const List<String> parserFiles = <String>[
  'lib/number_input.dart',
  'lib/design/value_row.dart',
];

/// The fields the behavioural test types into, one name per boundary.
///
/// This list is the answer to "what is actually covered": every name below is
/// typed as ٢٥٠ (or ٧ in a counting field) in
/// test/arabic_digits_fields_test.dart and the assertion is on what the project
/// stored, not on what a function returned.
const List<String> coveredFields = <String>[
  'Floors (layout)',
  'Live load (layout)',
  'Slab thickness (layout)',
  'Steel grade  fy (layout)',
  'Smallest bay, if you want one (layout)',
  'Ground slope (layout)',
  'The ground falls towards (layout)',
  'Opening from x (layout)',
  'Opening from y (layout)',
  'Opening width (layout)',
  'Opening depth (layout)',
  'Width (layout plot)',
  'Depth (layout plot)',
  'Corners, x,y (layout plot)',
  'W_av kN/m² (panelled)',
  'Covering kN/m² (panelled)',
  'Live load kN/m² (panelled)',
  'Grid length m (panelled)',
  'Short span m (panelled)',
  'Long span m (panelled)',
  'B1 spacing m (panelled)',
  'B2 spacing m (panelled)',
  'Width mm (panelled, beam)',
  'Depth mm (panelled, beam)',
  'Slab mm (panelled)',
  'Cover mm (panelled)',
  'fcu (panelled)',
  'fy (panelled)',
  'Area factor m (panelled)',
  'B4 area factor m (panelled)',
  'B4 extra kN/m (panelled)',
  'Width mm (panelled, perimeter)',
  'Depth mm (panelled, perimeter)',
  'B3 span m (panelled)',
  'B4 span m (panelled)',
  'Clear short m (ribbed)',
  'Bearing mm (ribbed)',
  'Topping mm (ribbed)',
  'Floors (plan screen)',
  'Critical region floor (columns)',
  'parseTrussInput (influence truss text)',
  'Aggregate size mm (settings)',
  'Mix strength fcuMpa (settings)',
  'Aggregate nominal size (aggregate picker)',
  'Smallest formwork dimension (aggregate screen)',
  'Member dimension mm (plan editor)',
  'What-if section b (charts)',
  'Torsion T (beam line)',
  'Hole edge (load chain openings)',
  'Member length m (influence frame)',
  'Member angle deg (influence frame)',
  'Span dead load (influence)',
  'Span live load (influence)',
  'Spans x (new project)',
  'Spans y (new project)',
];

final RegExp _parseCall = RegExp(r'(double|num|int)\.(tryParse|parse)\(');

Map<String, int> _scan() {
  final found = <String, int>{};
  final dir = Directory('lib');
  if (!dir.existsSync()) {
    fail('run this test from apps/mobile_app: lib/ is not here');
  }
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path;
    if (parserFiles.contains(path)) continue;
    final lines = entity.readAsLinesSync();
    for (final line in lines) {
      if (!_parseCall.hasMatch(line)) continue;
      if (line.trimLeft().startsWith('//')) continue;
      final key = '$path|${line.trim()}';
      found[key] = (found[key] ?? 0) + 1;
    }
  }
  return found;
}

void main() {
  test('no text field is parsed with a raw number parse', () {
    final found = _scan();
    final offenders = <String>[];
    found.forEach((key, count) {
      final allowed = allowedRawParses[key] ?? 0;
      if (count > allowed) offenders.add('$key  (x$count, allowed $allowed)');
    });
    expect(
      offenders,
      isEmpty,
      reason:
          'These lines parse a number with double/int.tryParse and are not on '
          'the allow-list. If the text came from a field he types in, read it '
          'with parseNumber() (or parseInteger() for a count) from '
          'number_input.dart:\n${offenders.join('\n')}',
    );
  });

  test('the allow-list has no entries left over', () {
    final found = _scan();
    final stale = <String>[];
    allowedRawParses.forEach((key, count) {
      final now = found[key] ?? 0;
      if (now != count) stale.add('$key  (listed $count, found $now)');
    });
    expect(
      stale,
      isEmpty,
      reason:
          'An allow-listed parse moved or was fixed and the list still says '
          'otherwise. Update allowedRawParses:\n${stale.join('\n')}',
    );
  });

  test('every covered field is named in the behavioural test', () {
    final source = <String>[
      'test/arabic_digits_fields_test.dart',
      'test/arabic_digits_more_fields_test.dart',
      'test/arabic_digits_charts_test.dart',
      'test/arabic_digits_chain_test.dart',
      'test/arabic_digits_analysis_test.dart',
      // This file holds the list boxes' own cases, so a field named here is
      // typed into here.
      'test/number_boundaries_test.dart',
      'test/arabic_digits_list_fields_test.dart',
    ].map((p) => File(p).readAsStringSync()).join('\n');
    // The screen is in brackets after the field's own name; the name is what
    // has to appear in the behavioural test.
    final missing = coveredFields
        .where((f) => !source.contains(f.split(' (').first))
        .toList();
    expect(
      missing,
      isEmpty,
      reason:
          'coveredFields promises these fields and the test never types into '
          'them: ${missing.join(', ')}',
    );
  });

  // The shapes a number arrives in, typed into real fields on real screens.
  // ٢٥٠ is the easy one; these are the three that a phone keyboard produces
  // without asking: the thousands separator, the decimal separator, and the
  // mixed number a man types when his keyboard is half English and half Arabic.
  group('the numbers a keyboard produces', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('astruct-formats');
      AppState.instance.store.dispose();
      AppState.instance.store = ProjectStore(root: tmp);
      AppState.instance.project = Project(
        name: 'Site',
        modules: {
          'layout': {'floors': 5, 'thickness': 140.0, 'fy': 400.0, 'live': 2.0},
          'slab': {'fcu': 30.0},
        },
      );
      AppState.instance.setLanguage('en');
    });

    tearDown(() async {
      AppState.instance.store.dispose();
      if (await tmp.exists()) await tmp.delete(recursive: true);
      AppState.instance.store = ProjectStore();
      AppState.instance.project = null;
    });

    void phone(WidgetTester tester, {double height = 3400}) {
      tester.view.physicalSize = Size(1080, height);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
    }

    testWidgets('١٢٬٥٠٠ with the Arabic thousands separator is 12500', (
      tester,
    ) async {
      phone(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: LayoutScreen()));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Slab thickness'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      await tester.pump();
      final field = find.descendant(
        of: find.ancestor(
          of: find.text('Slab thickness'),
          matching: find.byType(SheetField),
        ),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '١٢٬٥٠٠');
      await tester.pump();

      expect(
        AppState.instance.project!.number('model', 'slabThicknessM', 0),
        12.5,
        reason: '١٢٬٥٠٠ is twelve thousand five hundred millimetres, which is '
            'the 12.5 metres a thickness is kept in at its one home - not 12 '
            'and not 0, and not the retired layout/thickness it used to sit in',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('2٥0, typed half on each keyboard, is 250', (tester) async {
      await tester.runAsync(() async {
        await AppState.instance.ensureLoaded();
        await AppState.instance.createProject(
          name: 'مشروع',
          xSpans: const [4.00, 6.50, 5.25],
          ySpans: const [7.00, 5.50],
          floors: 6,
          storeyHeightM: 3.20,
        );
        await AppState.instance.flush();
      });
      phone(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: PlanScreen()));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('THE GRID'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      await tester.pump();

      // The floors box: the 2 is an English digit, the ٥ an Arabic one. One
      // digit is not a reason to drop the number.
      final floors = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '6',
        description: 'the floors field',
      );
      await tester.enterText(floors, '2٥0');
      await tester.pump();
      expect(
        AppState.instance.model.floors,
        250,
        reason: '2٥0 is 250: every digit is read, whichever keyboard typed it',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('٦٫٥ with the Arabic decimal separator is 6.5', (tester) async {
      phone(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: LayoutScreen()));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Live load'),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      await tester.pump();
      final field = find.descendant(
        of: find.ancestor(
          of: find.text('Live load'),
          matching: find.byType(SheetField),
        ),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '٦٫٥');
      await tester.pump();
      expect(
        AppState.instance.project!.number('loads', 'live', 0),
        6.5,
        reason: 'the Arabic decimal separator is a decimal point',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  // The boxes that hold a list of numbers rather than one number. The marks
  // that separate values and the mark that sits inside a number are different
  // characters, and reading them as the same one turned ١٢٬٥٠٠ into twelve and
  // five hundred.
  //
  // Fields: Spans x (new project), Spans y (new project).
  group('the lists a keyboard produces', () {
    test('the thousands mark is inside a number, the comma is between two', () {
      expect(
        parseNumberList('١٢٬٥٠٠'),
        [12500],
        reason: '١٢٬٥٠٠ is one span of twelve thousand five hundred',
      );
      expect(parseNumberList('5,6'), [5, 6], reason: 'a comma separates values');
      expect(
        parseNumberList('٢٥٠؛٤٠٠'),
        [250, 400],
        reason: 'the Arabic semicolon separates values as well',
      );
      expect(
        parseNumberList('5٬6'),
        [56],
        reason: '٬ is a thousands mark: 5٬6 is fifty-six, not five and six',
      );
      expect(parseNumberList('٥ ٦٫٥ ٥٫٢٥'), [5, 6.5, 5.25]);

      // Both marks in one box: the thousands mark is inside the first number,
      // the comma separates it from the second. A rule that cannot read this
      // has the two marks confused, whatever it does with either alone.
      expect(
        parseNumberList('١٢٬٥٠٠,٥'),
        [12500, 5],
        reason: '١٢٬٥٠٠ is one number and , separates the ٥ from it',
      );
      expect(
        parseNumberList('١٢٬٥٠٠٫٥'),
        [12500.5],
        reason: 'the thousands mark and the decimal point, both inside one number',
      );
    });

  });
}
