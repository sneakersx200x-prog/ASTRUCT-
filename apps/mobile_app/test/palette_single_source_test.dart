// One palette, or the screens disagree about what the app looks like.
//
// `design/tokens.dart` held the colours the screens draw with, and
// `design/system/tokens.dart` declared a second set of hex values beside them.
// Two palettes with two answers to "what is the ground" is how two screens that
// each look right look wrong together, and it is what a reader means when he
// says the screens are not the same app.
//
// So the system palette names nothing of its own: it reads `SheetPalette`. This
// test is the thing that keeps it that way - a value typed back into the class
// fails here, by name, before it reaches a screen.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/design/system/tokens.dart' as system;
import 'package:astruct/design/tokens.dart' as sheet;

/// The source of the class that must not carry colours of its own.
String _paletteClassSource() {
  final src = File('lib/design/system/tokens.dart').readAsStringSync();
  final start = src.indexOf('class Palette {');
  expect(start, isNot(-1), reason: 'the Palette class is not in that file');
  final end = src.indexOf('\nclass ', start + 1);
  return src.substring(start, end == -1 ? src.length : end);
}

void main() {
  test('the system palette reads the sheet palette, field by field', () {
    // Light.
    expect(system.Palette.light.background, sheet.SheetPalette.light.ground);
    expect(system.Palette.light.surface, sheet.SheetPalette.light.card);
    expect(system.Palette.light.surfaceAlt, sheet.SheetPalette.light.fill);
    expect(system.Palette.light.textPrimary, sheet.SheetPalette.light.ink);
    expect(
      system.Palette.light.textSecondary,
      sheet.SheetPalette.light.mutedDeep,
    );
    expect(system.Palette.light.brand, sheet.SheetPalette.light.brand);
    expect(system.Palette.light.border, sheet.SheetPalette.light.hairline);
    expect(system.Palette.light.success, sheet.SheetPalette.light.pass);
    expect(system.Palette.light.warning, sheet.SheetPalette.light.review);
    expect(system.Palette.light.error, sheet.SheetPalette.light.fail);
    expect(system.Palette.light.onBrand, sheet.SheetPalette.light.onBrand);

    // Dark.
    expect(system.Palette.dark.background, sheet.SheetPalette.dark.ground);
    expect(system.Palette.dark.surface, sheet.SheetPalette.dark.card);
    expect(system.Palette.dark.surfaceAlt, sheet.SheetPalette.dark.fill);
    expect(system.Palette.dark.textPrimary, sheet.SheetPalette.dark.ink);
    expect(system.Palette.dark.textSecondary, sheet.SheetPalette.dark.mutedDeep);
    expect(system.Palette.dark.brand, sheet.SheetPalette.dark.brand);
    expect(system.Palette.dark.border, sheet.SheetPalette.dark.hairline);
    expect(system.Palette.dark.success, sheet.SheetPalette.dark.pass);
    expect(system.Palette.dark.warning, sheet.SheetPalette.dark.review);
    expect(system.Palette.dark.error, sheet.SheetPalette.dark.fail);
    expect(system.Palette.dark.onBrand, sheet.SheetPalette.dark.onBrand);
  });

  test('the system palette declares no colour of its own', () {
    final body = _paletteClassSource();
    expect(
      RegExp(r'Color\(0x').hasMatch(body),
      isFalse,
      reason: 'Palette has a hex value again. It reads SheetPalette; a colour '
          'typed here is the second palette coming back.',
    );
  });

  test('no new file types a colour of its own', () {
    // A hex value in a screen is a colour outside the palette, and it is how the
    // third system grew: two greys and an amber typed into the home screen, and
    // the palette's own amber copied beside them.
    //
    // This list is what was already there on the day the guard was written. It
    // is a debt, not a licence, and it only shrinks: a file that is not on it
    // fails, and a file that pays its debt comes off it in the same change. The
    // cap is the count itself, so removing one line does not buy room for
    // another - the list has to get shorter, not different.
    const cap = 34;
    const known = <String>{
    // screen ink: the beam line screen's muted labels
    'beam_line_screen.dart',
    // screen ink: transparent and black, for the chart canvas
    'charts_screen.dart',
    // app shell: the bottom bar's inactive ink
    'design/app_bottom_bar.dart',
    // drawing ink: the 3D model's selection and edges
    'design/building_3d.dart',
    // drawing ink: the pen a section is drawn with
    'design/drawing_ink.dart',
    // drawing ink: an equation set on the page
    'design/eq_view.dart',
    // brand mark: the hero image's ground
    'design/hero_asset.dart',
    // brand mark: the logo's ink
    'design/mark_a.dart',
    // drawing ink: what concrete, steel and soil are drawn in
    'design/material_tokens.dart',
    // drawing ink: the 3D model's faces
    'design/model_3d.dart',
    // status colours: the done / not-started dot
    'design/module_done_mark.dart',
    // screen ink: the pi extension rows' two greys
    'design/pi_extension_rows.dart',
    // drawing ink: the plot plan's ground, grid and lines
    'design/polygon_plan.dart',
    // status colours: a destructive action's red
    'design/sheet_dialog.dart',
    // status colours: a review amber still typed here, beside the palette's own
    'design/sheet_scaffold.dart',
    // brand mark: the splash screen
    'design/splash_premium.dart',
    // brand mark: the splash's ink on both grounds
    'design/splash_vector.dart',
    // one card shadow, not a palette value
    'design/system/tokens.dart',
    // the palette itself — the one place a colour is defined
    'design/tokens.dart',
    // drawing ink: the wall elevation
    'design/wall_drawings.dart',
    // status colours: the verdict words FAIL / REVIEW / PASS
    'family_verdict.dart',
    // drawing ink: the soil layers section
    'geotech_screen.dart',
    // status colours: a guide step's state
    'guide_steps.dart',
    // drawing ink: the influence-line painters
    'influence/influence_painters.dart',
    // app shell: the launch frame and the debug banner
    'main.dart',
    // screen ink: the ownership page's two greys
    'ownership.dart',
    // screen ink: the plan editor's chevrons and labels
    'plan_screen.dart',
    // screen ink: the port notice's border and text
    'port_notice.dart',
    // screen ink: the projects list's label and badge
    'projects_screen.dart',
    // drawing ink: the printed page's rules and text
    'report/report_page.dart',
    // status colours: the caveat mark
    'seismic_screen.dart',
    // screen ink: the slab screen's muted label
    'slab_screen.dart',
    // app shell: the older chrome palette (cNav, cPanel) — debt, not a licence
    'theme.dart',
    // status colours: the wall guide's category inks
    'wall_guide_screen.dart',
    };
    expect(
      known.length,
      lessThanOrEqualTo(cap),
      reason: 'The list only shrinks: a new entry needs its own decision, not a '
          'trade against an old one.',
    );
    final grown = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => f.readAsStringSync().contains('Color(0x'))
        .map((f) => f.path.substring('lib/'.length))
        .where((p) => !known.contains(p))
        .toList();
    expect(
      grown,
      isEmpty,
      reason: 'These files type a colour outside the palette: ${grown.join(', ')}. '
          'A colour belongs to SheetPalette, and an engine ink to '
          'SheetPalette.engineInk().',
    );
  });

  test('no second palette is added under lib/design', () {
    // A palette is a decision, not a per-layer style. Anything shaped like a
    // name-to-colour table under lib/design is one, and the app has one.
    final offenders = Directory('lib/design')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where(
          (f) => RegExp(
            r'Map<\s*String\s*,\s*Color\s*>',
          ).hasMatch(f.readAsStringSync()),
        )
        .map((f) => f.path)
        .toList();
    expect(
      offenders,
      isEmpty,
      reason: 'A name-to-colour table is a second palette: ${offenders.join(', ')}',
    );
  });
}
