// The flat slab on screen: the type inside the slabs module.
//
// Every number here is the engine's. A check that was not computed keeps its row
// and prints its reason - the rule the sheet's other modules follow, and the one
// a reader needs: a missing row reads as a pass.

import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'design/tokens.dart';
import 'flat_slab.dart';
import 'l10n.dart';

class FlatSlabView extends StatefulWidget {
  const FlatSlabView({super.key, this.onState});

  /// The state the design comes to, told to the sheet that holds it: the badge
  /// at the top is the element's verdict, and it must not disagree with the
  /// table under it.
  final ValueChanged<FlatSlabState>? onState;

  @override
  State<FlatSlabView> createState() => _FlatSlabViewState();
}

class _FlatSlabViewState extends State<FlatSlabView> {
  final _spanX = TextEditingController(text: '6');
  final _spanY = TextEditingController(text: '5');
  final _thickness = TextEditingController(text: '200');
  final _column = TextEditingController(text: '400');
  final _reaction = TextEditingController(text: '300');
  final _live = TextEditingController(text: '3');
  final _dead = TextEditingController(text: '5');
  FlatSlabPanel _panel = FlatSlabPanel.interior;
  FlatSlabSupport _support = FlatSlabSupport.a;

  double _v(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  FlatSlabInput get _input {
    final config = columnsConfigFromAppState();
    final cover = config.coverMm;
    return FlatSlabInput(
      spanXM: _v(_spanX),
      spanYM: _v(_spanY),
      thicknessMm: _v(_thickness),
      // -1 is "not entered": the cover module has no value, and the design
      // refuses rather than measuring from a cover nobody gave.
      coverMm: cover > 0 ? cover : -1,
      barDiaMm: 12,
      columnXmm: _v(_column),
      columnYmm: _v(_column),
      columnReactionKn: _v(_reaction),
      fcu: config.fcu ?? 0,
      fy: config.fy ?? 0,
      panelsX: 3,
      panelsY: 3,
      liveLoadKnm2: _v(_live),
      deadLoadKnm2: _v(_dead),
      adjacentSpanDiff: 0.05,
      panel: _panel,
      support: _support,
    );
  }

  @override
  void dispose() {
    for (final c in [
      _spanX,
      _spanY,
      _thickness,
      _column,
      _reaction,
      _live,
      _dead,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Color _tone(BuildContext context, FlatSlabState s) => switch (s) {
    FlatSlabState.pass => context.palette.pass,
    FlatSlabState.fail => context.palette.fail,
    FlatSlabState.review => context.palette.review,
    FlatSlabState.notComputed => context.palette.muted,
    FlatSlabState.notApplicable => context.palette.muted,
  };

  @override
  Widget build(BuildContext context) {
    final r = flatSlabDesign(_input);
    if (widget.onState != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onState!(r.state);
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headline(context, r),
        const SizedBox(height: 10),
        _fields(context),
        const SizedBox(height: 12),
        _checks(context, r),
        const SizedBox(height: 12),
        _moments(context, r),
      ],
    );
  }

  Widget _headline(BuildContext context, FlatSlabResult r) {
    final tone = _tone(context, r.state);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            tr('Flat slab'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.palette.ink,
            ),
          ),
          const Spacer(),
          Text(
            trf('the panel: {0}', [tr(r.state.label)]),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fields(BuildContext context) {
    final rows = <(String, TextEditingController)>[
      // A unit follows the number, not the label: Lx (م), not Lx m.
      ('Lx m', _spanX),
      ('Ly m', _spanY),
      ('t mm', _thickness),
      ('column mm', _column),
      ('reaction kN', _reaction),
      ('live load', _live),
      ('dead load', _dead),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, c) in rows)
              SizedBox(
                width: 96,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(label),
                      style: TextStyle(
                        fontSize: 9.5,
                        color: context.palette.muted,
                      ),
                    ),
                    TextField(
                      controller: c,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.palette.ink,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide(
                            color: context.palette.hairline,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final p in FlatSlabPanel.values) ...[
              _chip(
                context,
                tr(p.label),
                _panel == p,
                () => setState(() => _panel = p),
              ),
              const SizedBox(width: 6),
            ],
            const SizedBox(width: 8),
            for (final s in FlatSlabSupport.values) ...[
              _chip(
                context,
                tr('support ${s.label}'),
                _support == s,
                () => setState(() => _support = s),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    bool on,
    VoidCallback onTap,
  ) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: on
            ? context.palette.brand.withValues(alpha: 0.14)
            : context.palette.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: on ? context.palette.brand : context.palette.hairline,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: on ? context.palette.brand : context.palette.inkSoft,
        ),
      ),
    ),
  );

  Widget _checks(BuildContext context, FlatSlabResult r) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('The checks'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        for (final c in r.checks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(c.name),
                        style: TextStyle(
                          fontSize: 10,
                          color: context.palette.inkSoft,
                        ),
                      ),
                    ),
                    // One left-to-right run: inside an Arabic line bidi turns
                    // "200 / 139" into "139 / 200", and the row then reads as
                    // the capacity measured against the demand.
                    Text(
                      expr(
                        '${c.value == null ? "—" : _num(c.value!)}'
                        '${c.limit == null ? "" : " / ${_num(c.limit!)}"}',
                      ),
                      style: TextStyle(
                        fontSize: 10,
                        color: context.palette.inkSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 78,
                      // A value row prints no verdict: nothing was compared on
                      // it, and "passes" beside a number that no limit was set
                      // against is a verdict the reader would take for a check.
                      child: Text(
                        c.isCheck ? tr(c.state.label) : '',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _tone(context, c.state),
                        ),
                      ),
                    ),
                  ],
                ),
                // The reason is printed under the row and never dropped: a row
                // that says not computed without saying why is a row a reader
                // cannot act on.
                Text(
                  tr(c.note),
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.35,
                    color: context.palette.muted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _moments(BuildContext context, FlatSlabResult r) {
    if (r.steel.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('Table 6-5, p.6-24: the moments and the steel'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        for (final s in r.steel)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    '${s.moment.direction} · ${tr(s.moment.strip)} · '
                    '${tr(s.moment.kind)}',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: context.palette.inkSoft,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    expr(
                      '${s.moment.momentPerMetreKnm.toStringAsFixed(1)} kNm/m',
                    ),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: context.palette.inkSoft,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    expr(
                      '${s.asRequiredMm2.toStringAsFixed(0)} / '
                      '${s.asProvidedMm2.toStringAsFixed(0)}',
                    ),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: context.palette.inkSoft,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    expr(
                      'φ${s.barDiaMm.toStringAsFixed(0)}@'
                      '${s.spacingMm.toStringAsFixed(0)}',
                    ),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: s.ok ? context.palette.pass : context.palette.fail,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _num(double v) {
    final a = v.abs();
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(1);
    return v.toStringAsFixed(3);
  }
}
