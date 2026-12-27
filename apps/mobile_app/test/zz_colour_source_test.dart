// One place for colour.
//
// The app carried five colour sources: `MColors` (navy and blue), `Palette`,
// `SheetPalette`, the deck tokens, and 297 raw `Color(0x...)` literals spread
// over 34 files. The deck says the interface is neutral and the spectrum is for
// data, so a screen that writes its own hex is a screen that can drift from the
// deck without anyone noticing.
//
// This test is the ceiling. The numbers below are what the tree had when the
// guard went in, and they only go down: a file may hold fewer literals than its
// row, never more, and a file with no row may hold none. The palette itself
// lives in lib/design/dashboard_palette.dart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Colour literals the tree is still allowed to carry, per file. Only down.
const Map<String, int> _ceiling = <String, int>{
  'lib/beam_line_screen.dart': 11,
  'lib/cad_screen.dart': 2,
  'lib/charts_screen.dart': 4,
  'lib/design/building_3d.dart': 2,
  // 42 when the guard went in, 48 with the deck's three missing tokens
  // (inverse, onInverse, warn) declared for both brightnesses. The palette
  // file is the one place a colour literal is allowed to appear.
  'lib/design/dashboard_palette.dart': 48,
  'lib/design/eq_view.dart': 4,
  'lib/design/hero_asset.dart': 5,
  'lib/design/home_premium.dart': 3,
  'lib/design/mark_a.dart': 1,
  'lib/design/model_3d.dart': 6,
  'lib/design/pi_extension_rows.dart': 4,
  'lib/design/polygon_plan.dart': 9,
  'lib/design/sheet_dialog.dart': 1,
  'lib/design/sheet_scaffold.dart': 5,
  'lib/design/splash_premium.dart': 8,
  'lib/design/splash_vector.dart': 2,
  'lib/design/system/tokens.dart': 3,
  'lib/design/tokens.dart': 114,
  'lib/design/wall_drawings.dart': 1,
  'lib/family_verdict.dart': 10,
  'lib/geotech_screen.dart': 3,
  'lib/guide_steps.dart': 17,
  'lib/influence/influence_painters.dart': 1,
  'lib/main.dart': 6,
  'lib/ownership.dart': 2,
  'lib/pile_cap_screen.dart': 1,
  'lib/plan_screen.dart': 2,
  'lib/port_notice.dart': 2,
  'lib/projects_screen.dart': 2,
  'lib/report/report_page.dart': 4,
  'lib/seismic_screen.dart': 1,
  'lib/slab_screen.dart': 1,
  'lib/theme.dart': 14,
  'lib/wall_guide_screen.dart': 4,
};

final RegExp _hex = RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)');

/// Every colour literal in [source], so the scanner can be proved on a string.
int countHex(String source) => _hex.allMatches(source).length;

void main() {
  test('the scanner finds a literal, so a count of zero means zero', () {
    expect(countHex('color: Color(0xFF09090B),'), 1);
    expect(countHex('color: Colors.black, // no literal here'), 0);
    expect(countHex('Color(0x00000000)'), 1);
  });

  test('no file carries more colour literals than its ceiling', () {
    final List<String> grew = <String>[];
    final List<String> unlisted = <String>[];
    int total = 0;
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String path = e.path.replaceAll(r'\\', '/');
      final int n = countHex(e.readAsStringSync());
      if (n == 0) continue;
      total += n;
      final int? cap = _ceiling[path];
      if (cap == null) {
        unlisted.add('$path holds $n colour literal(s) and has no row');
      } else if (n > cap) {
        grew.add('$path holds $n, ceiling $cap');
      }
    }
    expect(unlisted, isEmpty,
        reason: 'A new colour literal outside the palette: '
            '${unlisted.join('; ')}. Take the colour from '
            'lib/design/dashboard_palette.dart.');
    expect(grew, isEmpty,
        reason: 'The ceiling only goes down: ${grew.join('; ')}.');
    final int totalCeiling = _ceiling.values.fold<int>(0, (int a, int b) => a + b);
    expect(total, lessThanOrEqualTo(totalCeiling),
        reason: 'The tree carries $total colour literals, ceiling $totalCeiling.');
  });
}
