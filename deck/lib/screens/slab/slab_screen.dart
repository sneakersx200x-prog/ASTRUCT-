// The slab screen: five inputs, the engine, and the rows it returns.
//
// The fields start empty when the project holds nothing. A blank field is not a
// zero: the engine is not called until all five are held, and the screen says
// which ones are missing instead of designing on a number nobody typed.
import '../../engine/design/slab/slab_crack.dart';
import '../../engine/input/project/crack_section.dart';
import '../../engine/design/slab/slab_clause_checks.dart' hide Check;
import '../../engine/results/check.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../painters/slab_sketch_painter.dart';
import '../../engine/design/slab/ribbed_slab.dart';
import '../../engine/design/schedule/bar_schedules.dart' show ribbedPanelSteelKg;
import '../../engine/design/model/building_model.dart';
import '../../engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/design/slab/slab_waiver_declarations.dart';
import '../../engine/design/slab/slab_engine.dart';
import '../../engine/design/slab/slab_two_way.dart';
import '../../engine/design/slab/slab_detailing.dart';
import '../../engine/design/slab/slab_concentrated_load.dart';
import '../../engine/design/slab/two_way_code_coefficients.dart';
import '../../painters/slab_section_geometry.dart';
import '../../painters/slab_section_painter.dart';
import '../../engine/input/covers/cover_inputs.dart';
import '../../engine/input/tools/bar_spacing.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../painters/ribbed_section_painter.dart';
import '../../state/app_state.dart';
import '../../engine/design/model/loads_of_project.dart';
import '../../engine/input/loads/load_model.dart';
import '../loads/loads_screen.dart' show kLoadFields;
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// One slab input: the key it is stored under, its name, and its unit.
///
/// [required] is about the table under the fields, not about the design: the
/// five the screen has always carried are what [SlabInputs] needs to print a
/// row, and the panel's spans and loads are what the sheet needs to design the
/// panel. Making the new fields required here would leave a project that was
/// entered before them with no table at all, which is a regression dressed as
/// a stricter check.
/// The two creep factors the slab page opens on, from شكل (٣١-٤) p.4-62: five
/// years or more (2.00) and the age the finishes are taken to go on (three
/// months, 1.00). They are the page's visible starting values, not a hidden
/// default: the field shows them, the project stores them, and the engineer can
/// type any of the figure's four factors instead.
const double kZetaLongTermDefault = 2.00;
const double kZetaFinishesDefault = 1.00;

/// The four ages شكل (٣١-٤) p.4-62 gives a creep factor for, as the picker's
/// options: the factor and the age it belongs to, never the factor alone.
/// `docs/references/deflection-sustained-live-2025.md` records the figure row by
/// row - 3 months 1.00, 6 months 1.20, 12 months 1.40, five years or more 2.00 -
/// so the engineer picks an age, and the number follows the age.
const List<({double zeta, String ageEn})> kCreepAges = <({double zeta, String ageEn})>[
  (zeta: 1.00, ageEn: '3 months'),
  (zeta: 1.20, ageEn: '6 months'),
  (zeta: 1.40, ageEn: '12 months'),
  (zeta: 2.00, ageEn: '5 years or more'),
];

class SlabField {
  const SlabField(this.key, this.labelEn, this.unit,
      {this.required = true, this.module = 'slab', this.storeKey});
  final String key;
  final String labelEn;
  final String unit;
  final bool required;

  /// The module the number lives in. The slab's own numbers are the slab's;
  /// the cover is not - it is one of the four the cover rule reads, and the
  /// rule reads it under `cover`.
  final String module;

  /// The key the number is stored under, when it is not the field's own name.
  /// The page calls it `cover`; the project stores `cover/slab`, which is the
  /// key the cover rule, the slab design and the ribbed slab all read.
  final String? storeKey;

  String get store => storeKey ?? key;
}

const List<SlabField> kSlabFields = <SlabField>[
  // The five the screen has always carried, first, because the screen's own
  // rows read them by position: the grades, the cover, the bar and the
  // thickness.
  SlabField('fcu', 'Concrete fcu', 'MPa'),
  SlabField('fy', 'Steel fy', 'MPa'),
  SlabField('cover', 'Clear cover', 'mm', module: 'cover', storeKey: 'slab'),
  SlabField('barDia', 'Main bar db', 'mm'),
  SlabField('thickness', 'Thickness t', 'mm'),
  // Then the panel: the two spans and the load are what the sheet needs to
  // print a slab at all, and the continuity is how many of its edges are
  // continuous - 0, 1 or 2 in each direction, and 0 is a number, not an empty
  // field. The two load parts are what the design splits wu into.
  SlabField('spanM', 'Short span', 'm', required: false),
  SlabField('otherSpanM', 'Long span', 'm', required: false),
  SlabField('wu', 'Design load wu', 'kN/m2', required: false),
  // Required: the count decides the top steel over the support. Left empty it
  // used to read as 0, and a continuous panel designed as simply supported
  // carries no hogging steel at all.
  SlabField('shortContinuity', 'Continuous edges, short way', '0-2'),
  SlabField('longContinuity', 'Continuous edges, long way', '0-2'),
  SlabField('wDead', 'Dead part of the load', 'kN/m2', required: false),
  // The live load is the loads module's, the same key the model reads: a field
  // that pointed at `slab/wLive` was a second house for one number, and the two
  // readers answered differently - the page showed 3.00 and the design saw null.
  SlabField('wLive', 'Live part of the load', 'kN/m2',
      module: 'loads', storeKey: 'live', required: false),
  // Item 2 of 6-2-1-2-3 measures a bar's run past the end of its tension zone,
  // and the schedule does not compute where that zone ends. This is the one
  // input the row waits on: the distance from the support face to the end of
  // the zone. Blank is not a zero - the row stays under review and says so.
  SlabField('tensionZoneEnd', 'End of tension zone, from the support face',
      'mm', required: false),
  // The share of the live load that stays on the panel. The code names the
  // permanent part of the live loads and leaves the number to the designer, so
  // it is a field and not a default: blank is not zero, because zero says the
  // whole live load is transient - and no dwelling floor is that. The key is the
  // project key SlabKeys.sustainedLiveFraction, spelled the same way.
  // A share HIGHER than the building's is the CONSERVATIVE end, not the light
  // one: the part added after the finishes is
  // [D_D + D_Ls](a1 - a2) + (D_L - D_Ls), and the coefficient on D_Ls is
  // (a1 - a2 - 1), which is negative. Measured on the reference building's beam
  // X1: 11.3 mm at 0.0 and at 0.3, 11.2 mm at 0.5 and at 0.8. A reader who
  // assumes a bigger sustained share means a bigger deflection will "fix" this
  // field in the wrong direction.
  SlabField('sustainedLiveFraction', 'Sustained part of the live load', '0-1',
      required: false),
  // The two duration factors of Eq 4-73 that Eq 4-80 compares (شكل ٣١-٤, p.4-62):
  // the long-term one and the one at the age the finishes go on. The print
  // gives the factors per age and leaves the ages to the designer, so the ages
  // are his - the app took five years and three months for every slab, and with
  // that pair the after-finishes part comes out equal to the whole
  // instantaneous deflection whatever the sustained share is, which makes the
  // field above look like it does nothing.
  SlabField('zeta1', 'Creep factor, the long-term age (Eq 4-73)', '',
      required: false),
  SlabField('zeta2', 'Creep factor, the age the finishes go on (Eq 4-73)', '',
      required: false),
  // A concentrated load on a two-way panel: cl. 6-2-1-5-2, p.6-13. Blank is "no
  // concentrated load entered", and the panel is then designed on the
  // distributed load alone with no concentrated-load rows. The two contact
  // dimensions are the loaded area's own; S1 and S2 are derived from them and
  // the panel's cover and thickness, per figure (6-3), and are not entered.
  SlabField('concP', 'Concentrated load P', 'kN', required: false),
  SlabField('concT1', 'Contact length along the long span',
      'mm', required: false),
  SlabField('concT2', 'Contact length along the short span',
      'mm', required: false),
];

class SlabScreen extends StatefulWidget {
  const SlabScreen({super.key, this.project, this.save});

  /// The open project, or null when none is open.
  final Project? project;

  /// How a changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  @override
  State<SlabScreen> createState() => _SlabScreenState();
}

class _SlabScreenState extends State<SlabScreen> {
  List<TextEditingController> _c = <TextEditingController>[];

  /// The project the page is about: the one it was handed, or the one the app
  /// has open. The routed page is built with no argument, so without the second
  /// half the sheet opened on a project with twelve empty fields and designed
  /// nothing - the numbers were in the file and the page did not read them.
  Project? get _project => widget.project ?? context.app.project;

  double? _read(String key) {
    final int i = kSlabFields.indexWhere((SlabField f) => f.key == key);
    if (i < 0) return _project?.maybeNumber('slab', key);
    final SlabField f = kSlabFields[i];
    return _project?.maybeNumber(f.module, f.store);
  }

  /// The project the controllers were filled from, so the page refills when a
  /// different project opens and never while he is typing in it.
  Project? _filledFrom;
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The controllers are filled from the project, and refilled only when the
    // project itself changes: an inherited lookup is not allowed in initState,
    // and a field that refills on every rebuild would overwrite what he is
    // typing. Opening a project while this page is alive is the case that made
    // the guard an identity check and not a once-only flag.
    final Project? p = _project;
    if (_filled && identical(p, _filledFrom)) return;
    _filled = true;
    _filledFrom = p;
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    // The two creep factors of Eq 4-73 open on the values the page's own
    // figure gives at five years and at three months, **in the field**, and the
    // number is in the project the moment the page opens: a default that the
    // engineer cannot see is a default that decides a design behind his back,
    // and this one moves the answer. He can type another factor from the same
    // figure and the design follows it.
    final Project? proj = _project;
    if (proj != null) {
      proj.maybeNumber('slab', 'zeta1') ??
          proj.setValue('slab', 'zeta1', kZetaLongTermDefault);
      proj.maybeNumber('slab', 'zeta2') ??
          proj.setValue('slab', 'zeta2', kZetaFinishesDefault);
    }
    _c = <TextEditingController>[
      for (final SlabField f in kSlabFields)
        TextEditingController(text: _text(_read(f.key))),
    ];
    _ribSpacing.text = _text(_read('ribSpacingMm'));
    _ribWidth.text = _text(_read('ribWidthMm'));
    _topping.text = _text(_read('toppingMm'));
    _ribDepth.text = _text(_read('ribDepthMm'));
    _toppingBar.text = _text(_read('toppingBarMm'));
    _blockKnm.text = _text(_read('blockKnm3'));
    _loadCover();
  }

  /// The two creep factors of Eq 4-73 are a picker and not a number: the figure
  /// gives four ages and a factor each, so the engineer picks an age.
  bool _creepField(String key) => key == 'zeta1' || key == 'zeta2';

  /// The panel's type: 0 solid, 1 ribbed (hordi), 2 waffle.
  ///
  /// A number in the project and three chips on the page: the type decides
  /// which fields the page shows and which engine designs it, so it is read
  /// from the project like every other input and never from a page field.
  int get _type => _project?.maybeNumber('slab', 'type')?.round() ?? 0;

  void _setType(int v) {
    final Project? p = _project;
    if (p == null) return;
    // The stored spacing means the clear space for a hollow-block floor and the
    // centre spacing for a waffle. Changing the type without converting it
    // changes the floor: 500 clear became 500 centres, a 380 mm-clear waffle
    // nobody asked for. Converted once, here, and the field shows the new
    // number on the same frame.
    final int was = _type;
    final double? spacing = _read('ribSpacingMm');
    final double? width = _read('ribWidthMm');
    if (spacing != null && width != null && was != v) {
      final double moved = ribSpacingAfterTypeChange(
        fromType: was,
        toType: v,
        storedMm: spacing,
        ribWidthMm: width,
      );
      if (moved > 0) p.setValue('slab', 'ribSpacingMm', moved);
    }
    p.setValue('slab', 'type', v.toDouble());
    context.app.noteValueWritten();
    _save(p);
    setState(() {
      _ribSpacing.text = _text(_read('ribSpacingMm'));
    });
  }

  /// How the panel's ends are held: 0 simply supported, 1 continuous, 2 end
  /// span. The engine has carried this state since it was written and no screen
  /// ever sent it, so every ribbed panel was designed as continuous without
  /// saying so.
  int get _support => (_project?.maybeNumber('slab', 'support')?.round()) ?? 1;

  void _setSupport(int v) {
    final Project? p = _project;
    if (p == null) return;
    p.setValue('slab', 'support', v.toDouble());
    context.app.noteValueWritten();
    _save(p);
    setState(() {});
  }

  double? _rib(String key) {
    final String raw = switch (key) {
      'ribSpacingMm' => _ribSpacing.text,
      'ribWidthMm' => _ribWidth.text,
      'toppingMm' => _topping.text,
      'ribDepthMm' => _ribDepth.text,
      'toppingBarMm' => _toppingBar.text,
      'blockKnm3' => _blockKnm.text,
      _ => '',
    };
    return parseFieldNumber(raw.trim().replaceAll(',', '.'));
  }

  /// One of cl 4-3-2's two declarations: true, false, or null for "not stated",
  /// which is what the project holds when the key is absent.
  bool? _waiverValue(String key) {
    final Object? v = _project?.modules['slab']?[key];
    return v is bool ? v : null;
  }

  void _writeWaiverDeclaration(String key, bool? v) {
    final Project? p = _project;
    if (p == null) return;
    setState(() {
      if (v == null) {
        p.clear('slab', key);
      } else {
        p.setValue('slab', key, v);
      }
    });
    context.app.noteValueWritten();
    _save(p);
  }

  void _writeRib(String key, String raw) {
    final Project? p = _project;
    setState(() {});
    if (p == null) return;
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear('slab', key);
    } else {
      p.setValue('slab', key, v);
    }
    context.app.noteValueWritten();
    _save(p);
  }

  /// The ribbed panel, designed by the engine that was written for it and
  /// never called: `ribbedPanelDesign` takes the shape, the spans, the load and
  /// the grades, and hands back the rib's steel, the topping, the sub-slab
  /// between the ribs and the span check. One direction, which is the case the
  /// hordi slab is built for.
  /// The building's ribbed panels, from the model: the page designs the panel
  /// the building holds, not a panel of its own. A panel typed here and not in
  /// the building is a slab nobody pours, and its steel is not in the bill.
  List<RibbedPanel> get _modelPanels {
    final BuildingModel? m = context.app.model;
    if (m == null) return const <RibbedPanel>[];
    return ribbedPanelsForModel(m).panels;
  }

  /// Which panel the page shows. -1 until the list is known, so the first
  /// build picks the worst one instead of the first in the list.
  int _panelIndex = -1;

  RibbedPanel? get _selectedPanel {
    final List<RibbedPanel> panels = _modelPanels;
    if (panels.isEmpty) return null;
    if (_panelIndex < 0) return panels[_worstPanel(panels)];
    return panels[_panelIndex.clamp(0, panels.length - 1)];
  }

  /// The widest bay: the panel an engineer opens the page to see.
  int _worstPanel(List<RibbedPanel> panels) {
    int worst = 0;
    for (int i = 1; i < panels.length; i++) {
      final RibbedInputs a = panels[i].inputs;
      final RibbedInputs b = panels[worst].inputs;
      if (a.shortSpanM > b.shortSpanM + 1e-9 ||
          (a.shortSpanM == b.shortSpanM && a.longSpanM > b.longSpanM)) {
        worst = i;
      }
    }
    return worst;
  }

  /// The inputs the ribbed design was built from, when they are all there.
  RibbedInputs? get _ribbedInputs {
    final RibbedKind? kind = RibbedInputs.kindFor(_type);
    if (kind == null) return null;
    final double? e = _rib('ribSpacingMm');
    final double? b = _rib('ribWidthMm');
    final double? ts = _rib('toppingMm');
    final double? t = _rib('ribDepthMm');
    final double? short = _byKey('spanM');
    final double? long = _byKey('otherSpanM');
    final double? wu = _byKey('wu');
    final double? live = _byKey('wLive');
    if (<double?>[e, b, ts, t, short, long, wu, live].any((double? v) => v == null)) {
      return null;
    }
    return RibbedInputs(
      kind: kind,
      spacingMm: e!,
      ribWidthMm: b!,
      toppingMm: ts!,
      depthMm: t!,
      shortSpanM: short!,
      longSpanM: long!,
      wuKnm2: wu!,
      liveKnm2: live!,
      coverMm: _byKey('cover')!,
      barMm: _byKey('barDia')!,
      fcu: _byKey('fcu')!,
      fy: _byKey('fy')!,
      toppingBarMm: _rib('toppingBarMm'),
      // The two declarations, from the project the page is open on.
      ordinaryUse: slabWaiverDeclarationsOf(_project).ordinaryUse,
      finishesTolerate: slabWaiverDeclarationsOf(_project).finishesTolerate,
    );
  }

  RibbedPanelDesign? get _ribbed => _selectedPanel?.design;

  /// What a ribbed panel still waits for, by the name on the page.
  List<String> get _ribbedMissing {
    final List<String> out = <String>[];
    if (_rib('ribSpacingMm') == null) {
      out.add(tr(_type == 2 ? 'Rib spacing S, centres' : 'Clear space between ribs e'));
    }
    if (_rib('ribWidthMm') == null) out.add(tr('Rib width b'));
    if (_rib('toppingMm') == null) out.add(tr('Topping ts'));
    if (_rib('ribDepthMm') == null) out.add(tr('Overall depth t'));
    // The block density is not a requirement: nothing reads it yet. Asking for
    // it stopped the page on a number that changed no calculation.
    if (_byKey('spanM') == null) out.add(tr('Short span'));
    if (_byKey('otherSpanM') == null) out.add(tr('Long span'));
    if (_byKey('wu') == null) out.add(tr('Design load wu'));
    if (_byKey('wLive') == null) out.add(tr('Live part of the load'));
    return out;
  }

  /// The ribbed panel's rows, in the same table the solid panel uses.
  /// The two-way solid panel, designed by the engine from the fields on this
  /// page. Null when a field the engine needs is not stated: the page then
  /// names the field and draws nothing, which is a refusal and not a design.
  TwoWayDesign? get _twoWay {
    if (_type != 0) return null;
    final double? s = _byKey('spanM');
    final double? l = _byKey('otherSpanM');
    final double? wu = _byKey('wu');
    final double? live = _byKey('wLive');
    final double? fcu = _byKey('fcu');
    final double? fy = _byKey('fy');
    final double? cover = _byKey('cover');
    final double? bar = _byKey('barDia');
    // The continuous edges are in this guard because they are an input, not a
    // default: an empty field read as 0 designs a continuous panel as simply
    // supported, and the top steel over the support is then not designed at
    // all. Empty means the design does not start, and the row says why.
    final double? shortCont = _byKey('shortContinuity');
    final double? longCont = _byKey('longContinuity');
    if (s == null || l == null || wu == null || live == null ||
        fcu == null || fy == null || cover == null || bar == null ||
        shortCont == null || longCont == null) {
      return null;
    }
    // The dead part is the total less the live part: arithmetic on two numbers
    // he stated, not a default standing in for one he did not.
    return designTwoWaySolid(
      shortSpan: s,
      longSpan: l,
      wuKnm2: wu,
      wDeadKnm2: math.max(0, wu - live),
      wLiveKnm2: live,
      fcu: fcu,
      fy: fy,
      coverMm: cover,
      barMm: bar,
      shortContinuity: shortCont.round(),
      longContinuity: longCont.round(),
      thicknessOverrideMm: _byKey('thickness'),
      sustainedLiveFraction: _byKey('sustainedLiveFraction'),
      zeta1: _byKey('zeta1'),
      zeta2: _byKey('zeta2'),
      concentratedLoad: _concentratedLoad,
    );
  }

  /// The concentrated load the card carries, or null when none is entered.
  /// All three numbers are needed: a load with no contact area has no printed
  /// distribution width, and a contact area with no load is not a load.
  SlabConcentratedLoadInput? get _concentratedLoad {
    final double? p = _byKey('concP');
    final double? t1 = _byKey('concT1');
    final double? t2 = _byKey('concT2');
    if (p == null || t1 == null || t2 == null) return null;
    if (p <= 0 || t1 <= 0 || t2 <= 0) return null;
    return SlabConcentratedLoadInput(pKnm: p, t1Mm: t1, t2Mm: t2);
  }

  /// The two-way panel's rows: every number comes from [TwoWayDesign]. A
  /// thickness he typed below what the route requires is a row in REVIEW, not
  /// a pass and not a silent correction: the code's span/depth ratio is the
  /// only deflection control this panel has, and the program tells him where he
  /// stands instead of changing his input.
  List<Computed> get _twoWayRows {
    final TwoWayDesign? d = _twoWay;
    if (d == null) return const <Computed>[];
    String n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 2);
    final double? typed = _byKey('thickness');
    final bool under =
        typed != null && typed > 0 && typed + 0.5 < d.thicknessRequired;
    // Which of the two routes produced the moment the steel was designed on.
    String governs(double code, double sheet) => code >= sheet
        ? trf(
            "the code route governed here at {0}; the sheet's table gave {1}, "
            'which is lower',
            <String>[code.toStringAsFixed(2), sheet.toStringAsFixed(2)],
          )
        : trf(
            "the sheet's table governed here at {0}; the code route gave {1}, "
            'which is lower. The table the steel is designed on is the '
            "workbook's, and it has no origin in the code",
            <String>[sheet.toStringAsFixed(2), code.toStringAsFixed(2)],
          );
    // The label follows the route that governed, not the row: a number the
    // code computed is code-verified, and a number the workbook's table gave
    // is the sheet's - the same row can be either on a different panel.
    Verification governedState(double code, double sheet) =>
        code >= sheet ? Verification.codeVerified : Verification.sheetTable;
    return <Computed>[
      Computed(
        tr('Thickness required'),
        n(d.thicknessRequired),
        'mm',
        tr(d.thicknessPath.failedCondition == null
            ? 'the span/depth route of the code'
            : 'the fallback route: a condition of the equation did not hold'),
        Verification.codeVerified,
        '',
      ),
      Computed(
        tr('Thickness used'),
        n(d.thickness),
        'mm',
        under
            ? tr('the thickness typed on this page is below what the route '
                'requires, so the span/depth control does not hold')
            : tr('the thickness the design used'),
        under ? Verification.review : Verification.codeVerified,
        '',
      ),
      Computed(tr('L/t'), n(d.ltRatio), '', '', Verification.definition, ''),
      // Which printed table the shares were read from, and the numbers it gave.
      // The clause names the table as the source; the equation printed under
      // table (6-1) is only the definition behind its numbers.
      Computed(
        trf('Moment coefficients \u03b1, \u03b2 \u00b7 table {0}', <String>[
          d.codeTable == TwoWayCoefficientTable.table61 ? '6-1' : '6-2-b',
        ]),
        '${d.alpha.toStringAsFixed(3)} / ${d.beta.toStringAsFixed(3)}',
        '',
        d.codeTable == TwoWayCoefficientTable.table61
            ? tr('table (6-1), p.6-8: a solid slab cast with beams at a live '
                'load of 5 kN/m\u00b2 or less')
            : tr('table (6-2-b), p.6-15: the live load is above 5 kN/m\u00b2, '
                'and the paragraph on p.6-9 sends it there'),
        Verification.codeVerified,
        '',
      ),
      // Every moment says which route produced it. When the code route is the
      // larger the sheet's own table was lower, and a reader who sees a heavier
      // steel area than his sheet has to be able to see why on the row.
      Computed(tr('M short, +'), n(d.mPosShort), 'kN.m/m',
          governs(d.mPosShortCode, d.mPosShortTable),
          governedState(d.mPosShortCode, d.mPosShortTable), ''),
      // The hogging moment is the sheet's: the shared-edge moment of Eq 6-9
      // needs the neighbouring panel, and this engine designs one bay at a
      // time. That is why the code route has no support moment here, and the
      // row says which input is missing rather than that the code is silent.
      // The number is the sheet's table's, and the code route has no support
      // moment here at all: labelling it CODE-VERIFIED would claim a check the
      // code never made. It is a definition row - the number with the reason
      // it cannot be a code check printed beside it.
      Computed(tr('M short, -'), n(d.mNegShort), 'kN.m/m',
          tr('the shared-edge moment of 6-9 needs the neighbouring panel, and '
              'this engine designs one bay at a time. The number is the '
              'workbook\'s table\'s, and it has no origin in the code'),
          Verification.sheetTable, ''),
      Computed(tr('M long, +'), n(d.mPosLong), 'kN.m/m',
          governs(d.mPosLongCode, d.mPosLongTable),
          governedState(d.mPosLongCode, d.mPosLongTable), ''),
      Computed(tr('M long, -'), n(d.mNegLong), 'kN.m/m',
          tr('the shared-edge moment of 6-9 needs the neighbouring panel, and '
              'this engine designs one bay at a time. The number is the '
              'workbook\'s table\'s, and it has no origin in the code'),
          Verification.sheetTable, ''),
      // The concentrated load, cl. 6-2-1-5-2: its own shares, its own printed
      // widths, and its extra moments kept apart from the distributed ones -
      // only their sum is what the steel is designed on.
      if (d.concentrated != null)
        ...<Computed>[
          if (d.concentrated!.refused)
            Computed(tr('Concentrated load \u00b7 6-2-1-5-2'), '', '',
                d.concentrated!.refusalLine ?? '', Verification.invalid, '')
          else ...<Computed>[
            Computed(
              tr('Concentrated load P_a1 / P_b1'),
              '${d.concentrated!.pShortKnm.toStringAsFixed(2)} / '
                  '${d.concentrated!.pLongKnm.toStringAsFixed(2)}',
              'kN',
              tr('Eq 6-13a / 6-13b'),
              Verification.codeVerified,
              '',
            ),
            Computed(
              tr('Distribution width, short / long \u00b7 Eq 6-14 / 6-15'),
              '${d.concentrated!.widthShortMm.toStringAsFixed(0)} / '
                  '${d.concentrated!.widthLongMm.toStringAsFixed(0)}',
              'mm',
              tr('S1 and S2 from the contact area plus 2c + t, figure 6-3'),
              Verification.codeVerified,
              '',
            ),
            Computed(
              tr('Extra moment from the point load, short / long'),
              '${d.concentrated!.extraShortKnmPerM.toStringAsFixed(2)} / '
                  '${d.concentrated!.extraLongKnmPerM.toStringAsFixed(2)}',
              'kN.m/m',
              tr('the share over its own printed width, on the panel\'s own '
                  'span denominator'),
              Verification.definition,
              '',
            ),
            Computed(
              tr('Total moment the steel is designed on, short / long'),
              '${d.concentrated!.totalShortKnmPerM.toStringAsFixed(2)} / '
                  '${d.concentrated!.totalLongKnmPerM.toStringAsFixed(2)}',
              'kN.m/m',
              tr('the distributed moment plus the point load\'s own'),
              Verification.definition,
              '',
            ),
          ],
        ],
      // The two conditions of the yield-line method, cl. 6-2-1-4 p.6-10. They
      // are conditions of that method, not a general flexural limit, so while
      // the panel is designed by coefficients both rows say not applicable -
      // not "passes", which would claim a check that never ran.
      Computed(tr("M'u / Mu \u00b7 6-2-1-4"), tr('not applicable'), '',
          tr('the panel is designed by the coefficient route, not by the '
              'yield-line method, so this condition does not apply'),
          Verification.definition, ''),
      Computed(tr('c/d \u00b7 6-2-1-4'), tr('not applicable'), '',
          tr('the yield-line method is not used for this panel'),
          Verification.definition, ''),
      // cl. 6-2-1-3-4, p.6-9: the detailing conditions, read off the bars the
      // design chose and the areas it computed. The clause's own allowance in
      // branch ب is a row too, and it says it was not taken rather than
      // printing a pass: an allowance is not a condition.
      for (final SlabDetailingRow r in slabDetailing(d))
        Computed(
          tr(r.label),
          tr(r.value),
          r.unit,
          tr(r.basis),
          switch (r.meets) {
            true => Verification.codeVerified,
            false => Verification.invalid,
            null => Verification.definition,
          },
          '',
        ),
      // The steel is sized on whichever moment governed, so its label follows
      // the same route: a panel whose bottom steel came from the sheet's table
      // is not a code-verified area.
      Computed(tr('A_s short, +'), n(d.asPosShort), 'mm2/m', '',
          governedState(d.mPosShortCode, d.mPosShortTable), ''),
      Computed(tr('A_s long, +'), n(d.asPosLong), 'mm2/m', '',
          governedState(d.mPosLongCode, d.mPosLongTable), ''),
      // The minimum steel, as the tab prints it: the floor, the steel the
      // panel carries, and the sentence that says which of the two governed.
      // The row comes from `slabMinSteelRow`, the same builder the
      // verification tab calls, so the page and the tab cannot say different
      // things about the same panel.
      ...<Computed>[
        for (final Check c in <Check>[slabMinSteelRow(d)])
          Computed(
            c.name(),
            c.value == null || c.limit == null
                ? tr('not computed')
                : '${n(c.limit!)} / ${n(c.value!)}',
            c.unit,
            c.note(),
            switch (c.verdict) {
              CheckVerdict.pass => Verification.codeVerified,
              CheckVerdict.fail => Verification.invalid,
              _ => Verification.review,
            },
            '',
          ),
      ],
      Computed(tr('Shear q_u'), n(d.qu), 'kN/m2', '',
          Verification.codeVerified, ''),
      Computed(tr('Shear q_cu'), n(d.qcu), 'kN/m2', '',
          Verification.codeVerified, ''),
      for (final ReviewLine r in d.reviews)
        Computed(_reviewLabel(r), '', '', '', Verification.review, ''),
      // The crack width: cl. 4-3-2 p.4-66 and Eq 4-83 to 4-85 p.4-67, on every
      // panel. The rows are the beam's own card on a one-metre strip, so the
      // page and the beam cannot word the same clause two ways - and the same
      // rows reach the verification tab through `checksForModel`.
      ...<Computed>[
        for (final Check c in slabCrackChecks(
          d,
          section: projectExposureSection(_project),
          elementId: '',
        ))
          Computed(
            c.name(),
            c.value == null
                ? tr('not computed')
                : '${c.value!.toStringAsFixed(3)} / '
                    '${c.limit == null ? '?' : c.limit!.toStringAsFixed(2)} ${c.unit}',
            '',
            c.note(),
            switch (c.verdict) {
              CheckVerdict.pass => Verification.codeVerified,
              CheckVerdict.fail => Verification.invalid,
              CheckVerdict.notComputed => Verification.definition,
              _ => Verification.review,
            },
            '',
          ),
      ],
    ];
  }

  /// A review line's label.
  ///
  /// The engine names some reviews by the field they are about - `tensionZoneEnd`
  /// - and a raw key printed on the page is a word the reader never typed and
  /// the dictionary never held. The field's own label is the same thing said in
  /// his language, so the review row asks the field list first.
  String _reviewLabel(ReviewLine r) {
    final int i = kSlabFields.indexWhere((SlabField f) => f.key == r.key);
    final String key = i < 0 ? r.key : kSlabFields[i].labelEn;
    return trf(key, r.values);
  }

  List<Computed> get _ribbedRows {
    final RibbedPanelDesign? d = _ribbed;
    if (d == null) return const <Computed>[];
    final List<Computed> rows = <Computed>[];
    for (final RibLimitFailure f in d.limitFailures) {
      rows.add(Computed(
        '${f.clause} · ${f.what}',
        '${f.given.toStringAsFixed(0)} / ${f.required}',
        f.unit,
        '',
        Verification.invalid,
        '',
      ));
    }
    final RibbedSpanCheck? sc = d.spanCheck;
    if (sc != null) {
      rows.add(Computed(
        '${tr('Effective span')} · ${tr(sc.governedBy)}',
        sc.effectiveSpanM.toStringAsFixed(3),
        'm',
        '',
        sc.impossible ? Verification.invalid : Verification.definition,
        '',
      ));
    }
    final RibSteel? rib = d.rib;
    if (rib != null) {
      rows.add(Computed(
        tr('Rib steel · required / minimum'),
        '${rib.asRequiredMm2.toStringAsFixed(0)} / ${rib.asMinMm2.toStringAsFixed(0)}',
        'mm2',
        tr('required: the app\'s own flexure formula · minimum: 6-2-1-2-3'),
        // The minimum governing is a normal design, not a question: a review
        // flag on a healthy row teaches the reader to ignore the flag.
        Verification.definition,
        rib.governedByMinimum ? 'the minimum steel governs this rib' : '',
      ));
    }
    final ToppingSteel? top = d.topping;
    if (top != null) {
      rows.add(Computed(
        tr('Topping steel · flexure / minimum'),
        '${top.asFlexureMm2PerM.toStringAsFixed(0)} / ${top.asMinMm2PerM.toStringAsFixed(0)}',
        'mm2/m',
        tr('flexure: the app\'s own formula · minimum: 6-2-1-2-3'),
        Verification.definition,
        top.governedByMinimum
            ? tr('the minimum governs; the flexure value is below it')
            : top.basis,
      ));
      rows.add(Computed(tr('Distribution mesh'), top.distributionMeshMm2PerM.toStringAsFixed(0),
          'mm2/m', '', Verification.definition, ''));
      // The bars those areas turn into, from the same function the schedule
      // reads: the page and the table are one number.
      for (final (String label, double area) in <(String, double)>[
        ('Topping mesh · short way',
            math.max(top.asFlexureMm2PerM, top.asMinMm2PerM)),
        ('Topping mesh · long way', top.distributionMeshMm2PerM),
      ]) {
        final ToppingMesh mesh = toppingMeshFor(
          areaPerM: area,
          toppingBarMm: _rib('toppingBarMm'),
        );
        rows.add(Computed(
          tr(label),
          mesh.counted ? mesh.spacingMm!.toStringAsFixed(0) : '—',
          mesh.counted ? 'mm' : '',
          mesh.counted
              ? 'T${mesh.barMm!.toStringAsFixed(0)} · ${tr('capped at 200 mm by 6-2-1-3-4-أ p.6-9, which is the two-way slab clause: a ribbed slab has no spacing cap of its own in 6-2-2')}'
              : tr(mesh.refusal!),
          mesh.counted ? Verification.codeVerified : Verification.review,
          '',
        ));
      }
    }
    final HollowBlockSubSlab? sub = d.subSlab;
    if (sub != null) {
      rows.add(Computed(
        tr('Sub-slab steel · minimum'),
        sub.steelMm2PerM.toStringAsFixed(0),
        'mm2/m',
        tr('a minimum, not a design: 6-2-1-2-3 on the topping section; the '
            'blocks carry nothing, 6-2-2-1 p.6-14'),
        Verification.definition,
        sub.caveat,
      ));
    }
    final RibCurtailment? cur = d.curtailment;
    if (cur != null) {
      rows.add(Computed(
        tr('Rib bars · count / running to the support'),
        '${cur.barsRequired} / ${cur.barsToSupport}',
        '',
        cur.cutOffFromFaceMm == null
            ? tr('the bottom steel is taken on wl²/8 over the design span, which '
                'is more than the mid-span moment of a continuous panel, so it is '
                'conservative; the top steel is computed from the support moment '
                'of 6-2; the curtailment note in 6-2-2-4 is read: it sets a solid '
                'zone over the support and prints no length, so this app takes the '
                'solid zone as the support width and every bar runs to the support')
            : trf('the count is arithmetic · the {0} that do not run on may '
                'stop at {1} mm from the face, where the moment passes what '
                'the others carry plus Ld · two bars run to the support, this '
                'app\'s own floor; 6-2-2-4 sets how many continue, and this '
                'app keeps two', <String>[
                '${cur.barsRequired - cur.barsToSupport}',
                cur.cutOffFromFaceMm!.toStringAsFixed(0),
              ]),
        cur.cutOffFromFaceMm == null
            ? Verification.review
            : Verification.definition,
        cur.caveat,
      ));
      rows.add(Computed(
        tr('Rib bars · development length'),
        cur.developmentMm.toStringAsFixed(0),
        'mm',
        tr('span + 2 x 0.75 Ld, the sheet\'s own rule (Bars!I46) and not a code '
            'clause; the curtailment note in 6-2-2-4 is read: it sets a solid '
            'zone over the support and prints no length. The app\'s decision: '
            'the solid zone is the support width, and that width is the '
            'supporting beam\'s - a number this engine does not hold, so the '
            'row names the decision and no length'),
        Verification.definition,
        '',
      ));
      // Where the bars that do not run on may stop: the engine walks the
      // moment out from the face, so a null here is a fact about the print,
      // which sets no moment along the span, not a missing input.
      rows.add(Computed(
        tr('Rib bars · may stop at'),
        cur.cutOffFromFaceMm?.toStringAsFixed(0) ?? '—',
        cur.cutOffFromFaceMm == null ? '' : 'mm',
        cur.cutOffFromFaceMm == null
            ? tr('the print sets no moment along the span, so this app claims no cut-off point: every bar runs to the support')
            : tr('from the face of the support, past the development length'),
        cur.cutOffFromFaceMm == null ? Verification.review : Verification.definition,
        '',
      ));
    }
    // The panel's steel, kg: the same rows the schedule prints and the bill
    // counts, summed here so the page and the table are one number.
    final RibbedInputs? inputs = _selectedPanel?.inputs;
    if (inputs != null) {
      rows.add(Computed(
        tr('Ribbed panel steel'),
        ribbedPanelSteelKg(RibbedPanel(
                id: 'S1', i: 0, j: 0, inputs: inputs, design: d))
            .toStringAsFixed(1),
        'kg',
        tr('the sum of the panel\'s own schedule rows'),
        Verification.definition,
        '',
      ));
    }
    // The support state and what it costs: the hogging moment and the top
    // steel when the engine has them, and the shear with the clause's two
    // increases.
    rows.add(Computed(
      tr('Ends held'),
      tr(switch (d.support) {
        RibbedSupportState.simplySupported => 'Simply supported',
        RibbedSupportState.endSpan => 'End span',
        _ => 'Continuous',
      }),
      '',
      tr('the panel\'s own state, and the state every row below was designed on'),
      Verification.definition,
      '',
    ));
    if (d.support != RibbedSupportState.simplySupported) {
      rows.add(Computed(
        tr('Support moment'),
        d.hoggingKNmPerM == null ? '—' : d.hoggingKNmPerM!.toStringAsFixed(2),
        d.hoggingKNmPerM == null ? '' : 'kN.m/m',
        d.topSteel == null
            ? tr('not computed: the engine gave no support moment for this panel')
            : tr('the hogging case of the support state, Eq [6-2] p.6-5'),
        d.topSteel == null ? Verification.review : Verification.codeVerified,
        '',
      ));
      rows.add(Computed(
        tr('Top steel over the support'),
        d.topSteel == null ? '—' : d.topSteel!.asRequiredMm2.toStringAsFixed(0),
        d.topSteel == null ? '' : 'mm2',
        d.topSteel == null
            ? tr('no top steel is claimed while the support moment is not computed')
            : tr('from the support moment; minimum: 6-2-1-2-3'),
        d.topSteel == null ? Verification.review : Verification.definition,
        '',
      ));
    }
    final RibbedShear? sh = ribbedShearFor(
      wuKnm2: d.dimensions.depthMm > 0 ? _byKey('wu') ?? 0 : 0,
      clearSpaceMm: d.dimensions.clearSpaceMm,
      ribWidthMm: d.dimensions.ribWidthMm,
      spanM: _selectedPanel?.inputs.shortSpanM ?? 0,
      depthMm: d.dimensions.depthMm,
      coverMm: _byKey('cover') ?? 0,
      // The rib's own bar, the one the page designs the rib with.
      barMm: _byKey('barDia') ?? 0,
      fcu: _byKey('fcu') ?? 0,
      support: d.support,
    );
    if (sh != null) {
      rows.add(Computed(
        tr('Reaction per rib'),
        sh.reactionPerRibKN.toStringAsFixed(2),
        'kN',
        sh.reactionIncrease > 1.0
            ? tr('6-1 (d) p.6-1: +10% at the first support')
            : tr('no increase: the panel is stated simply supported'),
        Verification.definition,
        '',
      ));
      rows.add(Computed(
        tr('Shear at d from the face'),
        sh.shearAtDKnm.toStringAsFixed(2),
        'kN',
        sh.shearIncrease > 1.0
            ? tr('6-1 (d) p.6-1: +20% at the face of the first interior support')
            : tr('no increase: 6-1 (d) is about continuous slabs'),
        Verification.definition,
        '',
      ));
      rows.add(Computed(
        tr('Shear stress / limit'),
        '${sh.stressNmm2.toStringAsFixed(3)} / ${sh.qcuNmm2.toStringAsFixed(3)}',
        'N/mm2',
        tr('limit 0.16 sqrt(fcu/gamma_c), cl. 6-2-1-2-4'),
        sh.ok ? Verification.codeVerified : Verification.fail,
        // A failing section is not a silent one: the row says what to change,
        // and the engine owns the sentence.
        tr(sh.advice),
      ));
    }
    final TransverseRib? trv = d.transverse;
    if (trv != null) {
      rows.add(Computed(
        tr('Transverse ribs'),
        '${trv.count}',
        tr('rib'),
        tr('CODE 6-2-2-2 pp.6-14, 6-15: one rib at mid-span at 3 kN/m2 or less; '
            'above it one rib for 4.00-7.00 m and three over 7.00 m'),
        Verification.codeVerified,
        '',
      ));
      rows.add(Computed(
        tr('Transverse rib steel · bottom / top'),
        '${trv.bottomSteelMm2.toStringAsFixed(0)} / ${trv.topSteelMm2.toStringAsFixed(0)}',
        'mm2',
        trf('the same section as the main rib, {0} mm wide by {1} mm deep',
            <String>[
              trv.widthMm.toStringAsFixed(0),
              trv.depthMm.toStringAsFixed(0),
            ]),
        Verification.definition,
        '',
      ));
    }
    return rows;
  }

  static String _text(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    _durability.dispose();
    _ribSpacing.dispose();
    _ribWidth.dispose();
    _topping.dispose();
    _ribDepth.dispose();
    _toppingBar.dispose();
    super.dispose();
  }

  /// The design load and its live part are the model's, not this page's.
  ///
  /// They used to be two fields here and a separate set on the loads screen: a
  /// slab designed on one load and billed on another. There is one source now,
  /// and it is the loads the building carries.
  /// The design load: the building's when it has one, and the project's own
  /// number when it does not. The fallback is the one `report_inputs.dart`
  /// already takes, so the page and the report read one number.
  double? get _modelWu {
    final double? fromModel = context.app.model?.loads.factoredKnm2;
    if (fromModel != null) return fromModel;
    final double? fromPage = _loadsOfPage?.factoredKnm2;
    if (fromPage != null) return fromPage;
    return _project?.maybeNumber('slab', 'wu');
  }

  /// The project's own loads, built here when the building's model is not
  /// there.
  ///
  /// The model is null while any of the eight loads is missing, and the page
  /// then fell back to a `slab/wu` copy a new project does not hold: the design
  /// load was null, `_twoWay` was null, and the page printed nothing at all -
  /// not a wrong number, silence. The same reader the rest of the app uses
  /// builds the loads from the project's own fields, so a project that has them
  /// designs without a model.
  LoadModel? get _loadsOfPage {
    final Project? p = _project;
    final double? t = _read('thickness');
    if (p == null || t == null) return null;
    return loadsOfProject(p, slabThicknessM: t / 1000);
  }

  /// The first load the project does not hold, by the name of the field that
  /// holds it.
  ///
  /// The page may not go silent when it cannot design: it either designs from
  /// what the project has, or it says which load is missing and where it is
  /// entered.
  String? get _missingLoad {
    final Project? p = _project;
    if (p == null) return null;
    for (final (String key, String label) in kLoadFields) {
      if (p.maybeNumber('loads', key) == null) return label;
    }
    if (p.maybeNumber('loads', 'gConc') == null) return 'Concrete unit weight';
    return null;
  }

  /// The live part of the load, from the loads module the loads screen writes.
  /// A project that holds only the old `slab/wLive` copy still reads: the copy
  /// is the same number, and a page that refused it designed nothing at all.
  double? get _modelLive =>
      context.app.model?.loads.liveKnm2 ??
      _loadsOfPage?.liveKnm2 ??
      _project?.maybeNumber('loads', 'live') ??
      _project?.maybeNumber('slab', 'wLive');

  /// The fields that are read-outs of the model rather than typed here.
  ///
  /// The two loads are the building's. When the panel is ribbed, its two spans
  /// are the building's too: the page designs the panel the building holds, so
  /// a span typed here would be a second building.
  Set<int> get _modelFields => _type == 0
      ? const <int>{7, 11}
      : const <int>{5, 6, 7, 11};

  /// The fields the ribbed path does not read: a one-way ribbed panel has no
  /// two-way continuity to state.
  Set<int> get _hiddenFields =>
      _type == 0 ? const <int>{} : const <int>{8, 9};

  /// A field by its name, not by its place in the list.
  ///
  /// The list is a list of fields, and reading it by position is how the live
  /// load came to be the dead load: one field inserted anywhere above it moved
  /// every number under it. A name cannot move.
  double? _byKey(String key) {
    final int i = kSlabFields.indexWhere((SlabField f) => f.key == key);
    if (i < 0) return null;
    return _value(i);
  }

  /// What the model says, when it says something other than the field.
  ///
  /// The field is his number; the model is the answer to it. Printing the
  /// model's number in the field hid an edit - he changed the span and the page
  /// showed the old one until the design re-ran - and printing nothing about a
  /// difference leaves two numbers on one page with no word about which is
  /// which. So the field keeps what he typed and the row says what the model
  /// made of it.
  String? _modelDiffers(int i) {
    final double? typed = _typed(i);
    final double? model = switch (i) {
      5 => _selectedPanel?.inputs.shortSpanM,
      6 => _selectedPanel?.inputs.longSpanM,
      7 => _modelWu,
      11 => _modelLive,
      _ => null,
    };
    if (typed == null || model == null) return null;
    if ((typed - model).abs() < 1e-6) return null;
    return trf('the model computes {0}, and the field holds {1}',
        <String>['$model', '$typed']);
  }

  double? _value(int i) {
    // What he typed is the value. The model is the answer to it, not the source
    // of it: reading the panel's span back into the field showed him the old
    // number until the design re-ran, so a field he had just changed appeared
    // to change itself back - and a field the model could not build appeared
    // empty although the project holds the number. The model is compared with
    // the field, and where the two differ the row says so; it does not stand in
    // for what he wrote.
    return _typed(i);
  }

  double? _typed(int i) =>
      parseFieldNumber(_c[i].text.trim().replaceAll(',', '.'));

  List<SlabField> get _missing {
    final List<SlabField> out = <SlabField>[];
    for (int i = 0; i < kSlabFields.length; i++) {
      final SlabField f = kSlabFields[i];
      if (f.required && _value(i) == null) out.add(f);
    }
    return out;
  }

  /// Where a missing input is entered, in the words the screens use. The
  /// cover is not the slab page's number: it is one of the four the cover rule
  /// reads, and it is typed on the cover card. A line that names the gap and
  /// not the card sends the reader through the page looking for a field that is
  /// not on it.
  String _whereEntered(SlabField f) => switch (f.module) {
    'cover' => tr('cover card'),
    'loads' => tr('loads screen'),
    _ => tr('the slab design card'),
  };

  /// The one line a sheet that cannot compute says.
  ///
  /// It names ONE input - the first the sheet is waiting for, in the order the
  /// page's own fields sit - says where it is entered, and counts the rest.
  /// Every gap printed in one run-on list is a wall of names: it does not say
  /// which one to fill first, and it reads the same whether two are missing or
  /// seven. The count is what tells him the sheet is one number from working,
  /// or a page away from it.
  String _gapLine({String? first, String? where, int more = 0}) {
    final String load = _missingLoad == null
        ? ''
        : '${tr('the load')}: ${tr(_missingLoad!)} (${tr('loads screen')})';
    final StringBuffer b = StringBuffer(tr('Not computed'));
    if (first != null) {
      b.write(' — ${tr('missing')}: $first');
      if (where != null) b.write(' ($where)');
      if (more > 0) b.write(' · ${trf('and {0} more', <String>['$more'])}');
    }
    if (load.isNotEmpty) b.write(first == null ? ' — $load' : ' · $load');
    return b.toString();
  }

  /// The solid sheet's gap line, with the card each first gap is entered on.
  String _missingLine(List<SlabField> gaps) => gaps.isEmpty
      ? _gapLine()
      : _gapLine(
          first: tr(gaps.first.labelEn),
          where: _whereEntered(gaps.first),
          more: gaps.length - 1,
        );

  /// The ribbed sheet names its gaps by label already, and every one of them is
  /// a field on this page.
  String _ribbedMissingLine(List<String> labels) => labels.isEmpty
      ? _gapLine()
      : _gapLine(first: labels.first, more: labels.length - 1);

  SlabInputs? get _inputs {
    if (_missing.isNotEmpty) return null;
    // The durability leg comes from the project's cover card, which already
    // holds it: without it the sheet's cov_s = MAX(durability, fire) has one
    // leg unknown, so the cover verdict reads REVIEW on a project that has
    // chosen its exposure class. This is a wire, not a rule: the value is the
    // card's own.
    final CoverInputs covers = coverInputs(
      ProjectInputs(project: _project),
    );
    final double durability = covers.slab.durabilityMinimumMm;
    return SlabInputs(
      fcu: _byKey('fcu')!,
      fy: _byKey('fy')!,
      cover: _byKey('cover')!,
      barDiameter: _byKey('barDia')!,
      thickness: _byKey('thickness')!,
      durabilityCoverMm: durability > 0 ? durability : null,
    );
  }

  /// The cover's durability leg: the exposure class, and the value read off the
  /// table for this member.
  ///
  /// The number is an **override of a cell**, not a second copy of the class.
  /// The durability table gives a range per exposure class and the cell inside it
  /// is (class x member x condition); the class alone does not pick the number,
  /// which is what the engine's own comment says and why the page asks for it.
  /// The tables are not transcribed in this tree yet, so the engineer reads the
  /// printed copy and types the cell here. When `docs/reference/cover-tables.tsv`
  /// lands, the value is computed from the class and this field becomes the
  /// optional override it looks like.
  ExposureClass _exposure = ExposureClass.carbonation;
  final TextEditingController _durability = TextEditingController();

  /// The ribbed panel's own numbers. They are the panel's shape, not the
  /// section's: e (or S), the rib width, the topping and the overall depth.
  final TextEditingController _ribSpacing = TextEditingController();
  final TextEditingController _ribWidth = TextEditingController();
  final TextEditingController _topping = TextEditingController();
  final TextEditingController _ribDepth = TextEditingController();
  /// The topping's own bar. The mesh in the topping is not the rib's bar: a
  /// 90 mm2/m fabric at a 12 mm rib bar lands at 1256 mm centres, which is a
  /// number nobody builds.
  final TextEditingController _toppingBar = TextEditingController();

  /// The blocks' own weight, kN/m3: not a code value and not a workbook cell.
  ///
  /// A hollow-block or waffle floor is lighter than its depth poured solid, and
  /// by an amount that depends on this number. It is asked for only when the
  /// panel's type says there are blocks, so a solid slab is never stopped on a
  /// question that is not its own.
  final TextEditingController _blockKnm = TextEditingController();

  static const String _coverModule = 'cover';

  void _loadCover() {
    final Project? p = _project;
    if (p == null) return;
    final String? name = p.value<String>(_coverModule, 'exposure');
    if (name != null && name.isNotEmpty) {
      _exposure = ExposureClass.values.firstWhere(
        (ExposureClass e) => e.name == name,
        orElse: () => ExposureClass.carbonation,
      );
    }
    final double? mm = p.maybeNumber(_coverModule, 'durability');
    if (mm != null) _durability.text = _text(mm);
  }

  void _setExposure(ExposureClass e) {
    setState(() => _exposure = e);
    final Project? p = _project;
    if (p == null) return;
    p.setValue(_coverModule, 'exposure', e.name);
    // The cover decides the depth the footing and the slab are designed at, so
    // the pages that cache a design are told this project changed.
    context.app.noteValueWritten();
    _save(p);
  }

  void _writeDurability() {
    final Project? p = _project;
    setState(() {});
    if (p == null) return;
    final double? v = parseFieldNumber(_durability.text.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear(_coverModule, 'durability');
    } else {
      p.setValue(_coverModule, 'durability', v);
    }
    context.app.noteValueWritten();
    _save(p);
  }

  /// One input, as wide as the phone allows.
  ///
  /// The label and the field sat side by side in one row, and at 360 points the
  /// twelve rows did not fit: the label kept its half and the field its 110,
  /// and the row ran twenty pixels past the edge. On a narrow page the label
  /// takes its own line and the field sits under it, which cannot overflow
  /// whatever the label says.
  Widget _fieldCell(BuildContext context, AppTokens t, int i) => LayoutBuilder(
    builder: (BuildContext c, BoxConstraints box) {
      // 320 is the width a 360-point phone leaves inside the card; a 390-point
      // phone keeps the row it has always had.
      final bool narrow = box.maxWidth < 320;
      final Widget label =
          Text(tr(kSlabFields[i].labelEn), style: ts(context, size: 13));
      // The two load fields are read-outs: the number is the building's, and a
      // field here that wrote its own copy is how the page and the bill came to
      // design two different slabs.
      final Widget input = _modelFields.contains(i)
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 110,
                  child: Text(
                    _value(i)?.toStringAsFixed(2) ?? tr('Not entered'),
                    key: ValueKey<String>('${kSlabFields[i].key}-readout'),
                    textAlign: TextAlign.center,
                    style: ts(context, size: 14, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 42,
                  child: Text(kSlabFields[i].unit,
                      style: ts(context, size: 11, color: t.muted)),
                ),
              ],
            )
          : (_creepField(kSlabFields[i].key)
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 200,
                  child: DropdownButton<double>(
                    key: ValueKey<String>(kSlabFields[i].key),
                    isDense: true,
                    // The option carries the age and the factor, and at 360 the
                    // pair is wider than the row's slot: expanded lets the
                    // button take the width it is given instead of overflowing
                    // it by 128 px.
                    isExpanded: true,
                    // A stored number the figure does not print is not one of
                    // the options: the button shows "Not entered" rather than
                    // throwing on a value that is not in its list.
                    value: kCreepAges.any(
                      (a) => (a.zeta - (_byKey(kSlabFields[i].key) ?? -1)).abs() < 1e-9,
                    )
                        ? _byKey(kSlabFields[i].key)
                        : null,
                    hint: Text(tr('Not entered')),
                    items: <DropdownMenuItem<double>>[
                      for (final ({double zeta, String ageEn}) a in kCreepAges)
                        DropdownMenuItem<double>(
                          value: a.zeta,
                          child: Text(
                            '${tr(a.ageEn)}  ·  ${a.zeta.toStringAsFixed(2)}',
                            style: ts(context, size: 12),
                          ),
                        ),
                    ],
                    onChanged: (double? v) {
                      final Project? p = _project;
                      if (p == null || v == null) return;
                      p.setValue('slab', kSlabFields[i].key, v);
                      setState(() {});
                      _save(p);
                    },
                  ),
                ),
              ],
            )
          : Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 110,
            child: TextField(
              key: ValueKey<String>(kSlabFields[i].key),
              controller: _c[i],
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              // An empty field says so. The read-outs beside it already print
              // "Not entered", and a field that shows nothing leaves the reader
              // guessing between empty, zero and not-applicable. A range the
              // field accepts (0-2 continuous edges) is a hint inside the field,
              // not a value standing where a number goes.
              decoration: InputDecoration(
                isDense: true,
                hintText: _rangeUnit(kSlabFields[i].unit)
                    ? kSlabFields[i].unit
                    : tr('Not entered'),
                // A hint drawn at the value's weight and colour is a value to
                // the person reading it: 0-2 in bold white reads as something
                // typed. The hint carries the muted colour and the lighter
                // weight the read-outs use for "Not entered".
                hintStyle: ts(context, size: 14, color: t.muted)
                    .copyWith(fontWeight: FontWeight.w400),
                helperText: _modelDiffers(i),
                helperMaxLines: 2,
              ),
              onChanged: (String v) => _write(i, v),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 42,
            child: Text(_rangeUnit(kSlabFields[i].unit) ? '' : kSlabFields[i].unit,
                style: ts(context, size: 11, color: t.muted)),
          ),
        ],
      ));
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[label, const SizedBox(height: 4), input],
              )
            : Row(
                children: <Widget>[Expanded(child: label), input],
              ),
      );
    },
  );

  /// A unit that is really a range the field accepts: 0-2 continuous edges.
  static bool _rangeUnit(String unit) => RegExp(r'^[0-9]+-[0-9]+$').hasMatch(unit);

  /// Every write goes through the app's one store.
  ///
  /// This page used to build a `ProjectStore` of its own for every keystroke:
  /// a second writer to the same file, with its own queue, and an answer that
  /// went nowhere. Its write could lose the race with the app's, and the failure
  /// had no way of reaching a banner. Now the answer lands in
  /// [AppState.lastSave], which the shell's `SaveBanner` prints.
  Future<SaveResult> _save(Project p) {
    final Future<SaveResult> Function(Project)? given = widget.save;
    if (given != null) return given(p);
    return context.app.saveProject(p);
  }

  void _write(int i, String raw) {
    final Project? p = _project;
    setState(() {});
    if (p == null) return;
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    final SlabField f = kSlabFields[i];
    if (v == null) {
      p.clear(f.module, f.store);
    } else {
      p.setValue(f.module, f.store, v);
    }
    // The thickness is the next page's input, and the next page reads it from
    // the model: `model/slabThicknessM` is where every screen writes the
    // geometry the frame is designed on, and the beam's gap list names it by
    // that key. This page wrote only its own `slab/thickness`, so the beam
    // said "the slab thickness" was missing with the number on the slab page
    // in front of the reader. The field is millimetres and the model key is
    // metres, so the number is converted rather than copied.
    if (f.key == 'thickness') {
      if (v == null) {
        p.clear('model', 'slabThicknessM');
      } else {
        p.setValue('model', 'slabThicknessM', v / 1000.0);
      }
    }
    context.app.noteValueWritten();
    _save(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final SlabInputs? inputs = _inputs;
    final bool ribbed = _type != 0;
    final TwoWayDesign? twoWay = ribbed ? null : _twoWay;
    final List<Computed> rows = ribbed
        ? _ribbedRows
        : (twoWay != null
            ? _twoWayRows
            : (inputs == null ? const <Computed>[] : inputs.results));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // The panel first, as the page holds it: its thickness and its two
        // spans, with a dash wherever a field is empty. A page that opens on a
        // column of empty fields tells him nothing he cannot already see; a
        // strip with his own numbers on it tells him which one is missing.
        SectionCard(
          title: tr('DRAWING'),
          subtitle: tr('One strip of the panel: the thickness and the two '
              'spans as the fields hold them, and no bar the engine has not '
              'designed'),
          child: SizedBox(
            height: 170,
            child: CustomPaint(
              size: Size.infinite,
              // Two units on one call, and they are the fields': the
              // thickness is millimetres and the two spans are metres, and the
              // painter multiplies the spans by 1000 itself. Handing it metres
              // where it wants millimetres draws a 4.7 mm panel that still
              // looks like a panel.
              painter: SlabSketchPainter(
                thicknessMm: _byKey('thickness'),
                shortSpanM: _byKey('spanM'),
                longSpanM: _byKey('otherSpanM'),
                t: t,
                labelStyle: ts(context, size: 11),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Slab design'),
          subtitle: _project == null ? tr('No project open') : tr('The panel and the materials'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kSlabFields.length; i++)
                if (!_hiddenFields.contains(i)) _fieldCell(context, t, i),
              // The load that is missing, named here rather than in the results
              // card: that card is not built when the design cannot run, which
              // is the one state the sentence exists for. A field that reads
              // "not entered" with no reason sends the reader looking through
              // the page for a number the page does not hold.
              if (_missingLoad != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    trf(
                      'this project has no design load: {0} is not entered. The '
                      'loads screen takes it, and this row fills itself from the '
                      'load that results',
                      <String>[tr(_missingLoad!)],
                    ),
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
              // The cover is not this page's number, and a field that reads
              // empty with no word about it looks like a page that lost it. The
              // card that holds it is named here, in the same breath.
              if (_missing.any((SlabField f) => f.module == 'cover'))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr('the clear cover is not entered: the cover card holds it, '
                        'and no row here computes until it does'),
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // What kind of panel this is. The type is the project's, and it decides
        // which fields the page shows and which engine designs it: a solid
        // panel has five numbers, a ribbed one has a shape as well.
        SectionCard(
          title: tr('Panel type'),
          subtitle: ribbed
              ? tr('a ribbed panel: the ribs, the topping and the block between')
              : tr('a solid panel: the section, and nothing else'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final (int v, String key) in <(int, String)>[
                    (0, 'Solid'),
                    (1, 'Ribbed (hordi)'),
                    (2, 'Waffle'),
                  ])
                    ChoiceChip(
                      key: ValueKey<String>('slab-type-$v'),
                      label: Text(tr(key)),
                      selected: _type == v,
                      onSelected: (_) => _setType(v),
                    ),
                ],
              ),
              if (ribbed) ...<Widget>[
                const SizedBox(height: 10),
                // The panels the building holds. The page designs one of them,
                // and it opens on the worst one - the widest bay - because that
                // is the panel an engineer looks at first.
                Text(tr('How the ends are held'), style: ts(context, size: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final (int v, String key) in <(int, String)>[
                      (0, 'Simply supported'),
                      (1, 'Continuous'),
                      (2, 'End span'),
                    ])
                      ChoiceChip(
                        key: ValueKey<String>('slab-support-$v'),
                        label: Text(tr(key)),
                        selected: _support == v,
                        onSelected: (_) => _setSupport(v),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_modelPanels.isNotEmpty) ...<Widget>[
                  Text(tr('The building\'s panels'), style: ts(context, size: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (int i = 0; i < _modelPanels.length; i++)
                        ChoiceChip(
                          key: ValueKey<String>('slab-panel-$i'),
                          label: Text(
                            '${_modelPanels[i].id} · '
                            '${_modelPanels[i].inputs.shortSpanM.toStringAsFixed(1)}'
                            '×${_modelPanels[i].inputs.longSpanM.toStringAsFixed(1)}',
                          ),
                          // -1 means the page has not chosen yet: the chip
                          // that is in force is the worst panel's, and it must
                          // look chosen or the reader cannot tell which panel
                          // the numbers under it belong to.
                          selected: _panelIndex < 0
                              ? i == _worstPanel(_modelPanels)
                              : _panelIndex == i,
                          onSelected: (_) => setState(() => _panelIndex = i),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                // The spacing means two different things, and the engine says
                // so in its own comment: the clear space e for a ribbed panel,
                // the centre spacing S for a waffle. The label changes with the
                // type, because one number with two meanings is a trap.
                for (final (String key, String label, String unit) in <(String, String, String)>[
                  ('ribSpacingMm', _type == 2 ? 'Rib spacing S, centres' : 'Clear space between ribs e', 'mm'),
                  ('ribWidthMm', 'Rib width b', 'mm'),
                  ('toppingMm', 'Topping ts', 'mm'),
                  ('ribDepthMm', 'Overall depth t', 'mm'),
                  ('toppingBarMm', 'Topping bar db', 'mm'),
                  // Asked for only when the panel has blocks in it.
                  if (_type == 1 || _type == 2)
                    ('blockKnm3', 'Block density', 'kN/m3'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(tr(label), style: ts(context, size: 13))),
                        SizedBox(
                          width: 110,
                          child: TextField(
                            key: ValueKey<String>(key),
                            controller: switch (key) {
                              'ribSpacingMm' => _ribSpacing,
                              'ribWidthMm' => _ribWidth,
                              'toppingMm' => _topping,
                              'toppingBarMm' => _toppingBar,
                              'blockKnm3' => _blockKnm,
                              _ => _ribDepth,
                            },
                            textAlign: TextAlign.center,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669\-]')),
                            ],
                            style: ts(context, size: 14, weight: FontWeight.w600),
                            decoration: const InputDecoration(isDense: true),
                            onChanged: (String v) => _writeRib(key, v),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 42,
                          child: Text(unit, style: ts(context, size: 11, color: t.muted)),
                        ),
                      ],
                    ),
                  ),
                  // Said on the page, where the field is: the number is stored
                  // and nothing reads it yet.
                  if (_type == 1 || _type == 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        tr(
                          'The self weight still weighs this panel as solid: '
                          'this density is not read in the calculation.',
                        ),
                        style: ts(context, size: 11, color: t.muted),
                      ),
                    ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        // The cover's durability leg, on the page that is judged by it.
        //
        // The sheet's cov_s is MAX(durability, fire), and the durability value
        // is the one read off the durability table for this member's exposure
        // class. It lived in the cover module and nowhere on this page, so a
        // project that had never opened that module printed REVIEW with "one
        // leg unknown" on every slab - the verdict was honest and the field it
        // was waiting for was invisible.
        SectionCard(
          title: tr('Durability cover'),
          subtitle: tr('The exposure class, and the cover the table prints for it'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(tr('Exposure class'), style: ts(context, size: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final ExposureClass e in ExposureClass.values)
                    ChoiceChip(
                      labelStyle: ts(context, size: 13),
                      label: Text('${tr(e.label)} · ${_arabicRange(e.printedRange)}'),
                      selected: _exposure == e,
                      onSelected: (_) => _setExposure(e),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(tr('Cover to durability'), style: ts(context, size: 13)),
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      key: const ValueKey<String>('durabilityCover'),
                      controller: _durability,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669\-]')),
                      ],
                      style: ts(context, size: 14, weight: FontWeight.w600),
                      decoration: const InputDecoration(isDense: true),
                      onChanged: (_) => _writeDurability(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 42,
                    child: Text('mm', style: ts(context, size: 11, color: t.muted)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // cl 4-3-2's two declarations. The clause exempts the slab from the
        // deflection calculation only where the finishes tolerate the
        // deflection and the use is ordinary; both used to be assumed, and the
        // exemption was granted on two answers nobody had given. Three states
        // each, because "not stated" is a state: the exemption is not granted
        // on it, and the row says which one is missing.
        SectionCard(
          title: tr('The deflection exemption, cl 4-3-2'),
          subtitle: tr(
              'The clause waives the deflection calculation only where these two hold'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final (String label, String key) in <(String, String)>[
                ('the use is ordinary', 'waiverOrdinaryUse'),
                ('the finishes tolerate the deflection',
                    'waiverFinishesTolerate'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(tr(label), style: ts(context, size: 13)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final (String chip, bool? v)
                              in <(String, bool?)>[
                            ('yes', true),
                            ('no', false),
                            ('not stated', null),
                          ])
                            ChoiceChip(
                              key: ValueKey<String>('waiver-$key-$chip'),
                              labelStyle: ts(context, size: 12),
                              label: Text(tr(chip)),
                              selected: _waiverValue(key) == v,
                              onSelected: (_) => _writeWaiverDeclaration(key, v),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // cl 4-3-1-2's two limits on the part added after the finishes: L/480
        // (Eq 4-78) where the adjoining elements are affected by the deflection
        // and L/240 (Eq 4-79) where they are not, printed p.4-63. Which one
        // applies is the engineer's answer, and the engine applied L/480 to
        // every member in silence - the stricter limb, on a question the project
        // was never asked. Three states: "not stated" is not yes.
        SectionCard(
          title: tr('The limit after the finishes, cl 4-3-1-2'),
          subtitle: tr(
              'L/480 (Eq 4-78) if the adjoining elements are affected by the '
              'deflection, L/240 (Eq 4-79) if they are not, p.4-63'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                tr('are the adjoining elements affected by the deflection?'),
                style: ts(context, size: 13),
              ),
              const SizedBox(height: 6),
              // One choice, so one control: three chips wrapped onto two rows
              // read as two answers against one. 1 yes, 0 no, -1 not stated.
              DropdownButton<int>(
                key: const ValueKey<String>('adjoining-affected'),
                isExpanded: true,
                value: switch (_waiverValue('deflectionAdjoiningAffected')) {
                  true => 1,
                  false => 0,
                  null => -1,
                },
                items: <DropdownMenuItem<int>>[
                  DropdownMenuItem<int>(
                    value: 1,
                    child: Text(tr('yes - L/480, Eq 4-78'),
                        style: ts(context, size: 13)),
                  ),
                  DropdownMenuItem<int>(
                    value: 0,
                    child: Text(tr('no - L/240, Eq 4-79'),
                        style: ts(context, size: 13)),
                  ),
                  DropdownMenuItem<int>(
                    value: -1,
                    child: Text(tr('not stated'),
                        style: ts(context, size: 13)),
                  ),
                ],
                onChanged: (int? v) => _writeWaiverDeclaration(
                  'deflectionAdjoiningAffected',
                  v == null || v == -1 ? null : v == 1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Results'),
          subtitle: (ribbed ? rows.isEmpty : inputs == null)
              ? tr('Not computed')
              : tr('Each row with its own cell'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (ribbed ? rows.isEmpty : inputs == null)
                Text(
                  ribbed
                      ? _ribbedMissingLine(_ribbedMissing)
                      : _missingLine(_missing),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              else
                for (final Computed r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(_arabicOnly(r.label), style: ts(context, size: 13)),
                              if (r.formula.isNotEmpty)
                                _formula(context, r.formula),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            // The number and its unit are one thing: isolated
                            // together, they read '115.0 mm'. Split by the RTL
                            // paragraph they read as a unit with no number and
                            // a number with no unit.
                            Text(
                              _pair(_valueText(r), r.unit),
                              style: ts(context, size: 14, weight: FontWeight.w600),
                            ),
                            if (r.state != Verification.definition)
                              Text(
                                tr(r.state.label),
                                style: ts(context, size: 9.5, color: _stateColor(t, r.state)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              // A waffle is a different slab from a one-way ribbed one: its
              // ribs cross in both directions and its moments come from the
              // coefficient table. Until that table is read, the numbers above
              // are the one-way ribbed ones, and the page says so rather than
              // letting the name stand for a calculation that never ran.
              if (_type == 2 && rows.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    tr('The waffle is still designed on the one-way ribbed path; '
                        'the coefficient table is not read yet.'),
                    style: ts(context, size: 12, color: t.amber),
                  ),
                ),
            ],
          ),
        ),
        // The section, from the same four numbers the fields carry: the one
        // thing a ribbed page was missing is a picture of what it just
        // designed. A waffle's section is not the one-way ribbed one, so it
        // gets the sentence instead of a drawing that would be wrong.
        if (!ribbed && twoWay != null) const SizedBox(height: 18),
        if (!ribbed && twoWay != null) _solidSection(context, t, twoWay),
        if (ribbed)
          const SizedBox(height: 18),
        if (ribbed)
          SectionCard(
            title: tr('The section'),
            subtitle: tr('The same numbers as the fields, drawn to the bay'),
            child: _type == 1 && _rib('ribWidthMm') != null && _rib('ribSpacingMm') != null &&
                    _rib('toppingMm') != null && _rib('ribDepthMm') != null &&
                    _byKey('spanM') != null && _byKey('spanM')! > 0
                ? SizedBox(
                    height: 190,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: RibbedSectionPainter(
                        kind: RibbedKind.ribbed,
                        clearSpaceMm: _rib('ribSpacingMm')!,
                        ribWidthMm: _rib('ribWidthMm')!,
                        toppingMm: _rib('toppingMm')!,
                        depthMm: _rib('ribDepthMm')!,
                        spanM: _byKey('spanM')!,
                        tokens: t,
                        arabic: true,
                      ),
                    ),
                  )
                : Text(
                    tr('The waffle is not drawn yet: its section is not the '
                        'one-way ribbed one.'),
                    style: ts(context, size: 12.5, color: t.amber),
                  ),
          ),
      ],
    );
  }

  /// The table's own cell, with its "to" said in Arabic.
  ///
  /// The digits stay exactly as the table prints them: the cell is
  /// `20 to 40 (50) mm`, and the reader must be able to find that cell. Only the
  /// one English word in it changes.
  String _arabicRange(String cell) => cell.replaceAll(' to ', ' إلى ');

  /// The Arabic half of an engine label. The engine carries both languages in
  /// one string; the screen is Arabic, so it prints one.
  /// A formula is read left to right and never mirrored.
  ///
  /// In an Arabic paragraph the brackets of `MAX(a, b)` come out as `)b ,a(MAX`
  /// and the two middots swap sides: the formula on the page was not the
  /// formula in the code, and a number beside a formula nobody can read has no
  /// support. A sentence the dictionary holds is Arabic and reads right to
  /// left, so the two are told apart by whether the dictionary answered.
  Widget _formula(BuildContext context, String text) {
    // `arOf`, not `tr`: tr asserts that a formula never reaches it, and the
    // point here is the opposite - a formula passes through untouched, a
    // sentence the dictionary holds comes back Arabic.
    final String said = arOf(text);
    final bool sentence = said != text;
    return Directionality(
      textDirection: sentence ? TextDirection.rtl : TextDirection.ltr,
      child: Text(
        said,
        style: ts(context, size: 10.5, color: context.tokens.faint),
      ),
    );
  }

  String _arabicOnly(String label) {
    final List<String> parts = label.split('|');
    if (parts.length < 2) return label.trim();
    for (final String part in parts) {
      if (RegExp(r'[\u0600-\u06FF]').hasMatch(part)) return part.trim();
    }
    return parts.first.trim();
  }

  /// A value that is the verdict word is not a value: the engine hands back its
  /// own verdict in `value` on a few rows, and printing it there puts the same
  /// word on the row twice. An em dash stands where a number should be.
  /// The solid panel's section, drawn from the geometry the report prints: the
  /// concrete strip, the two layers of steel, the cover, the thickness and the
  /// length of strip the detail covers. Every number is the engine's.
  Widget _solidSection(BuildContext context, AppTokens t, TwoWayDesign d) {
    final double shownMm = math.min(d.shortSpan * 1000, 1500.0);
    // The scale the detail is drawn at on a phone, not the sheet's 1:10.
    //
    // A 1:10 strip of 1.5 m is 150 mm of paper plus 62 mm of gutters: on a
    // 320 px card that is 1.5 px per paper millimetre, and the page's own 3 mm
    // numbers land at 4 px - clipped to "Ø12 @ 2...". The card is laid out at
    // 3 px per paper millimetre, which is what a 3 mm number needs to be read,
    // and the denominator is chosen to fit that page.
    const double ppm = 3;
    const double cardPx = 320;
    final double pageW = cardPx / ppm;
    final double den = math.max(
        10.0,
        (shownMm /
                math.max(
                    10.0,
                    pageW -
                        SlabSectionGeometry.gutterLeftMm -
                        SlabSectionGeometry.gutterRightMm))
            .ceilToDouble());
    final double paperW = shownMm / den +
        SlabSectionGeometry.gutterLeftMm +
        SlabSectionGeometry.gutterRightMm;
    // The depth is drawn taller than the width's scale, so a 140 mm slab is a
    // band a phone can read instead of a hairline. The note under the detail
    // says the depth is enlarged - a drawing that enlarges one axis silently
    // is a drawing that lies about its dimensions.
    final double vex = (9.0 / (d.thickness / den)).clamp(1.0, 4.0);
    final double paperH = math.max(
      SlabSectionGeometry.padTopMm +
          d.thickness / den * vex +
          SlabSectionGeometry.underMm +
          6,
      // The mark column is set in the caller's type, so the page has to be
      // tall enough for that type: a 3 mm column needs more paper than the
      // sheet's 2.6 mm one did.
      SlabSectionGeometry.markColumnHeightMm(3.0),
    );
    final double spacingBottom = _spacingFor(d.asPosShort, d.barMm);
    final double spacingTop = _spacingFor(d.asNegShort, d.barMm);
    const String call = '\u00d8{0} @ {1} c/c';
    final SlabSectionGeometry g = SlabSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      thicknessMm: d.thickness,
      coverMm: _byKey('cover') ?? 0,
      barDiaMm: d.barMm,
      spacingPosMm: spacingBottom,
      spacingNegMm: spacingTop,
      hasTopSteel: d.asNegShort > 0,
      shownMm: shownMm,
      scaleDenominator: den,
      // The card prints its numbers at 9 px, which is 3 mm of paper at
      // this page's scale: the geometry measures the lanes for the type
      // it will actually be set in, not for the sheet's 2.6 mm.
      textSizeMm: 3.0,
      verticalExaggeration: vex,
      depthNote: vex > 1.01
          ? trf('the depth is enlarged ×{0}',
              <String>[vex.toStringAsFixed(1)])
          : null,
      barCallBottom: trf(call, <String>[
        d.barMm.toStringAsFixed(0),
        spacingBottom.toStringAsFixed(0),
      ]),
      barCallTop: d.asNegShort > 0
          ? trf(call, <String>[
              d.barMm.toStringAsFixed(0),
              spacingTop.toStringAsFixed(0),
            ])
          : tr('no top steel required'),
      barFaceBottom: tr('bottom'),
      barFaceTop: d.asNegShort > 0 ? tr('top') : tr('no top steel required'),
    );
    return SectionCard(
      title: tr('SECTION'),
      subtitle: tr('the panel, its steel and the two numbers that decide them'),
      child: SizedBox(
        height: paperH * ppm,
        child: CustomPaint(
          size: Size.infinite,
          painter: SlabSectionPainter(
            geometry: g,
            paperWidthMm: paperW,
            paperHeightMm: paperH,
            t: t,
          ),
        ),
      ),
    );
  }

  /// The spacing that carries [asMm2] per metre with [barMm] bars, rounded down
  /// to the set-out grid: the engine's steel turned into the call a bar-bender
  /// reads.
  ///
  /// It is the app's one spacing function, and it takes the code's ceiling as
  /// an argument. This call used to divide and round to ten with no cap at all:
  /// a lightly reinforced panel printed Ø12 @ 320 c/c on the section, which is
  /// a spacing the code forbids and a drawing the fixer builds from. The cap is
  /// 6-2-1-3-4-أ, printed p.6-9: «لا تزيد أكبر مسافة بين أسياخ التسليح الرئيسى
  /// فى مناطق العزوم على ٢٠٠ مم».
  static double _spacingFor(double asMm2, double barMm) => spacingFor(
        asMm2,
        barMm,
        capMm: kSlabMeshMaxSpacingMm,
        grid: BarGrid.setout25,
      );

  String _valueText(Computed r) {
    final String v = r.value.trim();
    if (v.isEmpty) return '—';
    if (v.toUpperCase() == r.state.name.toUpperCase()) return '—';
    return v;
  }

  String _pair(String value, String unit) =>
      '\u2066${value.isEmpty ? '' : value}${unit.isEmpty ? '' : ' $unit'}\u2069'.trim();

  Color? _stateColor(AppTokens t, Verification v) {
    switch (v) {
      case Verification.codeVerified:
        return null;
      case Verification.sheetTable:
        return t.muted;
      case Verification.definition:
        return null;
      case Verification.arithmeticOnly:
        return t.muted;
      case Verification.review:
        return t.amber;
      case Verification.fail:
        return t.rose;
      case Verification.invalid:
        return t.rose;
    }
  }
}
