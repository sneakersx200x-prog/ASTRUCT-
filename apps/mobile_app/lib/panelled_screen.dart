import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'design/sheet_scaffold.dart';
import 'design/tokens.dart';
import 'l10n.dart';
import 'verification/element_checks.dart';
import 'verification/verification_tab.dart';
import 'panelled_beams.dart';
import 'number_input.dart';

// ---- panelled beams (الكمرات المتقاطعة) -------------------------------------
// A grid of beams in two directions, no beam carrying another. 6-2-4 p.6-16 is
// the clause: it is qualitative (a rectangular, triangular or skew grid, a bay
// ratio between 1.0 and 1.5) and prints no distribution coefficients, so the
// shares are the lecture's Grashoff formulas, the perimeter beams' L^2/11 and
// L^2/9 are the lecture's, and the hangers' 0.1 to 0.2 is the lecture's. Every
// one of those three carries PRACTICE with the slide number on the row.
//
// The engine's own numbers are the code's: the flange of 6-3-1-8 Eq [6-27a/b]
// pp.6-38/39, the shear of Eq [4-24] p.4-17 with its ceiling Eq [4-27] p.4-18,
// q_cu Eq [4-29] p.4-19 and the cracked q_cu Eq [4-30] p.4-20 the stirrups are
// designed against, and d's arithmetic is the sheet's own (panelledDepthBasis),
// because the code defines the symbol and prints no formula for it.
class PanelledScreen extends StatefulWidget {
  const PanelledScreen({super.key});

  @override
  State<PanelledScreen> createState() => _PanelledScreenState();
}

class _PanelledScreenState extends State<PanelledScreen> {
  int _tab = 0;

  /// What the engineer stored, or null when he has not chosen.
  String? get _storedMethod => AppState.instance.project?.value<String>(
    'panelled',
    'sharesMethod',
  );

  /// What the lecture's rule picks for the live load entered, or null when
  /// there is no live load to apply it to.
  String? get _ruleMethod {
    final live = _in('liveKnm2');
    if (live == null) return null;
    return panelledMethodFor(liveKnm2: live)?.method;
  }

  /// Which reference supplies the coefficients.
  ///
  /// The engineer's choice wins when he made one, the lecture's rule (slide 7:
  /// at 5.0 kN/m2 or less the C.P. table, above it Grashoff) decides when he
  /// did not, and without a live load the stored choice or the table stands.
  /// Both methods are PRACTICE: 6-2-4 p.6-16 prints no coefficients.
  String get _method => _storedMethod ?? _ruleMethod ?? 'table';

  /// True when the engineer's choice is not the one the rule would make: the
  /// row then says the method is his, and what the lecture says, so a screen
  /// never overrides a reference without saying who did.
  bool get _methodOverridden =>
      _storedMethod != null &&
      _ruleMethod != null &&
      _storedMethod != _ruleMethod;

  ({PanelledShares? shares, String? refusal}) _shares() {
    final short = _in('shortSpanM');
    final long = _in('longSpanM');
    if (short == null || long == null) {
      return (shares: null, refusal: null);
    }
    if (_method == 'grashoff') {
      return (
        shares: panelledShares(longSpanM: long, shortSpanM: short),
        refusal: null,
      );
    }
    return panelledSharesTable(longSpanM: long, shortSpanM: short);
  }

  double? _in(String key) =>
      AppState.instance.project?.value<num>('panelled', key)?.toDouble();

  void _set(String key, double v) {
    AppState.instance.touch('panelled', key, v);
    setState(() {});
  }

  /// The panel load built from the panel's own geometry, when the fields it
  /// needs are entered. Null means the build-up was not filled in - the
  /// engineer typed W_av - not that the load is zero.
  ({
    double slabKnm2,
    double beamKN,
    double areaM2,
    double averageKnm2,
    String basis,
  })?
  get _average {
    final covering = _in('coveringKnm2');
    final live = _in('liveKnm2');
    final length = _in('totalBeamLengthM');
    final short = _in('shortSpanM');
    final long = _in('longSpanM');
    final ts = _in('slabThicknessMm');
    final width = _in('beamWidthMm');
    final depth = _in('beamDepthMm');
    if (covering == null ||
        live == null ||
        length == null ||
        short == null ||
        long == null ||
        ts == null ||
        width == null ||
        depth == null) {
      return null;
    }
    return panelledAverageLoad(
      shortSpanM: short,
      longSpanM: long,
      slabThicknessMm: ts,
      coveringKnm2: covering,
      liveKnm2: live,
      beamWidthMm: width,
      beamDepthMm: depth,
      totalBeamLengthM: length,
    );
  }

  /// The load the beams are designed on: the build-up when it is filled in,
  /// otherwise the number the engineer typed.
  double? get _w => _average?.averageKnm2 ?? _in('wAverageKnm2');

  /// The sentence under the method field: which number decided, who decided,
  /// and what the lecture says when the two disagree.
  String? _methodNote() {
    final live = _in('liveKnm2');
    final rule = _ruleMethod;
    final ruleName = rule == 'grashoff'
        ? (isArabic ? 'معادلات جراشوف' : 'the Grashoff formulas')
        : (isArabic
              ? 'جدول د. شاكر البهيري ص.١٧٨'
              : "Dr Shaker El-Beheiry's table p.178");
    final chosenName = _method == 'grashoff'
        ? (isArabic ? 'معادلات جراشوف' : 'the Grashoff formulas')
        : (isArabic
              ? 'جدول د. شاكر البهيري ص.١٧٨'
              : "Dr Shaker El-Beheiry's table p.178");
    if (live == null) {
      return isArabic
          ? 'مفيش حمل حي متسجل، فالمعاملات هي اختيارك ($chosenName). '
                'قاعدة المحاضرة (سلايد ٧) بتختار بالحمل الحي.'
          : 'no live load is entered, so the coefficients are your choice '
                '($chosenName). The lecture rule (slide 7) picks on the live '
                'load.';
    }
    final value = live.toStringAsFixed(1);
    if (_methodOverridden) {
      return isArabic
          ? 'اختيارك: $chosenName. والمحاضرة (سلايد ٧) بتقول $ruleName عند حمل حي '
                '$value kN/m² (الحد ٥٫٠)، فإنت مخالفها بقرارك. 6-2-4 ص.٦-١٦ مابيطبعش القاعدة.'
          : 'your choice: $chosenName. The lecture (slide 7) says $ruleName at '
                'a live load of $value kN/m² against its 5.0, so this is your '
                'departure from it. 6-2-4 p.6-16 prints no such rule.';
    }
    final side = _method == 'grashoff'
        ? (isArabic ? 'أكبر من' : 'above')
        : (isArabic ? 'عند أو أقل من' : 'at or under');
    return isArabic
        ? 'الحمل الحي $value kN/m² $side الحد ٥٫٠ بتاع المحاضرة سلايد ٧، فـ'
              '$chosenName هي اللي بتشتغل. 6-2-4 ص.٦-١٦ مابيطبعش القاعدة.'
        : 'the live load $value kN/m² is $side the 5.0 of lecture slide 7, so '
              '$chosenName apply. 6-2-4 p.6-16 prints no such rule.';
  }

  /// The moments of a beam running over the bays the engineer enters, or null
  /// when there is one bay or no number: one bay is the panel this sheet
  /// already designs.
  ({
    double maxSaggingKNm,
    double maxHoggingKNm,
    double designMomentKNm,
    double designShearKN,
    String basis,
  })?
  get _continuous {
    final bays = _in('bays');
    final w = _w;
    final short = _in('shortSpanM');
    final spacing = _in('b1SpacingM');
    if (bays == null || bays < 2 || w == null || short == null) return null;
    if (spacing == null) return null;
    final shares = _shares().shares;
    if (shares == null) return null;
    return panelledContinuousMoments(
      bays: bays.round(),
      spanM: short,
      lineLoadKNm: w * shares.alpha * spacing,
    );
  }

  /// The depth the lecture's L/16 gives for the short-direction beam, or null
  /// when its span is not entered.
  double? get _depthSuggestionMm {
    final short = _in('shortSpanM');
    if (short == null) return null;
    return panelledBeamDepthSuggestionMm(spanM: short);
  }

  /// The panel's area, computed from the two spans. It is not an input: a
  /// typed area that disagrees with the spans is a second truth.
  double? get _areaM2 {
    final short = _in('shortSpanM');
    final long = _in('longSpanM');
    if (short == null || long == null) return null;
    return short * long;
  }

  /// The slab of the grid, when the fields it needs are there.
  ({
    double tsLowMm,
    double tsHighMm,
    double wsKnm2,
    double dShortMm,
    double dLongMm,
    String basis,
  })?
  get _slab {
    final covering = _in('coveringKnm2');
    final live = _in('liveKnm2');
    final short = _in('shortSpanM');
    final ts = _in('slabThicknessMm');
    if (covering == null || live == null || short == null || ts == null) {
      return null;
    }
    return panelledSlabFor(
      shortSpanM: short,
      slabThicknessMm: ts,
      coveringKnm2: covering,
      liveKnm2: live,
    );
  }

  List<String> get _unset => [
    for (final entry in {
      if (_average == null) 'W_av kN/m²': 'wAverageKnm2',
      'short span m': 'shortSpanM',
      'long span m': 'longSpanM',
      'B1 spacing m': 'b1SpacingM',
      'B2 spacing m': 'b2SpacingM',
      'beam width mm': 'beamWidthMm',
      'beam depth mm': 'beamDepthMm',
      'slab thickness mm': 'slabThicknessMm',
      'cover mm': 'coverMm',
      'fcu': 'fcu',
      'fy': 'fy',
      'B3/B4 area factor m': 'areaFactorM',
      'B4 area factor m': 'b4AreaFactorM',
      'B3/B4 width mm': 'perimeterWidthMm',
      'B3/B4 depth mm': 'perimeterDepthMm',
      'B3 span m': 'b3SpanM',
      'B4 span m': 'b4SpanM',
    }.entries)
      if (_in(entry.value) == null) entry.key,
  ];

  /// The share one direction takes, and the beam designed on it.
  PanelledBeamDesign? _beam({required bool shortDirection}) {
    final w = _w;
    final short = _in('shortSpanM');
    final long = _in('longSpanM');
    final spacing = _in(shortDirection ? 'b1SpacingM' : 'b2SpacingM');
    final other = _in(shortDirection ? 'b2SpacingM' : 'b1SpacingM');
    final width = _in('beamWidthMm');
    final depth = _in('beamDepthMm');
    final slab = _in('slabThicknessMm');
    final cover = _in('coverMm');
    final fcu = _in('fcu');
    final fy = _in('fy');
    if (w == null ||
        short == null ||
        long == null ||
        spacing == null ||
        other == null ||
        width == null ||
        depth == null ||
        slab == null ||
        cover == null ||
        fcu == null ||
        fy == null) {
      return null;
    }
    final shares = _shares().shares;
    if (shares == null) return null;
    return panelledBeamFor(
      wAverageKnm2: w,
      share: shortDirection ? shares.alpha : shares.beta,
      spacingM: spacing,
      spanM: shortDirection ? short : long,
      otherSpacingM: other,
      slabThicknessMm: slab,
      beamWidthMm: width,
      beamDepthMm: depth,
      coverMm: cover,
      barMm: 22,
      fcu: fcu,
      fy: fy,
      // cl 4-2-1-2-4-ج: 0.25 per cent of A_c for mild steel, 0.15 to 0.18 for
      // deformed. The grade says which, at the same boundary the bend diameter
      // uses in development_length.dart. Not stated stays null and the mild
      // figure stands in, which is the heavier of the two.
      mildSteel: fy > 0 ? fy <= 240 : null,
    );
  }

  /// The comparison line under the stirrups.
  ///
  /// The engine designs against Eq [4-30] p.4-20, the cracked q_cu of
  /// 0.12 sqrt(fcu/gammaC). The lecture used 0.24 sqrt, so the same section
  /// gives two spacings; the line prints both so the difference is a number on
  /// the sheet rather than a sentence about a difference.
  String _qCuLine(PanelledBeamDesign d, double fcu, double fy, double b) {
    final lectureQ = 0.24 * _sqrt(fcu / 1.5);
    final qSuLecture = d.qU > lectureQ ? d.qU - lectureQ : 0.0;
    final stirrupArea = 2 * 3.141592653589793 * 8 * 8 / 4;
    final sLecture = qSuLecture <= 0 || b <= 0
        ? null
        : stirrupArea * (fy / 1.15) / (b * qSuLecture);
    final here = d.stirrupSpacingMm.isFinite
        ? '${d.stirrupSpacingMm.toStringAsFixed(0)} mm'
        : 'none needed';
    return 'q_cu(cracked) = ${d.qCuCracked.toStringAsFixed(3)} N/mm2 from '
        'Eq [4-30] p.4-20 gives $here. The lecture used '
        '0.24 sqrt(fcu/gammaC) = ${lectureQ.toStringAsFixed(3)}, which would '
        'give ${sLecture == null ? "no stirrups" : "${sLecture.toStringAsFixed(0)} mm"}. '
        'The code value is the one designed to.';
  }

  static double _sqrt(double x) {
    var g = x / 2;
    for (var i = 0; i < 40; i++) {
      g = 0.5 * (g + x / g);
    }
    return g;
  }

  @override
  Widget build(BuildContext context) {
    final b1 = _beam(shortDirection: true);
    final b2 = _beam(shortDirection: false);
    final refused =
        (b1 != null && b1.refusal != null) ||
        (b2 != null && b2.refusal != null);
    // Every field is filled and the shares are known, yet no beam came back:
    // the engine refused an input rather than invent a size. That is said on
    // the sheet, not left as an empty row.
    final invalid = _unset.isEmpty && _shares().shares != null && b1 == null;
    return SheetScaffold(
      unsetInputs: _unset,
      title: 'Panelled beams',
      subtitle: 'GRID / 6-2-4',
      stateWord: _unset.isNotEmpty || refused || invalid
          ? 'REVIEW'
          : (b1 == null ? 'EMPTY' : 'OPEN'),
      stateColor: _unset.isNotEmpty || refused || invalid
          ? context.palette.review
          : context.palette.pass,
      tabs: const ['DESIGN', 'INPUTS', 'CHECKS AND TESTS'],
      tabIndex: _tab,
      onTab: (i) => setState(() => _tab = i),
      children: _tab == 0
          ? _designTab(b1, b2, invalid)
          : (_tab == 1
                ? _inputsTab()
                : [VerificationTab(sheet: panelledVerification(b1, b2))]),
    );
  }

  List<Widget> _designTab(
    PanelledBeamDesign? b1,
    PanelledBeamDesign? b2, [
    bool invalid = false,
  ]) {
    final table = _shares();
    final shares = table.shares;
    return [
      if (invalid)
        _block(
          isArabic
              ? 'مدخلات غير صالحة: الحساب اترفض لأن أحد المدخلات مش رقم صالح. '
                    'البرنامج مابيدّيش قطر بديل من عنده.'
              : 'Invalid inputs: the design was refused because an input is '
                    'not a valid number. No bar size is invented in its place.',
        ),
      // The clause is qualitative, and that is the first thing the sheet says:
      // a reader who expects a coefficient from the code has to know it is not
      // there before he reads the numbers below.
      _block(
        isArabic
            ? 'بيطلب البند ‎6-2-4‎ صفحة ‎6-16‎ شبكة كمرات مستطيلة أو مثلثة أو مائلة بنسبة '
                  'بحر بين ‎1.0‎ و‎1.5‎، وتحليل بخطوط الخضوع مع اتزان وتوافق، '
                  'وكمرات ‎6-3-1-6‎. البند مابيطبعش معاملات توزيع، فالمعاملات '
                  'اللي تحت جاية من المرجع اللي بعده: '
                  '${_method == 'grashoff' ? 'معادلات جراشوف (الخيار المختار)' : 'جدول د. شاكر البهيري صفحة ‎178‎ (الافتراضي)'}'
                  '، وموسومة PRACTICE على السطر.'
            : '6-2-4 p.6-16 asks for a rectangular, triangular or skew grid '
                  'with a bay ratio between 1.0 and 1.5, an analysis by '
                  'yield-line theory with equilibrium and compatibility, and '
                  'the beams of 6-3-1-6. It prints no distribution '
                  'coefficients, so the coefficients below come from the next '
                  'reference: '
                  '${_method == 'grashoff' ? 'Grashoff\'s formulas (the option chosen)' : 'Dr Shaker El-Beheiry\'s table, p.178 (the default)'}'
                  ', marked PRACTICE on the row.',
      ),
      if (table.refusal != null) ...[
        const SizedBox(height: 8),
        _block(table.refusal!),
      ],
      const SizedBox(height: 10),
      SectionLabel(
        tr('THE SHARES'),
        trailing: _method == 'grashoff'
            ? 'PRACTICE | slide 7'
            : 'PRACTICE | Shaker p.178',
      ),
      const SizedBox(height: 4),
      SheetValue(
        label: tr('Span ratio g'),
        value: shares == null
            ? tr('not set')
            : shares.spanRatio.toStringAsFixed(2),
        source: '6-2-4 p.6-16',
        note: shares == null
            ? null
            : (shares.spanRatio < 1.0 || shares.spanRatio > 1.5
                  ? (isArabic
                        ? 'النسبة ${shares.spanRatio.toStringAsFixed(2)} خارج الحد ١٫٠ إلى ١٫٥ اللي بيطلبه 6-2-4 ص.٦-١٦'
                        : 'the ratio ${shares.spanRatio.toStringAsFixed(2)} is outside the 1.0 to 1.5 that 6-2-4 p.6-16 asks for')
                  : (isArabic
                        ? 'النسبة ${shares.spanRatio.toStringAsFixed(2)} داخل الحد ١٫٠ إلى ١٫٥ بتاع 6-2-4 ص.٦-١٦'
                        : 'the ratio ${shares.spanRatio.toStringAsFixed(2)} is inside the 1.0 to 1.5 of 6-2-4 p.6-16')),
      ),
      SheetValue(
        label: tr('Panel area'),
        value: _areaM2 == null ? tr('not set') : _areaM2!.toStringAsFixed(1),
        unit: unitOf('m²'),
        source: isArabic
            ? 'المحاضرة سلايد ١ — مش بند'
            : 'lecture slide 1 - not a clause',
        note: _areaM2 == null
            ? null
            : (_areaM2! > 400
                  ? (isArabic
                        ? 'المساحة ${_areaM2!.toStringAsFixed(1)} m² فوق الحد ٤٠٠ m² اللي المحاضرة بتطبعه في سلايد ١'
                        : 'the area ${_areaM2!.toStringAsFixed(1)} m² is over the 400 m² the lecture prints on slide 1')
                  : (isArabic
                        ? 'المساحة ${_areaM2!.toStringAsFixed(1)} m² تحت الحد ٤٠٠ m² بتاع سلايد ١'
                        : 'the area ${_areaM2!.toStringAsFixed(1)} m² is under the 400 m² of slide 1')),
      ),
      SheetValue(
        label: tr('alpha, short direction'),
        value: shares == null ? tr('not set') : shares.alpha.toStringAsFixed(4),
        note: _method == 'grashoff'
            ? tr('the share of W_av the beams spanning the short way take')
            : tr('multiplies W_av for the beams spanning the short way'),
      ),
      SheetValue(
        label: tr('beta, long direction'),
        value: shares == null ? tr('not set') : shares.beta.toStringAsFixed(4),
        note: _method == 'grashoff'
            ? tr('alpha + beta = 1 by the formula, not by the code')
            : tr('multiplies W_av for the beams spanning the long way'),
      ),
      SheetValue(
        label: tr('Which method, and why'),
        value: _method == 'grashoff' ? tr('Grashoff') : tr('Shaker table'),
        source: _methodOverridden
            ? (isArabic ? 'اختيار المستخدم' : "the user's choice")
            : 'PRACTICE | lecture 2 slide 7',
        note: _methodNote(),
      ),
      if (_average != null) ...[
        const SizedBox(height: 10),
        SectionLabel(tr('THE PANEL LOAD'), trailing: '3-2-1-1 p.3-2'),
        const SizedBox(height: 4),
        SheetValue(
          label: tr('W_av, built from the panel'),
          value: _average!.averageKnm2.toStringAsFixed(2),
          unit: unitOf('kN/m²'),
          source: _average!.basis,
          note: isArabic
              ? 'البلاطة ${_average!.slabKnm2.toStringAsFixed(2)} + وزن الشبكة ${_average!.beamKN.toStringAsFixed(1)} kN على ${_average!.areaM2.toStringAsFixed(1)} m²'
              : 'the slab ${_average!.slabKnm2.toStringAsFixed(2)} + the grid ${_average!.beamKN.toStringAsFixed(1)} kN over ${_average!.areaM2.toStringAsFixed(1)} m²',
        ),
      ],
      if (_slab != null) ...[
        const SizedBox(height: 10),
        SectionLabel(tr('THE SLAB'), trailing: '4-3-1-3-2 · lecture 6-8'),
        const SizedBox(height: 4),
        SheetValue(
          label: tr('Slab thickness'),
          value: _in('slabThicknessMm')!.toStringAsFixed(0),
          unit: 'mm',
          source: '4-3-1-3-2 p.4-66',
          note: isArabic
              ? 'المحاضرة: من ${_slab!.tsLowMm.toStringAsFixed(0)} إلى ${_slab!.tsHighMm.toStringAsFixed(0)} mm (Ls/45 إلى Ls/35)'
              : 'the lecture: ${_slab!.tsLowMm.toStringAsFixed(0)} to ${_slab!.tsHighMm.toStringAsFixed(0)} mm (Ls/45 to Ls/35)',
        ),
        SheetValue(
          label: tr("Slab's own load ws"),
          value: _slab!.wsKnm2.toStringAsFixed(2),
          unit: unitOf('kN/m²'),
          source: '3-2-1-1 p.3-2',
        ),
        SheetValue(
          label: tr('d, short direction'),
          value: _slab!.dShortMm.toStringAsFixed(0),
          unit: 'mm',
          source: isArabic
              ? 'المحاضرة سلايد ٨ — مش بند'
              : 'lecture slide 8 - not a clause',
          note: 'ts - 20',
        ),
        SheetValue(
          label: tr('d, long direction'),
          value: _slab!.dLongMm.toStringAsFixed(0),
          unit: 'mm',
          source: isArabic
              ? 'المحاضرة سلايد ٨ — مش بند'
              : 'lecture slide 8 - not a clause',
          note: 'ts - 30',
        ),
        SheetValue(
          label: tr("Slab's main steel"),
          value: panelledSlabSteelMm2PerM.toStringAsFixed(0),
          unit: unitOf('mm²/m'),
          source: panelledSlabSteelBasis,
        ),
      ],
      if (_continuous != null) ...[
        const SizedBox(height: 10),
        SectionLabel(tr('OVER SEVERAL BAYS'), trailing: 'continuous_beam.dart'),
        const SizedBox(height: 4),
        SheetValue(
          label: tr('Governing moment'),
          value: _continuous!.designMomentKNm.toStringAsFixed(1),
          unit: unitOf('kNm'),
          source: _continuous!.basis,
          note: isArabic
              ? 'موجب ${_continuous!.maxSaggingKNm.toStringAsFixed(1)} وسالب ${_continuous!.maxHoggingKNm.toStringAsFixed(1)} عند الركيزة، والقص من ناحية واحدة ${_continuous!.designShearKN.toStringAsFixed(1)} kN. الكمرات اللي فوق مصممة على باكية واحدة. معامل التخفيف RF مش مطبّق: الكود والمحاضرة مابيوصفوش شكل الترخيم في شبكة مستمرة — لو عايزه، طبّقه إنت على الناتج.'
              : 'sagging ${_continuous!.maxSaggingKNm.toStringAsFixed(1)} and hogging ${_continuous!.maxHoggingKNm.toStringAsFixed(1)} at the support, one-sided shear ${_continuous!.designShearKN.toStringAsFixed(1)} kN. The beams above are designed on one bay. The panel reduction RF is not applied: the code and the lecture describe no deflection shape for a continuous grid - if you want it, apply it to this result yourself.',
        ),
      ],
      const SizedBox(height: 10),
      for (final entry in [
        (tr('B1, short direction'), b1),
        (tr('B2, long direction'), b2),
      ]) ...[
        SectionLabel(entry.$1, trailing: '6-3-1-8'),
        const SizedBox(height: 4),
        if (entry.$2 == null)
          _block(tr('Not designed: a field is empty.'))
        else if (entry.$2!.refusal != null)
          _block(entry.$2!.refusal!)
        else ...[
          SheetValue(
            label: tr('Line load'),
            value: entry.$2!.lineLoadKNm.toStringAsFixed(2),
            unit: unitOf('kN/m'),
            note: tr('share × spacing × W_av'),
          ),
          SheetValue(
            label: tr('Moment wL²/8'),
            value: entry.$2!.momentKNm.toStringAsFixed(1),
            unit: unitOf('kNm'),
          ),
          SheetValue(
            label: tr('after the sin theta reduction'),
            value: entry.$2!.designMomentKNm.toStringAsFixed(1),
            unit: unitOf('kNm'),
            note:
                'theta ${entry.$2!.angleDeg.toStringAsFixed(1)}°, '
                'RF ${entry.$2!.reduction.toStringAsFixed(3)}',
          ),
          SheetValue(
            label: tr('Flange b'),
            value: entry.$2!.flangeWidthMm.toStringAsFixed(0),
            unit: 'mm',
            source: '6-3-1-8 Eqs [6-27a] [6-27b] pp.6-38, 6-39',
            note: tr('the least of 16 ts + b, the spacing, and b + L/5'),
          ),
          SheetValue(
            label: tr('Effective depth d'),
            value: entry.$2!.effectiveDepthMm.toStringAsFixed(1),
            unit: 'mm',
            source: panelledDepthBasis,
            note: '${tr('to the level of As, so the centre of the layers')} · '
                'phi ${entry.$2!.barMm.toStringAsFixed(0)}',
          ),
          SheetValue(
            label: tr('Steel As'),
            value: entry.$2!.asMm2.toStringAsFixed(0),
            unit: unitOf('mm²'),
            source: '4-2-1-2-4-ج p.4-10',
            note:
                '${entry.$2!.bars} · ${entry.$2!.layers} layer(s) · '
                '${entry.$2!.governedByMinimum ? tr('the minimum governs') : tr('the moment governs')} · '
                '${entry.$2!.minNote}',
          ),
          SheetValue(
            label: tr('q_u'),
            value: entry.$2!.qU.toStringAsFixed(2),
            unit: 'N/mm²',
            source: 'Eq [4-24] p.4-17',
          ),
          SheetValue(
            label: tr('q_umax'),
            value: entry.$2!.qUmax.toStringAsFixed(2),
            unit: 'N/mm²',
            source: 'Eq [4-27] p.4-18',
          ),
          SheetValue(
            label: tr('Stirrups'),
            value: entry.$2!.stirrupSpacingMm.isFinite
                ? entry.$2!.stirrupSpacingMm.toStringAsFixed(0)
                : tr('none'),
            unit: entry.$2!.stirrupSpacingMm.isFinite ? 'mm' : '',
            source: 'Eq [4-33] p.4-20 and Eq [4-34] p.4-21',
            note: _qCuLine(
              entry.$2!,
              _in('fcu') ?? 0,
              _in('fy') ?? 0,
              _in('beamWidthMm') ?? 0,
            ),
          ),
        ],
        const SizedBox(height: 10),
      ],
      SectionLabel(
        tr('PERIMETER BEAMS B3/B4'),
        trailing: 'PRACTICE | slides 20-31',
      ),
      const SizedBox(height: 4),
      ..._perimeterRows(),
      const SizedBox(height: 10),
      SectionLabel(tr('HANGERS'), trailing: 'PRACTICE | slide 19'),
      const SizedBox(height: 4),
      if (b1 != null && b1.asMm2 > 0) ...[
        SheetValue(
          label: tr('At a crossing, from B1'),
          value:
              '${hangerSteelFor(b1.asMm2).low.toStringAsFixed(0)} – '
              '${hangerSteelFor(b1.asMm2).high.toStringAsFixed(0)}',
          unit: unitOf('mm²'),
          source: hangerSteelFor(b1.asMm2).basis,
        ),
      ] else
        _block(tr('The crossing beam has no steel yet.')),
    ];
  }

  List<Widget> _perimeterRows() {
    final w = _in('wAverageKnm2');
    final factor = _in('areaFactorM');
    final width = _in('perimeterWidthMm');
    final depth = _in('perimeterDepthMm');
    final cover = _in('coverMm');
    final fcu = _in('fcu');
    final fy = _in('fy');
    final b3 = _in('b3SpanM');
    final b4 = _in('b4SpanM');
    if (w == null ||
        factor == null ||
        width == null ||
        depth == null ||
        cover == null ||
        fcu == null ||
        fy == null ||
        b3 == null ||
        b4 == null) {
      return [_block(tr('Not designed: a field is empty.'))];
    }
    final factor4 = _in('b4AreaFactorM') ?? factor;
    final extra4 = _in('b4ExtraKNm') ?? 0.0;
    return [
      for (final entry in [
        (tr('B3, spanning the short way'), b3, factor, 0.0),
        (tr('B4, spanning the long way'), b4, factor4, extra4),
      ])
        Builder(
          builder: (context) {
            final beam = perimeterBeamFor(
              wAverageKnm2: w,
              areaFactorM: entry.$3,
              extraKNm: entry.$4,
              spanM: entry.$2,
              beamWidthMm: width,
              beamDepthMm: depth,
              coverMm: cover,
              barMm: 22,
              fcu: fcu,
              fy: fy,
              mildSteel: fy > 0 ? fy <= 240 : null,
            );
            if (beam == null)
              return _block(tr('Not designed: a field is empty.'));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetValue(
                  label: entry.$1,
                  value: '${beam.lineLoadKNm.toStringAsFixed(2)} kN/m',
                  source: beam.basis,
                  note:
                      'own weight ${beam.selfWeightKNm.toStringAsFixed(2)} '
                      '+ ${entry.$3.toStringAsFixed(3)} × ${w.toStringAsFixed(2)}'
                      '${entry.$4 == 0 ? "" : " + ${entry.$4.toStringAsFixed(2)}"}',
                ),
                SheetValue(
                  label: tr('M at the edge, wL²/11'),
                  value: beam.momentEdgeKNm.toStringAsFixed(1),
                  unit: unitOf('kNm'),
                ),
                SheetValue(
                  label: tr('M inside, wL²/9'),
                  value: beam.momentInteriorKNm.toStringAsFixed(1),
                  unit: unitOf('kNm'),
                  note:
                      '${tr('designed for')} '
                      '${beam.designMomentKNm.toStringAsFixed(1)} kNm',
                ),
                SheetValue(
                  label: tr('Steel As'),
                  value: beam.asMm2.toStringAsFixed(0),
                  unit: unitOf('mm²'),
                  source:
                      'minimum 4-2-1-2-4-ج p.4-10: '
                      '${beam.asMinClauseMm2.toStringAsFixed(0)} mm2. '
                      'Lecture 2 slide 30: 1.1/fy b d = '
                      '${beam.asMinMm2.toStringAsFixed(0)} mm2, practice.',
                  note:
                      '${beam.bars} · '
                      '${beam.governedByMinimum ? "the minimum governs" : "the moment governs"} · '
                      '${beam.minNote}',
                ),
              ],
            );
          },
        ),
    ];
  }

  List<Widget> _inputsTab() {
    return [
      SectionLabel(tr('THE GRID'), trailing: tr('YOURS TO SET')),
      const SizedBox(height: 8),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _num('W_av kN/m²', 'wAverageKnm2'),
          _num('Covering kN/m²', 'coveringKnm2'),
          _num('Live load kN/m²', 'liveKnm2'),
          _num('Grid length m', 'totalBeamLengthM'),
          _num('Short span m', 'shortSpanM'),
          _num('Long span m', 'longSpanM'),
          _num('Bays in the grid', 'bays'),
          _num('B1 spacing m', 'b1SpacingM'),
          _num('B2 spacing m', 'b2SpacingM'),
        ],
      ),
      const SizedBox(height: 12),
      SectionLabel(tr('THE COEFFICIENTS'), trailing: '6-2-4 is silent'),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final entry in [
            ('table', tr('Shaker table')),
            ('grashoff', tr('Grashoff')),
          ])
            ChoiceChip(
              label: Text(entry.$2),
              selected: _method == entry.$1,
              onSelected: (_) {
                AppState.instance.project?.setValue(
                  'panelled',
                  'sharesMethod',
                  entry.$1,
                );
                setState(() {});
              },
            ),
        ],
      ),
      const SizedBox(height: 6),
      _block(
        isArabic
            ? 'الكود مابيطبعش معاملات توزيع (‎6-2-4‎ صفحة ‎6-16‎)، فالمرجع اللي بعده '
                  'في الترتيب هو جدول د. شاكر البهيري (صفحة ‎178‎) وهو الافتراضي. '
                  'جراشوف هو الخيار التاني. الاتنين مابيدوش نفس الأرقام، '
                  'وألفا وبيتا في الجدول مش أنصبة: بيضربوا W_av، فمجموعهم مش ‎1‎.'
            : 'The code prints no distribution coefficients (6-2-4 p.6-16), so '
                  'the first reference after it is Dr Shaker El-Beheiry\'s '
                  'table (p.178) and it is the default. Grashoff is the other '
                  'option. The two do not give the same numbers, and the '
                  'table\'s alpha and beta are not shares: they multiply W_av, '
                  'so they do not add to one.',
      ),
      const SizedBox(height: 12),
      SectionLabel(tr('THE BEAM'), trailing: '6-3-1-6'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _num('Width mm', 'beamWidthMm'),
          _num('Depth mm', 'beamDepthMm'),
          _num('Slab mm', 'slabThicknessMm'),
          _num('Cover mm', 'coverMm'),
          _num('fcu', 'fcu'),
          _num('fy', 'fy'),
        ],
      ),
      if (_depthSuggestionMm != null) ...[
        const SizedBox(height: 6),
        SheetValue(
          label: tr('Depth the lecture suggests'),
          value: _depthSuggestionMm!.toStringAsFixed(0),
          unit: 'mm',
          source: isArabic
              ? 'المحاضرة سلايد ٩ — L/16، PRACTICE، مش بند'
              : 'lecture slide 9 - L/16, PRACTICE, not a clause',
          note: isArabic
              ? 'مقترح للبحر ${_in('shortSpanM')!.toStringAsFixed(1)} m (B1). '
                    'البرنامج مابيغيّرش العمق اللي إنت كتبته.'
              : 'offered for the ${_in('shortSpanM')!.toStringAsFixed(1)} m span '
                    '(B1). The depth you entered is not changed.',
        ),
      ],
      const SizedBox(height: 12),
      SectionLabel(tr('THE PERIMETER BEAM'), trailing: 'PRACTICE | slide 21'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _num('Area factor m', 'areaFactorM'),
          _num('B4 area factor m', 'b4AreaFactorM'),
          _num('B4 extra kN/m', 'b4ExtraKNm'),
          _num('Width mm', 'perimeterWidthMm'),
          _num('Depth mm', 'perimeterDepthMm'),
          _num('B3 span m', 'b3SpanM'),
          _num('B4 span m', 'b4SpanM'),
        ],
      ),
      const SizedBox(height: 6),
      _block(
        isArabic
            ? 'معامل المساحة هو مساحة البلاطة اللي بيشيلها متر واحد من كمرة '
                  'المحيط، بالمتر. مثال المحاضرة بياخد ‎2.625‎ م؛ مفيش قاعدة '
                  'مطبوعة بتدي الرقم ده، فبيتدخل هنا بدل ما يتفترض.'
            : 'The area factor is the panel area one metre of perimeter beam '
                  'carries, in m. The lecture\'s worked example uses 2.625 m; '
                  'no printed rule gives it, so it is entered here rather than '
                  'assumed.',
      ),
      const SizedBox(height: 6),
      _block(
        isArabic
            ? 'كمرة المحيط بتمتد بين كمرات الشبكة، فبحرها بيجي من تخطيط '
                  'الكمرات مش من البلاطة: مثال المحاضرة بياخد ‎5.25‎ م لB‎3‎ '
                  'و‎6.0‎ م لB‎4‎ على بلاطة ‎10.5‎ × ‎12.0‎. بيتدخل هنا بدل ما '
                  'يتشتق من البلاطة.'
            : 'The perimeter beam spans between the grid beams, so its span is '
                  'the beam layout\'s, not the bay\'s: the lecture\'s worked '
                  'example uses 5.25 m for B3 and 6.0 m for B4 on a 10.5 x '
                  '12.0 bay. It is entered here rather than derived from the '
                  'bay.',
      ),
    ];
  }

  Widget _num(String label, String key) {
    final v = _in(key);
    return SizedBox(
      width: 118,
      child: TextFormField(
        initialValue: v == null
            ? ''
            : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v'),
        // A stored value is not a hint: it is drawn in the sheet's own ink, so
        // an entered number cannot be mistaken for placeholder text.
        style: TextStyle(color: context.palette.ink, fontSize: 13),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: tr(label)),
        onChanged: (t) {
          final p = parseNumber(t);
          if (p == null || p <= 0) return;
          _set(key, p);
        },
      ),
    );
  }

  Widget _block(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.palette.review.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.palette.review.withValues(alpha: 0.55),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          height: lineHeight(1.5),
          color: context.palette.ink,
        ),
      ),
    );
  }
}
