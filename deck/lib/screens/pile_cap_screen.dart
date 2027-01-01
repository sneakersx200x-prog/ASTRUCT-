import 'package:flutter/material.dart';

import '../engine/design/foundation/pile_cap_engine.dart';
import '../engine/input/project/element_fields.dart';
import '../engine/input/project/project.dart';
import '../l10n/l10n.dart';
import '../engine/input/tools/crack_width.dart';
import '../engine/input/project/crack_section.dart';
import '../state/app_state.dart';
import '../widgets/check_row.dart';
import '../widgets/section_card.dart';
import '../painters/drawing_words.dart';
import '../engine/input/tools/number_input.dart';
import '../painters/pile_cap_plan_painter.dart';

/// The pile cap, on one page: what it is, what it was given, and the checks it
/// earns.
///
/// The engine has designed caps for a long time and nothing showed them: the
/// result was read only by the quantity board, so a crack width that changed a
/// cap's steel by forty per cent had no reader. This page is the reader. It does
/// not compute anything: every number is a [CapCheck] from [designPileCap], and
/// a check the engine did not compute is printed with the sentence that says
/// why.
class PileCapScreen extends StatefulWidget {
  const PileCapScreen({super.key, this.initial});

  /// Given in a test, built from the fields otherwise.
  final PileCapInput? initial;

  @override
  State<PileCapScreen> createState() => _PileCapScreenState();
}

class _PileCapScreenState extends State<PileCapScreen> {
  /// The project module the cap's numbers live in.
  static const String _module = kPileCapModule;

  /// True once the fields have been read back from the project.
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's. In the controllers alone the cap the sheet
    // printed was the app's starting values, not the cap he entered.
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    // A number the page shows is a number the project holds.
    //
    // The page opens on the engine's starting values, and they used to be the
    // screen's alone: the sheet, the report and every other page are built from
    // the project, so a project saved without the engineer touching a field
    // held no cap and the paper was made from the engine's defaults - equal to
    // the page today, and free to drift tomorrow. What he sees is what is
    // saved, from the first frame.
    final List<MapEntry<String, double>> toWrite = <MapEntry<String, double>>[];
    for (final String key in _c.keys) {
      // The cover is the one field whose empty state is a fact the design
      // reports: writing the page's 75 into the project would make the code's
      // fallback look like his number, and the row would stop saying it.
      if (key == 'cover') continue;
      final double? v = p.maybeNumber(_module, key);
      if (v != null) {
        _c[key]!.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
        continue;
      }
      final double? shown =
          parseFieldNumber(_c[key]!.text.trim().replaceAll(',', '.'));
      if (shown != null) toWrite.add(MapEntry<String, double>(key, shown));
    }
    if (toWrite.isNotEmpty) {
      // After the frame: a write notifies the app, and notifying while the tree
      // is building is the one place a write is not allowed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final MapEntry<String, double> e in toWrite) {
          context.app.writeValue(_module, e.key, e.value);
        }
      });
    }
    // The crack limit is the project's exposure section of table 4-11, not a
    // number this page carries: the cap was designed on 0.2 mm whatever the
    // project said, and a cap's crack row is a clause limit, not a preference.
    _exposure ??= projectExposureSection(p)?.wMaxMm;
  }

  String _ar(String en) => translations[en] ?? en;

  late final Map<String, TextEditingController> _c = {
    'length': TextEditingController(text: '5200'),
    'width': TextEditingController(text: '5200'),
    'thickness': TextEditingController(text: '1500'),
    // Empty, not 75. The page used to open on 75 and write it into the project
    // on the first frame, so the field looked like the engineer's number and
    // the design's own fallback became indistinguishable from a value he typed.
    // A cover he enters is his; a cover he does not is the code's 75, and the
    // row says so.
    'cover': TextEditingController(),
    'column': TextEditingController(text: '600'),
    'pu': TextEditingController(text: '6000'),
    // The service load, empty until the engineer enters it: the allowable pile
    // capacity is a service value, so the row waits for his number instead of
    // dividing the ultimate one by a factor nobody printed.
    'ps': TextEditingController(),
    'pileDia': TextEditingController(text: '600'),
    // Both empty: the count and the allowable capacity are decisions about
    // this site, and the app used to open on 9 piles at 1500 kN - a number that
    // ran instead of the analysis, on every cap in the project.
    'pileCount': TextEditingController(),
    // The dash is the card's mark for a number nobody entered yet.
    'pileCapacity': TextEditingController(),
    'bottomBar': TextEditingController(text: '20'),
    'fcu': TextEditingController(text: '30'),
    'fy': TextEditingController(text: '420'),
    'aggregate': TextEditingController(text: '20'),
  };

  /// The exposure section of table 4-11, or null when nobody has chosen one.
  /// The app does not choose it: a limit picked for the engineer is a number he
  /// did not set, and the crack row would then read as his.
  double? _exposure;

  /// A cap handed in from outside is shown in the fields, not only designed
  /// from: the count and the capacity used to sit in these controllers as
  /// literals, so the form and the design agreed by both holding the app's
  /// number. They hold nothing now, and a screen that designed on an input the
  /// engineer cannot see would print a cap whose two governing numbers are
  /// nowhere on the page.
  @override
  void initState() {
    super.initState();
    final PileCapInput? i = widget.initial;
    if (i == null) return;
    _c['pileCount']!.text = i.pileCount == null ? '' : '${i.pileCount}';
    // A capacity the page has not computed prints a dash, not an empty box: an
    // empty field in a card of numbers reads as a value the app lost, and this
    // one is the engineer's to enter. The dash is a mark, not a number: `_v`
    // reads it as absent, and a typed number replaces it.
    _c['pileCapacity']!.text =
        i.pileCapacityKn == null ? '' : '${i.pileCapacityKn!.round()}';
    // The card shows the input the page is designing, field by field. It used
    // to fill two of them and leave the rest on their defaults, so the page
    // printed a Pu of 6000 in the card beside a node row demanded at the
    // 20000 the engine was actually given: two numbers on one page that
    // disagreed, and the reader had no way to tell which one was designed.
    void put(String k, num? v) {
      if (v == null) return;
      _c[k]!.text = _trim(v.toDouble());
    }

    put('length', i.lengthMm);
    put('width', i.widthMm);
    put('thickness', i.thicknessMm);
    put('cover', i.coverMm);
    put('column', i.columnXMm);
    put('pu', i.puKn);
    put('ps', i.psKn);
    put('pileDia', i.pileDiameterMm);
    put('bottomBar', i.bottomBarMm);
    put('fcu', i.fcu);
    put('fy', i.fy);
    put('aggregate', i.maxAggregateMm);
  }

  /// A number in the digits the engineer types with: an Arabic page, an
  /// Arabic number, and no Latin run for the line to reorder.
  String _arDigits(String s) {
    const String latin = '0123456789.';
    const String arabic = '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667'
        '\u0668\u0669\u066b';
    final StringBuffer out = StringBuffer();
    for (final int r in s.runes) {
      final int i = latin.indexOf(String.fromCharCode(r));
      out.write(i < 0 ? String.fromCharCode(r) : arabic[i]);
    }
    return out.toString();
  }

  /// A number as the card writes it: no trailing zeros, no exponent.
  String _trim(double v) {
    if (v == v.roundToDouble()) return '${v.round()}';
    final String s = v.toStringAsFixed(2);
    return s.endsWith('0') ? s.substring(0, s.length - 1) : s;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _v(String k) {
    final t = _c[k]!.text.trim();
    // The dash is the card's mark for a number nobody entered; it is not a
    // value, and it never reaches the engine.
    if (t.isEmpty || t == '\u2014') return null;
    return parseFieldNumber(t);
  }

  PileCapInput? get _input {
    if (widget.initial != null) return widget.initial!;
    // No section, no cap: the engine would design a crack width nobody set.
    final double? wmax = _exposure;
    if (wmax == null) return null;
    return PileCapInput(
      lengthMm: _v('length') ?? 0,
      widthMm: _v('width') ?? 0,
      thicknessMm: _v('thickness') ?? 0,
      // His number when he entered one; the code's 75 when he did not, and the
      // field says which.
      coverMm: _v('cover') ?? 75,
      columnXMm: _v('column') ?? 0,
      columnYMm: _v('column') ?? 0,
      puKn: _v('pu') ?? 0,
      psKn: _v('ps'),
      pileDiameterMm: _v('pileDia') ?? 0,
      // Null, not zero: an empty field is a number nobody entered, and the
      // engine names it in `missing` instead of designing on 0.
      pileCount: _v('pileCount')?.round(),
      pileCapacityKn: _v('pileCapacity'),
      bottomBarMm: _v('bottomBar') ?? 0,
      fcu: _v('fcu'),
      fy: _v('fy'),
      maxAggregateMm: _v('aggregate'),
      exposureWmaxMm: wmax,
    );
  }

  @override
  Widget build(BuildContext context) {
    final PileCapInput? input = _input;
    final result = input == null ? null : designPileCap(input);

    // Material, so the page renders on its own as well as inside the shell's
    // Scaffold: a screen that only works in one parent cannot be photographed
    // or tested without that parent.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: _ar('THE CAP'),
          // The subtitle promised a mark beside an assumed field, and the
          // only field that could carry one wrote its default into the project
          // on the first frame, so the mark never appeared. The fields that are
          // not entered now say so themselves, and the sentence says that.
          subtitle: _ar(
            'Every field is the engineer\'s; a field left empty says so'),
          child: Column(
            children: [
              // The plan, above the fields: the one member whose job is a
              // shape, and the page had no shape on it. Drawn from the same
              // numbers the fields hold, so a pad typed as 5200 is a pad drawn
              // as 5200 and a count of four is four piles.
              if (_plan(context) != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    height: 210,
                    child: CustomPaint(
                      painter: _plan(context),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              for (final row in [
                ['length', 'width'],
                ['thickness', 'cover'],
                ['column', 'pu'],
                ['ps'],
                ['pileDia', 'pileCount'],
                ['pileCapacity', 'bottomBar'],
                ['fcu', 'fy'],
                ['aggregate'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      for (final k in row)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: TextField(
                              // A key per field: the count and the capacity
                              // used to be the app's numbers, and a test that
                              // has to type them should name them and not
                              // count empty boxes.
                              key: ValueKey<String>('pileCap-$k'),
                              controller: _c[k],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: _ar(_label(k)),
                                // A number the page has not computed prints a
                                // dash, not an empty box: the pile capacity is
                                // the engineer's to enter, and an empty field
                                // in a card of numbers reads as a value the app
                                // lost. The dash is a hint, not a value.
                                // A dash in an empty box reads as a lost value.
                                // The two fields the engineer has to answer say
                                // in words that they are not entered, which is
                                // what the row beside them is for.
                                // A hint under a floating label is drawn only
                                // while the field has focus: the empty cover
                                // still looked like a box with nothing in it.
                                // The helper line is the state, and it stays.
                                // The state is the field's own text, in the
                                // value's place, not a helper line under it: a
                                // helper under an empty box sits where the next
                                // row's label begins, so «مش مدخل» read as the
                                // row below. An empty field now says it where a
                                // filled field prints its number.
                                hintText:
                                    _v(k) == null ? _ar('not entered') : null,
                                hintStyle: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                                // The label sits above the box whether the
                                // field is filled or empty. An empty field kept
                                // its label inside, where the value goes, so the
                                // cover's label sat a line below the thickness's
                                // and the two columns drifted apart.
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.always,
                                isDense: true,
                              ),
                              onChanged: (String raw) {
                                // Written as it is typed, so the cap the sheet
                                // prints is the cap on the page. An emptied
                                // field is cleared, not read as zero.
                                final double? v = parseFieldNumber(
                                  raw.trim().replaceAll(',', '.'),
                                );
                                context.app.writeValue(_module, k, v);
                                setState(() {});
                              },
                            ),
                          ),
                        ),
                      // No Spacer: a lone field used to share its row with one,
                      // so «حمل الخدمة على الهامة» was drawn in half a card and
                      // came out «حمل الخدمة على ال…». A field with no partner
                      // takes the width it needs.

                    ],
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<double?>(
                      initialValue: _exposure,
                      isDense: true,
                      // The item text is longer than the closed field is wide
                      // on a 360 phone; expanded, the field takes its line
                      // instead of clipping the arrow at the card's edge.
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _ar('Exposure section'),
                        isDense: true,
                        helperText: _exposure == null
                            ? null
                            : '${tr('crack width limit')} '
                                '${_arDigits(_exposure!.toStringAsFixed(2))} '
                                '${tr('mm')}',
                      ),
                      items: [
                        DropdownMenuItem<double?>(
                          value: null,
                          child: Text(_ar('Not set')),
                        ),
                        for (final s in ExposureSection.values)
                          DropdownMenuItem<double?>(
                            value: s.wMaxMm,
                            // The field above says what these are, so the
                            // item is the number and the width: the word
                            // "section" on every line is what overflowed the
                            // dropdown on a 360 phone.
                            // Drawn in its own direction: an Arabic sentence
                            // with two numbers in it, laid out from the right
                            // inside a right-to-left field, came back as
                            // «0.20 حد عرض الشرخ · 2 القطاع mm».
                            // The box names the section; the limit beside it
                            // is the field's helper line. A reader looking for
                            // "exposure section" wants to see which section,
                            // not a sentence about crack widths - and the two
                            // numbers were one line that read as neither.
                            child: Text(
                              '${tr('Section')} '
                              '${_arDigits('${s.number}')}',
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _exposure = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (result == null)
          SectionCard(
            title: _ar('CHECKS'),
            child: Text(
              input == null
                  ? '${_ar('No design: ')}'
                      '${_ar('the exposure section of table 4-11 is not set for this project, and the crack width limit is read from it')}'
                  : '${_ar('No design: ')}'
                      '${input.missing.map(_ar).join(' \u00b7 ')}',
            ),
          )
        else
          SectionCard(
            title: _ar('CHECKS'),
            subtitle: result.overall,
            child: Column(
              children: [
                // The order is the reader's and it is stated, not remembered:
                // every row prints what is asked for, then what is available.
                _header(),
                for (final c in result.checks) _row(c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The cap's plan, from the numbers on the page. Null when the pad has no
  /// size yet: a plan of a cap nobody has sized is a rectangle the reader
  /// would measure.
  PileCapPlanPainter? _plan(BuildContext context) {
    final double? l = _v('length');
    final double? b = _v('width');
    final double? col = _v('column');
    final double? dia = _v('pileDia');
    if (l == null || b == null || col == null || dia == null) return null;
    if (l <= 0 || b <= 0) return null;
    final int count = _v('pileCount')?.round() ?? 0;
    final List<(double, double)> fractions = pileLayout(count);
    final String cover = _v('cover') == null
        ? '${_ar('Cover')} ${_ar('not entered')}'
        : '${_ar('Cover')} ${_arDigits('${_v('cover')!.round()}')}';
    return PileCapPlanPainter(
      lengthMm: l,
      widthMm: b,
      columnXMm: col,
      columnYMm: col,
      piles: <CapPile>[
        for (final (double fx, double fy) in fractions) CapPile(fx, fy, dia),
      ],
      // Arabic digits and Arabic words: a line carrying `4 Ø600` inside a
      // right-to-left field came back as «مش مدخل · Ø600 4», with the count at
      // the wrong end. «٤ خوازيق قطر ٦٠٠» has nothing for the direction to
      // reorder.
      // Headed «المسقط», because the line is the drawing's caption: under the
      // plan it sat between the dimension and the page's first field and read
      // as a field whose value had escaped its box.
      callLabel: '${_ar('Plan')} · '
          '${count == 0 ? cover : '${_arDigits('$count')} ${_ar('Piles')} '
              '${_ar('Diameter')} ${_arDigits('${dia.round()}')} · $cover'}',
      tokens: context.tokens,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily ?? 'Inter',
    );
  }

  String _label(String k) => switch (k) {
    // Read from the field's own declaration: the label, the unit and the guard
    // live there, and a second copy here would drift from it.
    // The field the card used to head with its own label: it is a field, so it
    // carries its unit and reads as one.
    'ps' => '${kCapServiceLoadKN.labelEn} · ${kCapServiceLoadKN.unit}',
    'length' => 'Length L (mm)',
    'width' => 'Width B (mm)',
    'thickness' => 'Thickness (mm)',
    // The label stays the label: a label that carried the state as well was
    // wider than half a card and was cut to «...الغطاء، مم · مش م». The empty
    // state is the field's hint, where the other two fields already put it.
    'cover' => 'Cover (mm)',
    'column' => 'Column (mm)',
    'pu' => 'Axial load Pu (kN)',
    'pileDia' => 'Pile diameter (mm)',
    // A count, and the label says so: «الخوازيق» beside «قطر الخازوق، مم» read
    // as a second length.
    'pileCount' => 'Pile count',
    'pileCapacity' => 'Pile capacity (kN)',
    'bottomBar' => 'Bottom bar (mm)',
    'fcu' => 'fcu (MPa)',
    'fy' => 'fy (MPa)',
    _ => 'Aggregate (mm)',
  };

  /// The three columns' names, so the pair of numbers in a row is read in the
  /// order it is printed and not the order the reader assumes.
  Widget _header() {
    final TextStyle? style = arabicReady(
      Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // The header sits on the same three columns as the rows, so it takes the
        // same widths: a header that does not shrink overflows the phone before
        // the rows do.
        final bool narrow = c.maxWidth < 420;
        final double gap = narrow ? 8 : 16;
        final double verdictWidth = narrow ? 76 : 104;
        return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: <Widget>[
          Expanded(flex: 6, child: Text(_ar('CHECK'), style: style)),
          SizedBox(width: gap),
          Expanded(
            flex: 4,
            child: Text(
              _ar('REQUIRED / AVAILABLE'),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
          SizedBox(width: gap),
          SizedBox(
            width: verdictWidth,
            child: Text(
              _ar('VERDICT'),
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
        );
      },
    );
  }

  /// The page's row is [CheckRow], shared with every other screen that prints a
  /// check: the shape is the reader's, not this page's.
  Widget _row(CapCheck c) {
    final demand = c.demand;
    final capacity = c.capacity;
    // A row that did not compute prints no number. The two figures it would
    // print are the ones it could not compare, and a number beside "not
    // computed" is read as the result: the note names the missing field, and
    // that is the only thing the row has to say.
    final value = c.verdict == CapVerdict.notComputed || demand == null
        ? ''
        : '${demand.toStringAsFixed(1)}'
              '${capacity == null ? '' : ' / ${capacity.toStringAsFixed(1)}'}'
              ' ${c.unit}';
    return CheckRow(
      name: c.name,
      value: value,
      verdict: _verdict(c.verdict),
      note: c.note,
    );
  }

  String _verdict(CapVerdict v) => switch (v) {
    CapVerdict.withinLimit => _ar('WITHIN LIMIT'),
    CapVerdict.overLimit => _ar('OVER LIMIT'),
    CapVerdict.notComputed => _ar('NOT COMPUTED'),
    CapVerdict.notApplicable => _ar('NOT APPLICABLE'),
    CapVerdict.notCovered => _ar('THE CODE DOES NOT COVER THIS CASE'),
    CapVerdict.review => _ar('REVIEW'),
  };
}
