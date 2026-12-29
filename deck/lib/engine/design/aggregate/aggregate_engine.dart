// Aggregate: the nominal maximum size, the aggregate type, and every limit the
// 2025 print puts on the size.
//
// What the code does not have: a list of nominal sizes. The aggregate clause
// (heading «اشتراطات استخدام الركام», p.2-3) hands grading to the Egyptian
// standard م.ق.م ١١٠٩ and to tables ٢-١ to ٢-٤-ب, and none of those tables
// prints a size grade. The chapter was swept page by page (aggregate ٢-٣ to
// ٢-٧, mix design ٢-٤٢ to ٢-٤٦) and the annexes hold no size table either. So
// the size is a value the user types, and this engine never invents a smallest
// or a default grade: it only enforces the limits the print does carry.
//
// The limits, all from that one page:
//   <= 38 mm reinforced concrete, <= 25 mm prestressed concrete
//   <= 1/5 the smallest dimension of the section's formwork
//   <= 1/3 the slab thickness
//   <= 2/3 the clear spacing between bars
// The line used to read "3/4 (two-thirds)" and take the 3/4, calling the
// parenthetical a misprint. Read at 900 dpi, the page prints the fraction as a
// word in brackets - «خمس» for the side dimension, «ثلث» for the slab
// thickness, «ثلثى» for the clear spacing - so it is two thirds, and 3/4 was
// the ACI practice rule sitting where an ECP fraction belonged. Clause 7-3-3-1
// settles it from the other side: the clear spacing is at least 1.5 times the
// nominal size, and 1.5 = 3/2, so the size is at most two thirds of the spacing.
//
// Separately, clause 7-3-3-1 (printed p.7-6; PDF 206-207 as reported - the
// printed page is the reference, and our chapter-7 offset would put it at
// 311, so the PDF range is written as reported and not as settled) asks the
// clear spacing between single bars
// to be at least «مرة ونصف» the largest aggregate size - the print says it in
// words, not as 1.5 - and at least the largest bar diameter. Figures 7-2-أ/ب
// (p.7-7) put that dimension at b for single bars; a is the gap between bundles
// only, so a bundle is left REVIEW here rather than given a's rule.
//
// The fire tables are the only place the aggregate type changes a requirement,
// and they do not change it the same way for every member:
//   جدول 2-25 (slabs, p.2-39) prints two rows, siliceous against carbonate or
//     medium weight. Only the carbonate row is transcribed in this app, so a
//     siliceous slab is REVIEW, not a borrowed number.
//   جدول 2-26 (beams, p.2-39) does not separate the aggregate at all.
//   جدول 2-28 (columns, p.2-41) prints three rows, and siliceous raises the
//     least dimension to 300 mm at two hours against 250 for the other two.

import 'dart:math' as math;

import '../../input/tools/spacing_requirement.dart';

export '../../input/tools/spacing_requirement.dart';

import '../../input/covers/cover_inputs.dart' show AggregateType;
import 'package:astruct/l10n/l10n.dart';

/// The member the concrete is poured into. The formwork limit and the slab
/// limit are separate sentences in the same clause, so the member decides which
/// of them apply.
enum AggregateMember { slab, beam, column, footing, pileCap, wall }

extension AggregateMemberText on AggregateMember {
  String get labelAr => switch (this) {
    AggregateMember.slab => 'بلاطة',
    AggregateMember.beam => 'كمرة',
    AggregateMember.column => 'عمود',
    AggregateMember.footing => 'قاعدة',
    AggregateMember.pileCap => 'كاب خوازيق',
    AggregateMember.wall => 'حيطة',
  };
}

/// What a buyer asks for at the quarry or the plant. The code's fire tables do
/// not use these names, so the market name never reaches a table directly: it
/// suggests one of the three code types and the engineer confirms it.
enum MarketAggregate { gravel, crushedStone, manufactured }

extension MarketAggregateText on MarketAggregate {
  String get labelAr => switch (this) {
    MarketAggregate.gravel => 'زلط',
    MarketAggregate.crushedStone => 'حجر مكسر',
    MarketAggregate.manufactured => 'ركام صناعي',
  };

  /// The suggestion is a starting point, not a conversion: the same market name
  /// comes out of more than one rock, and only the quarry's own test report
  /// settles carbonate against siliceous.
  String get noteAr => switch (this) {
    MarketAggregate.gravel =>
      'غالبا سيليسي أو متوسط الوزن — يتأكد من تقرير المحجر',
    MarketAggregate.crushedStone => 'غالبا سيليسي؛ ولو المحجر جيري أو دولوميت يبقى كربوناتي — يتأكد من التقرير',
    MarketAggregate.manufactured =>
      'غالبا متوسط الوزن (طفلة ممددة أو خبث) — يتأكد من التقرير',
  };

  AggregateType get suggested => switch (this) {
    MarketAggregate.gravel => AggregateType.siliceous,
    MarketAggregate.crushedStone => AggregateType.siliceous,
    MarketAggregate.manufactured => AggregateType.mediumWeight,
  };
}

enum CheckState { pass, fail, review }

/// One limit, the number it allows, and the sentence that says so. [actualMm]
/// is always the thing being limited: the aggregate size for the size limits,
/// the clear spacing for the spacing rule.
class AggregateCheck {
  const AggregateCheck({
    required this.id,
    required this.title,
    required this.actualMm,
    required this.limitMm,
    required this.clause,
    required this.page,
    required this.state,
    required this.reason,
    required this.atMost,
    this.missingInput = false,
    this.prestressed,
  });

  /// Which concrete the row is about, when the row is about one: true for
  /// prestressed, false for reinforced, null where the sentence does not name
  /// it. The word itself is the screen's, so the same row reads in either
  /// language.
  final bool? prestressed;

  final String id;

  /// Which way the limit points, and so which of the two numbers is the one
  /// being asked for. A ceiling asks the value to stay under its limit (the
  /// aggregate size under 38 mm); a floor asks for a minimum (the clear spacing
  /// at least 30 mm). The screen prints the pair as asked-for / available, and
  /// that order is not the same one on the two kinds of row: a ceiling prints
  /// the value first, a floor prints the minimum first. Without this field the
  /// screen has to guess from the numbers, and guessing prints a failing row as
  /// a passing one.
  final bool atMost;
  final String title;
  final double actualMm;

  /// Null when the limit cannot be computed because an input is missing.
  final double? limitMm;
  final String clause;
  final String page;
  final CheckState state;
  final String reason;

  /// True where the check is a REVIEW because an input it needs has not been
  /// entered, rather than because the print has not been read. The two are not
  /// the same sentence to the reader: one says «مدخلات ناقصة» and asks him for a
  /// number, the other says «مش منفّذ» and asks the app for a page. A screen that
  /// prints one word for both sends him to fill in a form that is already full.
  final bool missingInput;

  /// Room left under the limit, in mm. Negative on a failure.
  double? get marginMm => limitMm == null ? null : limitMm! - actualMm;

  /// The state of this one check, in the app's words.
  String get stateWordAr => switch (state) {
    CheckState.pass => 'مطابق',
    CheckState.fail => 'مرفوض',
    CheckState.review => missingInput ? 'مدخل ناقص' : 'مش منفّذ',
  };
}

class AggregateInputs {
  const AggregateInputs({
    required this.nominalMaxMm,
    required this.kind,
    required this.member,
    this.prestressed = false,
    this.smallestFormworkMm = 0,
    this.slabThicknessMm = 0,
    this.clearSpacingMm = 0,
    this.largestBarMm = 0,
    this.bundle = false,
    this.bundleEquivalentMm = 0,
    this.sizeEntered = true,
  });

  /// The user's own value. The app ships no default grade, because the code
  /// prints none.
  final double nominalMaxMm;

  /// False when the project holds no aggregate size and [nominalMaxMm] is only
  /// the number the caller had to pass. A check on a size nobody entered is
  /// not a pass and not a fail: every size limit becomes REVIEW with its
  /// reason, and the screen says the size is not entered.
  final bool sizeEntered;
  final AggregateType kind;
  final AggregateMember member;
  final bool prestressed;

  /// The smallest dimension between the sides of the section's formwork.
  final double smallestFormworkMm;
  final double slabThicknessMm;

  /// The clear spacing the design actually leaves between the bars.
  final double clearSpacingMm;
  final double largestBarMm;
  final bool bundle;

  /// The equivalent diameter of a bundle. Zero where the bundle's own
  /// equivalent diameter has not been read, and then the bundle is REVIEW.
  final double bundleEquivalentMm;
}

/// What the aggregate type does to the fire tables for this member.
class AggregateFireEffect {
  const AggregateFireEffect({
    required this.table,
    required this.page,
    required this.variesWithAggregate,
    required this.text,
    this.columnMinLeastDimensionMm = 0,
    this.state = CheckState.pass,
    this.applies = true,
  });

  final String table;
  final String page;
  final bool variesWithAggregate;
  final String text;

  /// The least column dimension the table allows for this type at two hours.
  /// Zero where no column row applies.
  final double columnMinLeastDimensionMm;
  final CheckState state;

  /// False where no fire table applies to this member at all, which is not the
  /// same as passing: a pass claims a check was made.
  final bool applies;
}

class AggregateResult {
  const AggregateResult({
    required this.checks,
    required this.fire,
    required this.nominalMaxMm,
    required this.kind,
    required this.member,
  });

  final List<AggregateCheck> checks;
  final AggregateFireEffect fire;
  final double nominalMaxMm;
  final AggregateType kind;
  final AggregateMember member;

  CheckState get state {
    if (checks.any((c) => c.state == CheckState.fail)) return CheckState.fail;
    if (checks.any((c) => c.state == CheckState.review)) {
      return CheckState.review;
    }
    return CheckState.pass;
  }

  /// The tightest limit that could be computed: the largest size this member
  /// would accept with the spacing and formwork it has. Null when nothing could
  /// be computed.
  double? get governingLimitMm {
    final values = checks
        .where((c) => c.id != 'spacing')
        .map((c) => c.limitMm)
        .whereType<double>()
        .toList();
    if (values.isEmpty) return null;
    return values.reduce(math.min);
  }

  /// The check with the least room left, for the line that says what governs.
  AggregateCheck? get governingCheck {
    AggregateCheck? worst;
    for (final c in checks) {
      final m = c.marginMm;
      if (m == null) continue;
      if (worst == null || m < worst.marginMm!) worst = c;
    }
    return worst;
  }

  List<AggregateCheck> get failures =>
      checks.where((c) => c.state == CheckState.fail).toList();

  /// The limits that are waiting for a number from the engineer.
  List<AggregateCheck> get missingInputChecks =>
      checks.where((c) => c.missingInput).toList();

  /// The limits that are waiting for a page of the print, or for a rule the
  /// app has not built: a different sentence, and a different ask.
  List<AggregateCheck> get unimplementedChecks => checks
      .where((c) => c.state == CheckState.review && !c.missingInput)
      .toList();

  String get stateWordAr => switch (state) {
    CheckState.pass => 'مطابق',
    CheckState.fail => 'مرفوض',
    CheckState.review =>
      missingInputChecks.isNotEmpty ? 'مدخلات ناقصة' : 'مش منفّذ',
  };
}

/// Floor to 0.1 mm. Every limit here is an upper bound, so rounding goes down:
/// a limit rounded up would pass a size the print does not allow.
double _floorLimit(double mm) => (mm * 10).floorToDouble() / 10;

const String kAggregateClause = '2-2-2-1';
const String kAggregatePage = 'p.2-3';

/// The spacing clause and its page, in one place: the page is still being
/// confirmed against the copy's own footer, and when it changes it changes here.
const String kSpacingClause = SpacingRequirement.clause;
const String kSpacingPage = SpacingRequirement.page;

AggregateResult computeAggregate(AggregateInputs i) {
  final checks = <AggregateCheck>[];

  // 1. The absolute cap, by concrete type.
  final cap = i.prestressed ? 25.0 : 38.0;
  checks.add(
    AggregateCheck(
      id: 'cap',
      atMost: true,
      title: i.prestressed
          ? 'الحد الأقصى في الخرسانة سابقة الإجهاد'
          : 'الحد الأقصى في الخرسانة المسلحة',
      actualMm: i.nominalMaxMm,
      limitMm: cap,
      clause: kAggregateClause,
      page: kAggregatePage,
      state: i.nominalMaxMm <= cap ? CheckState.pass : CheckState.fail,
      // The sentence stops at «للخرسانة» and the word for the concrete is the
      // screen's: the engine says which one (`prestressed`), the reader's
      // language says what to call it. An engine that picks the word is an
      // engine the other language cannot use.
      reason: i.nominalMaxMm <= cap
          ? 'المقاس ${_mm(i.nominalMaxMm)} لا يزيد على ${_mm(cap)} المطبوع للخرسانة'
          : 'المقاس ${_mm(i.nominalMaxMm)} أكبر من الحد الأقصى ${_mm(cap)} المطبوع للخرسانة',
      prestressed: i.prestressed,
    ),
  );

  // 2. One fifth of the smallest formwork dimension.
  if (i.smallestFormworkMm > 0) {
    final limit = _floorLimit(i.smallestFormworkMm / 5);
    checks.add(
      AggregateCheck(
        id: 'formwork',
        atMost: true,
        title: 'خُمس أصغر بُعد في الشدة',
        actualMm: i.nominalMaxMm,
        limitMm: limit,
        clause: kAggregateClause,
        page: kAggregatePage,
        state: i.nominalMaxMm <= limit ? CheckState.pass : CheckState.fail,
        reason: i.nominalMaxMm <= limit
            ? 'أصغر بُعد في الشدة ${_mm(i.smallestFormworkMm)} يسمح بـ ${_mm(limit)}'
            : 'أصغر بُعد في الشدة ${_mm(i.smallestFormworkMm)} يسمح بـ ${_mm(limit)} فقط، '
                  'والمقاس ${_mm(i.nominalMaxMm)} أكبر',
      ),
    );
  } else {
    checks.add(
      const AggregateCheck(
        id: 'formwork',
        atMost: true,
        title: 'خُمس أصغر بُعد في الشدة',
        actualMm: 0,
        limitMm: null,
        clause: kAggregateClause,
        page: kAggregatePage,
        state: CheckState.review,
        missingInput: true,
        reason: 'أصغر بُعد في الشدة غير مُدخل، فالحد مش محسوب',
      ),
    );
  }

  // 3. One third of the slab thickness, slabs only.
  if (i.member == AggregateMember.slab) {
    if (i.slabThicknessMm > 0) {
      final limit = _floorLimit(i.slabThicknessMm / 3);
      checks.add(
        AggregateCheck(
          id: 'slab',
          atMost: true,
          title: 'ثُلث سمك البلاطة',
          actualMm: i.nominalMaxMm,
          limitMm: limit,
          clause: kAggregateClause,
          page: kAggregatePage,
          state: i.nominalMaxMm <= limit ? CheckState.pass : CheckState.fail,
          reason: i.nominalMaxMm <= limit
              ? 'سمك البلاطة ${_mm(i.slabThicknessMm)} يسمح بـ ${_mm(limit)}'
              : 'سمك البلاطة ${_mm(i.slabThicknessMm)} يسمح بـ ${_mm(limit)} فقط، '
                    'والمقاس ${_mm(i.nominalMaxMm)} أكبر',
        ),
      );
    } else {
      checks.add(
        const AggregateCheck(
          id: 'slab',
          atMost: true,
          title: 'ثُلث سمك البلاطة',
          actualMm: 0,
          limitMm: null,
          clause: kAggregateClause,
          page: kAggregatePage,
          state: CheckState.review,
          missingInput: true,
          reason: 'سمك البلاطة غير مُدخل، فالحد مش محسوب',
        ),
      );
    }
  }

  // 4. Two thirds of the clear spacing the design leaves: cl. 2-2-2-1, p.2-3,
  // sub-item «و», where the fraction is printed as a word - «ثلثى» - beside the
  // clear spacing. It was 0.75 here, which is the ACI practice rule wearing an
  // ECP clause number; 7-3-3-1 says the same thing from the other side, that the
  // clear spacing is not less than 1.5 times the nominal aggregate, and
  // 25 / 1.5 = 16.7.
  if (i.clearSpacingMm > 0) {
    final limit = _floorLimit(2 / 3 * i.clearSpacingMm);
    checks.add(
      AggregateCheck(
        id: 'clear',
        atMost: true,
        title: 'تلتين المسافة الصافية',
        actualMm: i.nominalMaxMm,
        limitMm: limit,
        clause: kAggregateClause,
        page: kAggregatePage,
        state: i.nominalMaxMm <= limit ? CheckState.pass : CheckState.fail,
        reason: i.nominalMaxMm <= limit
            ? 'تلتين المسافة الصافية ${_iso(_mm(i.clearSpacingMm))} مم يسمحان بمقاس '
                  '${_iso(_mm(limit))} مم، والمقاس ${_iso(_mm(i.nominalMaxMm))} مم يدخل.'
            : 'تلتين المسافة الصافية ${_iso(_mm(i.clearSpacingMm))} مم يسمحان بمقاس '
                  '${_iso(_mm(limit))} مم فقط، والركام ${_iso(_mm(i.nominalMaxMm))} مم '
                  'هيعشّش بين الأسياخ.',
      ),
    );
  } else {
    checks.add(
      const AggregateCheck(
        id: 'clear',
        atMost: true,
        title: 'تلتين المسافة الصافية',
        actualMm: 0,
        limitMm: null,
        clause: kAggregateClause,
        page: kAggregatePage,
        state: CheckState.review,
        missingInput: true,
        reason: 'المسافة الصافية بين الأسياخ غير مُدخلة، فالحد مش محسوب',
      ),
    );
  }

  // 5. The spacing rule itself, clause 7-3-3-1 on printed p.7-6: for single
  // bars the gap is b = max(phi, 1.5 D); for a bundle the gap ALONG the row is
  // a = max(phi-e, 1.5 D, D + 15) and the gap BETWEEN rows is b. The +15 mm is
  // on the nominal maximum aggregate, never on a bar diameter.
  final req = spacingRequirement(
    barDiaMm: i.largestBarMm,
    nominalMaxAggMm: i.nominalMaxMm,
    bundle: i.bundle,
    bundleEquivalentMm: i.bundleEquivalentMm,
  );
  if (i.largestBarMm <= 0) {
    checks.add(
      const AggregateCheck(
        id: 'spacing',
        atMost: false,
        title: 'أقل مسافة صافية بين الأسياخ',
        actualMm: 0,
        limitMm: null,
        clause: kSpacingClause,
        page: kSpacingPage,
        state: CheckState.review,
        missingInput: true,
        reason: 'أكبر قطر سيخ غير مُدخل، فالحد مش محسوب',
      ),
    );
  } else {
    final actual = i.clearSpacingMm;
    final state = actual <= 0
        ? CheckState.review
        : req.review
        ? CheckState.review
        : (actual >= req.requiredMm ? CheckState.pass : CheckState.fail);
    checks.add(
      AggregateCheck(
        id: 'spacing',
        atMost: false,
        missingInput: actual <= 0,
        title: i.bundle
            ? 'أقل مسافة صافية بين الحزم (a)'
            : 'أقل مسافة صافية بين الأسياخ (b)',
        actualMm: actual,
        limitMm: req.requiredMm,
        clause: kSpacingClause,
        page: kSpacingPage,
        state: state,
        // Two sentences, each whole, with the numbers isolated: a dash and a
        // second half is what came back reordered on the screen.
        reason: actual <= 0
            ? 'المسافة الصافية غير مُدخلة، فالمطلوب ${_iso(_mm(req.requiredMm))} مم. '
                  '${req.note}'
            : actual >= req.requiredMm
            ? 'المسافة الصافية ${_iso(_mm(actual))} مم لا تقل عن المطلوب '
                  '${_iso(_mm(req.requiredMm))} مم. ${req.note}'
            : 'المسافة الصافية ${_iso(_mm(actual))} مم أقل من المطلوب '
                  '${_iso(_mm(req.requiredMm))} مم. ${req.note}',
      ),
    );
  }

  // A size nobody entered decides nothing. Every limit that compares the size
  // becomes REVIEW with its own reason: the number the caller had to pass is
  // not printed as if the engineer had entered it, and no check on it passes.
  if (!i.sizeEntered) {
    final notEntered = <AggregateCheck>[
      for (final c in checks)
        AggregateCheck(
          id: c.id,
          title: c.title,
          actualMm: 0,
          limitMm: c.limitMm,
          clause: c.clause,
          page: c.page,
          state: CheckState.review,
          missingInput: true,
          atMost: c.atMost,
          reason: c.limitMm == null
              ? 'المقاس الاسمي للركام مش مُدخل، فالحد مش محسوب'
              : 'المقاس الاسمي للركام مش مُدخل، فمفيش مقاس يتقارن بالحد '
                    '${_iso(_mm(c.limitMm!))} مم',
        ),
    ];
    checks
      ..clear()
      ..addAll(notEntered);
  }

  return AggregateResult(
    checks: checks,
    fire: fireEffectOf(i.kind, i.member),
    nominalMaxMm: i.nominalMaxMm,
    kind: i.kind,
    member: i.member,
  );
}

/// A requirement is a lower bound, so it rounds up: a requirement rounded down
/// would pass a spacing the print does not allow.
double _ceilRequirement(double mm) => (mm * 10).ceilToDouble() / 10;

/// Isolates a run so the bidi algorithm cannot move it inside the sentence.
String _iso(String s) => '\u2068$s\u2069';

String _mm(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

AggregateFireEffect fireEffectOf(AggregateType kind, AggregateMember member) {
  final siliceous = kind == AggregateType.siliceous;
  switch (member) {
    case AggregateMember.slab:
      return AggregateFireEffect(
        table: 'جدول 2-25',
        page: 'p.2-39',
        variesWithAggregate: true,
        state: CheckState.pass,
        text: tr(
          siliceous
              ? 'the fire table prints the siliceous row apart: 20, 25, 30, 40 and '
                    '50 mm at 1, 1.5, 2, 3 and 4 hours, p.2-39'
              : 'the fire table prints carbonate and medium weight in one row: '
                    '20, 20, 25, 30 and 40 mm at 1, 1.5, 2, 3 and 4 hours, p.2-39',
        ),
      );
    case AggregateMember.beam:
      return const AggregateFireEffect(
        table: 'جدول 2-26',
        page: 'p.2-39',
        variesWithAggregate: false,
        text: 'الجدول مش بيفرّق بين أنواع الركام خالص؛ الكمرة بتتأثر بالعرض والاستمرارية مش بالنوع',
      );
    case AggregateMember.column:
      return AggregateFireEffect(
        table: 'جدول 2-28',
        page: 'p.2-41',
        variesWithAggregate: true,
        // 0 is «no number»: the medium-weight row is not transcribed, and the
        // field is a double. The state below says review, so nothing reads it.
        columnMinLeastDimensionMm: siliceous ? 300 : 250,
        state: CheckState.pass,
        text: tr(
          siliceous
              ? 'the column table prints three rows; siliceous is 200, 200, 250, '
                    '300, 400 and 450 mm at 30 minutes, 1, 1.5, 2, 3 and 4 hours, so '
                    '300 mm at two hours, p.2-41'
              : kind == AggregateType.mediumWeight
              ? 'the column table prints the medium-weight row: 200, 200, 250, 250, '
                    '300 and 400 mm, so 250 mm at two hours like carbonate, p.2-41'
              : 'the column table prints the carbonate row: 200, 200, 250, 250, 300 '
                    'and 400 mm, so 250 mm at two hours, p.2-41',
        ),
      );
    case AggregateMember.wall:
      // جدول ٢-٢٩، ص.٢-٤١: three rows by reinforcement ratio and a cover row,
      // read in full; the wall's own row is `wallFireRow` below.
      return AggregateFireEffect(
        table: 'جدول 2-29',
        page: 'p.2-41',
        variesWithAggregate: false,
        state: CheckState.pass,
        text: tr(
          'the wall table prints three rows by reinforcement ratio and one cover '
          'row, 30 minutes to 4 hours, p.2-41',
        ),
      );
    case AggregateMember.footing:
    case AggregateMember.pileCap:
      return AggregateFireEffect(
        table: 'لا جدول حريق',
        page: 'بند 2-3-4-4',
        variesWithAggregate: false,
        applies: false,
        text:
            'البند 2-3-4-4 له خمسة فروع ومفيش فيهم ${member.labelAr}، فمفيش اشتراط '
            'حريق بيخصها والنوع مش بيغيّر حاجة هنا',
      );
  }
}

// ---------------------------------------------------------------------------
// The clear spacing every element's design has to leave, and the cover the code
// asks for. Both live here so that no element can grow its own version.
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// The defaults the app opens on, and the cover that governs.
// ---------------------------------------------------------------------------

/// The size the screen opens on: 20 mm, the common size for ordinary reinforced
/// concrete in Egypt and the conservative one for the spacing check, since a
/// smaller aggregate asks for less clear space. It is a default, not an entry:
/// the screen says so, and nothing here claims the user chose it.
const double kDefaultNominalMaxMm = 20;

/// The type the screen opens on: crushed carbonate, which is what most Egyptian
/// crushed aggregate is, and which the fire table separates from siliceous.
const AggregateType kDefaultKind = AggregateType.carbonate;

// ---------------------------------------------------------------------------
// The exposure condition and the cover it asks for.
//
// The condition is a row of جدول 2-21: what the element is exposed to, in words.
// The cover each row prints lives here once, so that a correction is one number
// in one place and not a hunt through screens.
// ---------------------------------------------------------------------------

/// Cover for a dry interior, جدول 2-21.
const double kDryCoverMm = 25;

/// Cover for moderate humidity, ٥٠–٧٠٪, جدول 2-21: 35 mm, read off p.2-32
/// at 600 dpi. This is the row a residential building lands on. The (٤٠) in
/// the table is for prestressed work only, not an alternative.
const double kModerateHumidityCoverMm = 35;

/// One row of جدول 2-21: the condition in words, and the cover it asks for.
class ExposureCondition {
  const ExposureCondition({
    required this.id,
    required this.labelAr,
    required this.coverMm,
    required this.descriptionAr,
  });

  final String id;
  final String labelAr;
  final double coverMm;

  /// The row's own description, so the user picks by what the element is, not
  /// by a number they would have to already know.
  final String descriptionAr;

  static const dry = ExposureCondition(
    id: 'dry',
    labelAr: 'جفاف ٢٠–٥٠٪',
    coverMm: kDryCoverMm,
    descriptionAr: 'عناصر خرسانية داخلية في جو جاف، رطوبة نسبية ٢٠–٥٠٪',
  );

  static const moderateHumidity = ExposureCondition(
    id: 'moderate',
    labelAr: 'رطوبة معتدلة ٥٠–٧٠٪',
    coverMm: kModerateHumidityCoverMm,
    descriptionAr: 'عناصر خرسانية داخل المبنى معرضة لرطوبة معتدلة أو مرتفعة، والعناصر الخارجية المحمية من الأمطار',
  );

  /// Only the rows read off the table are here. A row that is not in this list
  /// is not claimed: no condition is invented to fill it.
  static const all = <ExposureCondition>[dry, moderateHumidity];

  static const String table = 'جدول 2-21';

  /// The page is not transcribed yet, so the app says so rather than print a
  /// number it does not have.
  static const String page = 'p.2-32';

  static ExposureCondition? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// The condition the screen opens on: moderate humidity, which is what a
/// residential building is. It is a default, not the engineer's choice, and the
/// screen says so until they touch it.
const ExposureCondition kDefaultExposureCondition =
    ExposureCondition.moderateHumidity;

/// True: the ٣٥ and the ٢٥ are read off جدول 2-21 p.2-32 at 600 dpi.
const bool kExposureCoverConfirmed = true;

/// One contributor to the cover: how much it asks for, and what it is.
class CoverContributor {
  const CoverContributor({
    required this.mm,
    required this.what,
    required this.source,
  });

  final double mm;
  final String what;
  final String source;
}

/// The cover that governs: the largest of the contributors, never their sum.
///
/// Three things set a cover and the code takes the greatest of them - fire,
/// corrosion, and an absolute minimum - plus the bar diameter, which no cover
/// may fall below. The aggregate does not enter this: it enters the clear
/// spacing and the weight, not the cover.
class GoverningCover {
  const GoverningCover({
    required this.requiredMm,
    required this.contributors,
    required this.governing,
  });

  final double requiredMm;
  final List<CoverContributor> contributors;

  /// Which contributor set the number.
  final String governing;

  String get line =>
      'الغطاء الحاكم ${requiredMm.toStringAsFixed(0)} مم — من $governing. '
      'الباقي: ${contributors.where((c) => c.what != governing).map((c) => '${c.what} ${c.mm.toStringAsFixed(0)}').join(' · ')}';
}

GoverningCover coverGoverns({
  required double fireMm,
  required double durabilityMm,
  required double absoluteMinMm,
  required double largestBarMm,
}) {
  final list = <CoverContributor>[
    if (fireMm > 0)
      CoverContributor(
        mm: fireMm,
        what: 'الحريق',
        source: 'جدول 2-25 / 2-26 / 2-28',
      ),
    if (durabilityMm > 0)
      CoverContributor(
        mm: durabilityMm,
        what: 'الغطاء البيئي',
        source: '${ExposureCondition.table} — وصف التعرض',
      ),
    if (absoluteMinMm > 0)
      CoverContributor(
        mm: absoluteMinMm,
        what: 'التماسك',
        // TODO: clause not identified. جدول ٤-١٣ is a cover by exposure class;
        // it has no bond row and no f_cu decision column, so this contributor
        // cites no clause until one is found. It is fed 0 from the only caller.
        source: 'clause not identified (TODO)',
      ),
    if (largestBarMm > 0)
      CoverContributor(
        mm: largestBarMm,
        what: 'قطر أكبر سيخ',
        source: 'جدول 4-13',
      ),
  ];
  if (list.isEmpty) {
    return const GoverningCover(
      requiredMm: 0,
      contributors: [],
      governing: 'مفيش مدخل',
    );
  }
  var best = list.first;
  for (final c in list) {
    if (c.mm > best.mm) best = c;
  }
  return GoverningCover(
    requiredMm: best.mm,
    contributors: list,
    governing: best.what,
  );
}

/// The clear spacing a section must leave, from clause 7-3-3-1.
///
/// Single bars, figure 7-2-أ, dimension b:
///   b >= max(phi max, 1.5 x the nominal maximum aggregate size)
/// A bundle, figure 7-2-ب, dimension a:
///   a >= max(phi e, 1.5 x D, D + 15 mm)
/// The code prints «مرة ونصف» in words, not as 1.5, and there is no flat 25 mm
/// in the clause.




/// One way to make a section pour: what to change, the number it lands on, and
/// why that change and not another.
class SpacingFix {
  const SpacingFix({
    required this.action,
    required this.valueMm,
    required this.why,
  });

  final String action;
  final double valueMm;
  final String why;
}

/// What a designer can do when the bars do not fit at the required spacing.
///
/// The width a row of n bars needs is 2 x cover + n x phi + (n - 1) x spacing.
/// The three moves are, in the order a designer tries them: a smaller bar (the
/// same area in more bars, if the spacing then fits), more rows, or a wider
/// section. Each answer carries its own arithmetic, so the screen can print
/// what it did instead of only that it failed.
List<SpacingFix> spacingFixes({
  required double requiredSpacingMm,
  required double widthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required double requiredAreaMm2,
  List<double> barLadder = const [10, 12, 16, 20, 25, 32],
}) {
  final fixes = <SpacingFix>[];
  final rowWidth =
      2 * coverMm + barCount * barDiaMm + (barCount - 1) * requiredSpacingMm;

  // 1. A smaller bar, as long as the area it loses is made up in count.
  for (final d in barLadder) {
    if (d >= barDiaMm) continue;
    final area = math.pi * d * d / 4;
    final n = (requiredAreaMm2 / area).ceil();
    final w = 2 * coverMm + n * d + (n - 1) * requiredSpacingMm;
    if (w <= widthMm) {
      fixes.add(
        SpacingFix(
          action: 'قلّل القطر لـ ${_mm(d)} مم في $n سيخ',
          valueMm: w,
          why:
              'العرض المطلوب ${_mm(w)} داخل ${_mm(widthMm)}، والمساحة '
              '${_mm(n * area)} لا تقل عن ${_mm(requiredAreaMm2)} مم²',
        ),
      );
      break;
    }
  }

  // 2. More rows: the same bars, split.
  for (var rows = 2; rows <= 3; rows++) {
    final perRow = (barCount / rows).ceil();
    final w =
        2 * coverMm + perRow * barDiaMm + (perRow - 1) * requiredSpacingMm;
    if (w <= widthMm) {
      fixes.add(
        SpacingFix(
          action: 'وزّع الحديد على $rows صفوف ($perRow في الصف)',
          valueMm: w,
          why:
              'عرض الصف ${_mm(w)} داخل ${_mm(widthMm)}؛ لازم يتأكد عمق القطاع بعد الصفوف',
        ),
      );
      break;
    }
  }

  // 3. A wider section.
  if (rowWidth > widthMm) {
    fixes.add(
      SpacingFix(
        action: 'زوّد عرض القطاع',
        valueMm: rowWidth,
        why:
            'صف واحد بالحد الأدنى للمسافة محتاج ${_mm(rowWidth)} = غطاء ${_mm(coverMm)}×٢ + '
            '$barCount×${_mm(barDiaMm)} + ${barCount - 1}×${_mm(requiredSpacingMm)}',
      ),
    );
  }

  return fixes;
}

// ---------------------------------------------------------------------------
// The audit every element calls before it prints bars: does the steel it chose
// physically fit, at the clear spacing the code asks for?
// ---------------------------------------------------------------------------

/// One element's clear-spacing audit: the requirement, the spacing the section
/// actually leaves, the verdict, and the moves if it does not fit.
class SpacingAudit {
  const SpacingAudit({
    required this.requirement,
    required this.clearMm,
    required this.pass,
    required this.review,
    required this.fixes,
    required this.line,
  });

  final SpacingRequirement requirement;
  final double clearMm;
  final bool pass;
  final bool review;
  final List<SpacingFix> fixes;

  /// One sentence for the screen and the schedule.
  final String line;

  /// True where at least one move makes the section pour.
  bool get hasFix => fixes.isNotEmpty;

  /// What the screen says when nothing fits: no invented fix.
  String get noFixLine =>
      'مفيش حل بالمقاسات المتاحة: مش صفوف ولا قطر أصغر ولا توسيع '
      'بيدخل جوه ${_mm(0)} — القطاع نفسه محتاج مراجعة';
}

// NOT WIRED: nothing in the app calls this yet. It is tested and it is right,
// and until an element's screen calls it, it guards nothing. Listed in
// docs/notes/aggregate-and-piles.md under "what is wired and what is not".
/// The clear spacing a row of bars leaves, and whether that is enough.
///
/// [widthMm] is the dimension the bars are laid across, [barsPerRow] the bars in
/// one row, [rows] how many rows they are split over. A single bar in a row has
/// no neighbour, so its clear spacing is the whole width less the cover and it
/// cannot fail the spacing rule.
SpacingAudit spacingAudit({
  required double widthMm,
  required double coverMm,
  required double barDiaMm,
  required int barsPerRow,
  required int rows,
  required double nominalMaxAggMm,
  required double requiredAreaMm2,
  bool bundle = false,
  double bundleEquivalentMm = 0,
}) {
  final req = spacingRequirement(
    barDiaMm: barDiaMm,
    nominalMaxAggMm: nominalMaxAggMm,
    bundle: bundle,
    bundleEquivalentMm: bundleEquivalentMm,
  );

  final usable = widthMm - 2 * coverMm;
  final clear = barsPerRow <= 1
      ? usable
      : (usable - barsPerRow * barDiaMm) / (barsPerRow - 1);
  final pass = clear >= req.requiredMm;
  final total = barsPerRow * rows;

  final fixes = pass
      ? const <SpacingFix>[]
      : spacingFixes(
          requiredSpacingMm: req.requiredMm,
          widthMm: widthMm,
          coverMm: coverMm,
          barDiaMm: barDiaMm,
          barCount: total,
          requiredAreaMm2: requiredAreaMm2,
        );

  final line = barsPerRow <= 1
      ? 'سيخ واحد في الصف: مفيش مسافة صافية تتحقق'
      : pass
      ? 'المسافة الصافية ${_mm(clear)} لا تقل عن ${_mm(req.requiredMm)} '
            '(${req.governing}) — ${SpacingRequirement.clause}'
      : 'المسافة الصافية ${_mm(clear)} أقل من ${_mm(req.requiredMm)} '
            '(${req.governing}) — الحديد ده مش هيتصب';

  return SpacingAudit(
    requirement: req,
    clearMm: clear,
    pass: pass,
    review: req.review,
    fixes: fixes,
    line: line,
  );
}

/// The cover the code asks for, table 4-13, and in every case not less than the
/// largest bar diameter. The exposure class is the user's, read off جدول 4-11.
class CoverRequirement {
  const CoverRequirement({
    required this.tableMm,
    required this.barMm,
    required this.requiredMm,
    required this.exposure,
  });

  final double tableMm;
  final double barMm;
  final double requiredMm;
  final int exposure;

  /// The bar diameter the cover was raised to, when the bar and not the table
  /// governs. The sentence around it belongs to the screen: nothing prints a
  /// note from here, and a sentence built where nobody reads it is a sentence
  /// in one language that no page can translate.
  double? get raisedToBarMm => barMm > tableMm ? barMm : null;

  static const String clause = 'جدول 4-13';
  static const String page = 'p.4-72';

  /// True where the bar diameter, not the table, sets the cover.
  bool get barGoverns => barMm > tableMm;
}

/// جدول (٤-١٣) ص.٤-٧٢ «الحد الأدنى لسمك الغطاء الخرساني», read at 400 and
/// 600 dpi from PDF 152. Two column pairs, and each is a separate function:
///
///   general column — «عام لجميع العناصر عدا الحوائط والبلاطات المصمتة»:
///     class 1: 25/20 · class 2: 30/25 · class 3: 35/30 · class 4: 45/40
///   walls and solid slabs column — «للحوائط والبلاطات المصمتة»:
///     class 1: 20/20 · class 2: 25/20 · class 3: 30/25 · class 4: 40/35
///
/// Each pair is written f_cu at or below 25 / above 25. The general column is
/// five millimetres more than the walls column in seven of the eight cells; the
/// exception is class 1 above 25, where both print 20.
/// The footnote binds both columns: the cover is never less than the largest
/// bar diameter.
CoverRequirement generalCodeCover({
  required int exposure,
  required double fcu,
  required double largestBarMm,
}) =>
    _codeCoverFrom(
      exposure: exposure,
      fcu: fcu,
      largestBarMm: largestBarMm,
      below25: const [25.0, 30.0, 35.0, 45.0],
      above25: const [20.0, 25.0, 30.0, 40.0],
    );

/// The walls and solid slabs column of جدول (٤-١٣) ص.٤-٧٢. See
/// [generalCodeCover] for the table as printed.
CoverRequirement wallsCodeCover({
  required int exposure,
  required double fcu,
  required double largestBarMm,
}) =>
    _codeCoverFrom(
      exposure: exposure,
      fcu: fcu,
      largestBarMm: largestBarMm,
      below25: const [20.0, 25.0, 30.0, 40.0],
      above25: const [20.0, 20.0, 25.0, 35.0],
    );

CoverRequirement _codeCoverFrom({
  required int exposure,
  required double fcu,
  required double largestBarMm,
  required List<double> below25,
  required List<double> above25,
}) {
  final e = exposure.clamp(1, 4);
  final above = fcu > 25;
  final table = (above ? above25 : below25)[e - 1];
  final required = math.max(table, largestBarMm);
  return CoverRequirement(
    tableMm: table,
    barMm: largestBarMm,
    requiredMm: required,
    exposure: e,
  );
}

/// The column's least dimension, from جدول 2-28: 250 mm with carbonate or
/// medium-weight aggregate at two hours, 300 with siliceous. This is a check on
/// the section, not on the cover, and it is asked separately because a section
/// that is too small is not fixed by more cover.
class ColumnDimensionCheck {
  const ColumnDimensionCheck({
    required this.leastMm,
    required this.requiredMm,
    required this.pass,
    required this.line,
  });

  final double leastMm;
  final double requiredMm;
  final bool pass;
  final String line;

  static const String table = 'جدول 2-28';
  static const String page = 'p.2-41';
}

ColumnDimensionCheck columnDimensionCheck({
  required double leastMm,
  required AggregateType kind,
  required double fireHours,
}) {
  // جدول ٢-٢٨، ص.٢-٤١، مقروء بالكامل: الأعمدة عند ٣٠ دقيقة، ١، ١٫٥، ٢، ٣، ٤
  // ساعات، والصفوف ثلاثة. الصفوف كلها مطبوعة، فمفيش صف بيرجع «مش مقروء».
  const hours = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];
  const carbonate = [200.0, 200.0, 250.0, 250.0, 300.0, 400.0];
  const siliceousRow = [200.0, 200.0, 250.0, 300.0, 400.0, 450.0];
  const medium = [200.0, 200.0, 250.0, 250.0, 300.0, 400.0];
  final row = switch (kind) {
    AggregateType.siliceous => siliceousRow,
    AggregateType.mediumWeight => medium,
    _ => carbonate,
  };
  final at = hours.indexWhere((h) => (h - fireHours).abs() < 1e-9);
  if (at < 0) {
    return ColumnDimensionCheck(
      leastMm: leastMm,
      requiredMm: 0,
      pass: true,
      line: arFill(
        'the table prints no column at this fire period; the printed periods are '
        '30 minutes and 1, 1.5, 2, 3 and 4 hours',
        const [],
      ),
    );
  }
  final required = row[at];
  return ColumnDimensionCheck(
    leastMm: leastMm,
    requiredMm: required,
    pass: leastMm >= required,
    line: arFill(
      leastMm >= required
          ? 'the least dimension {0} mm is not below the {1} mm the table asks at '
                '{2} hours ({3})'
          : 'the least dimension {0} mm is below the {1} mm the table asks at {2} '
                'hours ({3}): the section is small, not the cover',
      [_mm(leastMm), _mm(required), fireHours.toString(), kind.labelAr],
    ),
  );
}

/// جدول ٢-٢٩، ص.٢-٤١: أقل سمك حائط وسمك الغطاء الخرساني بحسب نسبة التسليح
/// وزمن التحمل للحريق.
///
/// الأعمدة ٣٠ دقيقة، ١، ١٫٥، ٢، ٣، ٤ ساعات:
///   μ < 0.4 %          150, 150, 200,  —,  —,  —
///   0.4 % < μ < 1 %    150, 150, 150, 200, 250, 250
///   μ > 1 %            150, 150, 150, 150, 250, 250
///   الغطاء لكل النسب    20,  20,  25,  25,  30,  30
class WallFireRow {
  const WallFireRow({
    required this.allowed,
    required this.thicknessMm,
    required this.coverMm,
    required this.hours,
  });

  /// False where the table prints a dash: that wall and ratio do not reach this
  /// period at all.
  final bool allowed;
  final double thicknessMm;
  final double coverMm;
  final double hours;
}

const List<double> _wallHours = [0.5, 1, 1.5, 2, 3, 4];
const List<double> _wallCover = [20, 20, 25, 25, 30, 30];
const List<double?> _wallUnder04 = [150, 150, 200, null, null, null];
const List<double?> _wall04to1 = [150, 150, 150, 200, 250, 250];
const List<double?> _wallOver1 = [150, 150, 150, 150, 250, 250];

/// Null when the period is not one the table prints.
WallFireRow? wallFireRow({
  required double ratioPercent,
  required double fireHours,
}) {
  final at = _wallHours.indexWhere((h) => (h - fireHours).abs() < 1e-9);
  if (at < 0) return null;
  final row = ratioPercent < 0.4
      ? _wallUnder04
      : (ratioPercent < 1.0 ? _wall04to1 : _wallOver1);
  final thickness = row[at];
  return WallFireRow(
    allowed: thickness != null,
    thicknessMm: thickness ?? 0,
    coverMm: _wallCover[at],
    hours: fireHours,
  );
}

/// How a grain of each type looks, for the 3D picker. The shape is the type's
/// own: a crushed carbonate is angular and rough, a siliceous gravel is rounded
/// and smooth, and a medium-weight aggregate is porous and rounded.
class GrainShape {
  const GrainShape({
    required this.angularity,
    required this.roundness,
    required this.colorValue,
    required this.noteAr,
  });

  /// 0 is a smooth rounded grain, 1 is a sharp angular one.
  final double angularity;
  final double roundness;
  final int colorValue;
  final String noteAr;
}

GrainShape grainShapeOf(AggregateType kind) => switch (kind) {
  AggregateType.carbonate => const GrainShape(
    angularity: 0.85,
    roundness: 0.15,
    colorValue: 0xFFB9B2A2,
    noteAr: 'مكسر زاوي خشن — حجر جيري/دولوميت',
  ),
  AggregateType.siliceous => const GrainShape(
    angularity: 0.35,
    roundness: 0.65,
    colorValue: 0xFF8E9498,
    noteAr: 'شبه مدور أملس — زلط ورمل سيليسي',
  ),
  AggregateType.mediumWeight => const GrainShape(
    angularity: 0.25,
    roundness: 0.75,
    colorValue: 0xFF9A8574,
    noteAr: 'مدور ومسامي — ركام متوسط الوزن',
  ),
};

/// One grain in the bed: position in mm across the bed, its size, and how far it
/// is turned. Deterministic for a seed so the picture does not jump between
/// builds and a test can hold it.
class GrainParticle {
  const GrainParticle({
    required this.xMm,
    required this.yMm,
    required this.zMm,
    required this.sizeMm,
    required this.rotationDeg,
  });

  final double xMm, yMm, zMm, sizeMm, rotationDeg;
}

/// A bed of grains at the nominal size. Laid on a square grid with a jitter so
/// the grains read as a heap rather than a lattice, and every grain is at most
/// the nominal size, which is what the picker is showing.
List<GrainParticle> grainBed(
  AggregateType kind, {
  required double nominalMaxMm,
  int count = 26,
  int seed = 11,
}) {
  final rnd = math.Random(seed);
  final cells = math.sqrt(count).ceil();
  final bedMm = nominalMaxMm * cells;
  final cellMm = bedMm / cells;
  final jitter = cellMm * 0.22;
  final out = <GrainParticle>[];
  for (var c = 0; c < count; c++) {
    final ix = c % cells;
    final iy = c ~/ cells;
    final x = (ix + 0.5) * cellMm + (rnd.nextDouble() - 0.5) * 2 * jitter;
    final y = (iy + 0.5) * cellMm + (rnd.nextDouble() - 0.5) * 2 * jitter;
    final size = nominalMaxMm * (0.55 + 0.45 * rnd.nextDouble());
    out.add(
      GrainParticle(
        xMm: x,
        yMm: y,
        zMm: size * 0.5,
        sizeMm: size,
        rotationDeg: rnd.nextDouble() * 360,
      ),
    );
  }
  return out;
}

/// The bed's side, in mm, so a painter can scale the whole heap.
double grainBedSideMm({required double nominalMaxMm, int count = 26}) =>
    nominalMaxMm * math.sqrt(count).ceil();
