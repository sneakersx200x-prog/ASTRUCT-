// The slab screen: five inputs, the engine, and the rows it returns.
//
// The fields start empty when the project holds nothing. A blank field is not a
// zero: the engine is not called until all five are held, and the screen says
// which ones are missing instead of designing on a number nobody typed.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/slab/slab_engine.dart';
import '../../engine/design/slab/slab_self_weight.dart';
import '../../engine/input/covers/cover_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One slab input: the key it is stored under, its name, and its unit.
///
/// [required] is about the table under the fields, not about the design: the
/// five the screen has always carried are what [SlabInputs] needs to print a
/// row, and the panel's spans and loads are what the sheet needs to design the
/// panel. Making the new fields required here would leave a project that was
/// entered before them with no table at all, which is a regression dressed as
/// a stricter check.
class SlabField {
  const SlabField(this.key, this.labelEn, this.unit, {this.required = true});
  final String key;
  final String labelEn;
  final String unit;
  final bool required;
}

const List<SlabField> kSlabFields = <SlabField>[
  // The five the screen has always carried, first, because the screen's own
  // rows read them by position: the grades, the cover, the bar and the
  // thickness.
  SlabField('fcu', 'Concrete fcu', 'MPa'),
  SlabField('fy', 'Steel fy', 'MPa'),
  SlabField('cover', 'Clear cover', 'mm'),
  SlabField('barDia', 'Main bar db', 'mm'),
  SlabField('thickness', 'Thickness t', 'mm'),
  // Then the panel: the two spans and the load are what the sheet needs to
  // print a slab at all, and the continuity is how many of its edges are
  // continuous - 0, 1 or 2 in each direction, and 0 is a number, not an empty
  // field. The two load parts are what the design splits wu into.
  SlabField('spanM', 'Short span', 'm', required: false),
  SlabField('otherSpanM', 'Long span', 'm', required: false),
  SlabField('wu', 'Design load wu', 'kN/m2', required: false),
  SlabField('shortContinuity', 'Continuous edges, short way', '0-2', required: false),
  SlabField('longContinuity', 'Continuous edges, long way', '0-2', required: false),
  SlabField('wDead', 'Dead part of the load', 'kN/m2', required: false),
  SlabField('wLive', 'Live part of the load', 'kN/m2', required: false),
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

  double? _read(String key) => _project?.maybeNumber('slab', key);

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
    _c = <TextEditingController>[
      for (final SlabField f in kSlabFields)
        TextEditingController(text: _text(_read(f.key))),
    ];
    _loadCover();
  }

  static String _text(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v');

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    _durability.dispose();
    super.dispose();
  }

  double? _value(int i) => double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  List<SlabField> get _missing {
    final List<SlabField> out = <SlabField>[];
    for (int i = 0; i < kSlabFields.length; i++) {
      final SlabField f = kSlabFields[i];
      if (f.required && _value(i) == null) out.add(f);
    }
    return out;
  }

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
      fcu: _value(0)!,
      fy: _value(1)!,
      cover: _value(2)!,
      barDiameter: _value(3)!,
      thickness: _value(4)!,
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
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? ProjectStore().save;
    writer(p);
  }

  void _writeDurability() {
    final Project? p = _project;
    setState(() {});
    if (p == null) return;
    final double? v = double.tryParse(_durability.text.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules[_coverModule]?.remove('durability');
    } else {
      p.setValue(_coverModule, 'durability', v);
    }
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? ProjectStore().save;
    writer(p);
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
      final Widget input = Row(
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
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String v) => _write(i, v),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 42,
            child: Text(kSlabFields[i].unit, style: ts(context, size: 11, color: t.muted)),
          ),
        ],
      );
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

  void _write(int i, String raw) {
    final Project? p = _project;
    setState(() {});
    if (p == null) return;
    p.modules['slab'] ??= <String, dynamic>{};
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.modules['slab']!.remove(kSlabFields[i].key);
    } else {
      p.modules['slab']![kSlabFields[i].key] = v;
    }
    final Future<SaveResult> Function(Project) writer = widget.save ?? ProjectStore().save;
    writer(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final SlabInputs? inputs = _inputs;
    final List<Computed> rows = inputs == null ? const <Computed>[] : inputs.results;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Slab design'),
          subtitle: _project == null ? tr('No project open') : tr('The panel and the materials'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kSlabFields.length; i++)
                _fieldCell(context, t, i),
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
                      label: Text('${tr(e.label)} · ${e.printedRange}'),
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
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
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
        // The floor's own weight, from the engine that knows the two floors it
        // can weigh. The page supplies the thickness the project holds and the
        // concrete's unit weight from the loads module - one home each - and
        // prints the engine's own arithmetic beside the number, so the figure
        // can be checked rather than believed.
        SectionCard(
          title: tr('The slab\'s own weight'),
          subtitle: tr('what a square metre of this floor weighs before anything '
              'is put on it'),
          child: _selfWeight(context, t),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Results'),
          subtitle: inputs == null
              ? tr('Not computed')
              : tr('Each row with its own cell'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (inputs == null)
                Text(
                  '${tr('Not computed')} — ${tr('missing')}: '
                  '${_missing.map((SlabField f) => tr(f.labelEn)).join(' · ')}',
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
                                Text(r.formula, style: ts(context, size: 10.5, color: t.faint)),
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
                                r.state.name.toUpperCase(),
                                style: ts(context, size: 9.5, color: _stateColor(t, r.state)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  /// The Arabic half of an engine label. The engine carries both languages in
  /// one string; the screen is Arabic, so it prints one.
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
      case Verification.definition:
        return null;
      case Verification.arithmeticOnly:
        return t.muted;
      case Verification.review:
        return t.amber;
      case Verification.invalid:
        return t.rose;
    }
  }
  /// One square metre of this floor, weighed by the engine. Nothing is computed
  /// here: the thickness is the project's, the concrete's unit weight is the
  /// loads module's, and the engine returns the figure or the names of what it
  /// is missing.
  Widget _selfWeight(BuildContext context, AppTokens t) {
    final double? thicknessMm = _read('thickness');
    final double? gConc = _project?.maybeNumber('loads', 'gConc');
    if (thicknessMm == null || gConc == null) {
      final List<String> waiting = <String>[
        if (thicknessMm == null) tr('Slab thickness'),
        if (gConc == null) tr('Concrete unit weight'),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('the weight is not computed until these are entered'),
              style: ts(context, size: 12, color: t.muted)),
          const SizedBox(height: 6),
          for (final String w in waiting)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('· $w', style: ts(context, size: 12, color: t.amber)),
            ),
        ],
      );
    }
    final SlabSelfWeight w = slabSelfWeight(
      SlabSelfInputs(
        kind: SlabKind.solid,
        thicknessM: thicknessMm / 1000,
        concreteKnm3: gConc,
      ),
    );
    final double? knm2 = w.knm2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(tr('The slab\'s own weight'),
                  style: ts(context, size: 12.5)),
            ),
            Text(
              knm2 == null
                  ? tr('not computed')
                  : '${knm2.toStringAsFixed(2)} kN/m2',
              style: ts(
                context,
                size: 14,
                weight: FontWeight.w600,
                color: knm2 == null ? t.muted : t.text,
                tnum: true,
              ),
            ),
          ],
        ),
        if (w.working.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Text(w.working, style: ts(context, size: 11, color: t.faint)),
        ],
        const SizedBox(height: 4),
        Text(tr('the floor is weighed as a solid slab'),
            style: ts(context, size: 11, color: t.faint)),
      ],
    );
  }

}
