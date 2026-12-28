// الجسات ← التوصية: the geotech engine's recommendation, read off the boreholes
// the project holds and the two soil numbers already on the sheet.
//
// Two rules decide the shape of this card, and both are the engine's, not mine:
//
// 1. Nothing here is on a default. The engine returns null when it has no
//    boreholes, when the soil is the sample, or when the founding level reads
//    no layer; the card prints the engine's own sentence for that case instead
//    of an empty result. A recommendation drawn from a default is a verdict
//    about ground nobody described.
// 2. The layers come in as the soil report's own JSON, the shape
//    `readBoreholes` validates. The report is where the layers live, and the
//    engine's reader is the one that refuses a gap, an overlap or a hole that
//    does not start at ground level. A second editor here would be a second
//    place that can write the same layers, and the one nobody remembers.
//
// The founding level and the allowable bearing are the two values the soil card
// above already owns, so they are read from there and not typed twice.
import 'package:flutter/material.dart';

import '../../engine/design/geotech/geotech_engine.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

class SoilGeotechCard extends StatefulWidget {
  const SoilGeotechCard({
    super.key,
    required this.project,
    this.save,
    this.onChanged,
  });

  /// The open project, or null when none is open.
  final Project? project;

  /// How a changed project is written back. Given in a test.
  final Future<SaveResult> Function(Project)? save;

  final VoidCallback? onChanged;

  @override
  State<SoilGeotechCard> createState() => _SoilGeotechCardState();
}

class _SoilGeotechCardState extends State<SoilGeotechCard> {
  // The two numbers the recommendation's area check needs and the sheet does
  // not hold. They are the card's own, and the card says so: an empty field is
  // an input nobody entered, and the engine then skips that check rather than
  // guessing a load.
  final EngineField _load = EngineField('gt_load', 'Service load on the soil', 'kN');
  final EngineField _area = EngineField('gt_area', 'Building footprint', 'm²');

  @override
  void dispose() {
    _load.c.dispose();
    _area.c.dispose();
    super.dispose();
  }

  String get _raw {
    final Object? v = widget.project?.modules['soil']?['boreholes'];
    return v is String ? v : '';
  }

  double? get _bearing => widget.project?.maybeNumber('soil', 'bearing');
  double? get _founding => widget.project?.maybeNumber('soil', 'foundingDepth');

  Future<void> _editLayers() async {
    final Project? p = widget.project;
    if (p == null) return;
    final TextEditingController c = TextEditingController(text: _raw);
    final String? next = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Boreholes from the soil report')),
        content: SizedBox(
          width: 520,
          child: TextField(
            key: const ValueKey<String>('gt_boreholes_field'),
            controller: c,
            maxLines: 12,
            style: ts(ctx, size: 12),
            decoration: InputDecoration(
              hintText:
                  '{"holes":[{"id":"BH1","gwt":3.0,"layers":['
                  '{"from":0,"to":2,"kind":1,"spt":12,"gamma":18},'
                  '{"from":2,"to":9,"kind":3,"cu":60,"gamma":17}]}]}',
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            key: const ValueKey<String>('gt_boreholes_save'),
            onPressed: () => Navigator.of(ctx).pop(c.text),
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (next == null) return;
    p.modules['soil'] ??= <String, dynamic>{};
    p.modules['soil']!['boreholes'] = next;
    final Future<SaveResult> Function(Project) writer =
        widget.save ?? ProjectStore().save;
    final SaveResult r = await writer(p);
    if (!mounted) return;
    setState(() {});
    if (r.ok) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BoreholesRead read = readBoreholes(_raw);
    final double? bearing = _bearing;
    final double? founding = _founding;

    final FoundationRecommendation? rec = read.holes.isEmpty
        ? null
        : recommendFoundation(
            FoundationInputs(
              boreholes: read.holes,
              foundingDepthM: founding ?? 0,
              allowableBearingKpa: bearing ?? 0,
              totalServiceLoadKN: _load.value ?? 0,
              planAreaM2: _area.value ?? 0,
            ),
          );

    return SectionCard(
      title: tr('Soil and the foundation it allows'),
      subtitle: widget.project == null
          ? tr('No project open')
          : tr('The recommendation is the geotech engine on the boreholes, '
                'nothing else'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Where the layers come from, and what is stored.
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  read.holes.isEmpty
                      ? tr('No boreholes are stored on this project')
                      : tr('${read.holes.length} boreholes stored'),
                  style: ts(context, size: 12.5, color: t.muted),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('gt_boreholes_edit'),
                onPressed: widget.project == null ? null : _editLayers,
                child: Text(tr('Boreholes from the soil report')),
              ),
            ],
          ),
          // The reader's own refusal, printed where it happened: a layer list
          // that does not start at ground level or overlaps is not soil, and
          // nothing is designed on it.
          if (read.error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                read.error,
                style: ts(context, size: 12, color: t.fail),
              ),
            ),
          if (read.holes.isNotEmpty)
            for (final String note in layerDisagreementNotes(read.holes))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  note,
                  style: ts(context, size: 11, color: t.faint),
                ),
              ),
          const SizedBox(height: 6),
          // The two numbers the sheet does not hold. Both are the card's.
          engineFieldRow(context, t, _load, onChanged: () => setState(() {})),
          engineFieldRow(context, t, _area, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          // The soil values the recommendation stands on, read from the card
          // above so there is one place they are written.
          engineLine(
            context,
            t,
            'Founding depth',
            founding == null
                ? tr('not entered')
                : '${founding.toStringAsFixed(2)} m',
          ),
          engineLine(
            context,
            t,
            'Allowable bearing',
            bearing == null
                ? tr('not entered')
                : '${bearing.toStringAsFixed(0)} kN/m²',
          ),
          const Divider(height: 20),
          ..._body(context, t, read, rec, bearing, founding),
        ],
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    AppTokens t,
    BoreholesRead read,
    FoundationRecommendation? rec,
    double? bearing,
    double? founding,
  ) {
    // Every null the engine can return has its own sentence, because the four
    // are four different situations and one "no result" line would hide which.
    if (read.error.isNotEmpty) {
      return <Widget>[
        Text(
          tr('No recommendation: the layer list was refused above'),
          style: ts(context, size: 12.5, color: t.muted),
        ),
      ];
    }
    if (read.holes.isEmpty) {
      return <Widget>[
        Text(
          tr('No recommendation: there are no boreholes on the project, and '
             'the recommendation is not drawn from a default soil'),
          style: ts(context, size: 12.5, color: t.muted),
        ),
      ];
    }
    if (soilIsSample(read.holes)) {
      return <Widget>[
        Text(kSampleSoilRefusalAr, style: ts(context, size: 12.5, color: t.fail)),
      ];
    }
    if ((founding ?? 0) <= 0) {
      return <Widget>[
        Text(
          tr('No recommendation: the founding level is not entered on the soil '
             'card, and the bearing layer is read off that level'),
          style: ts(context, size: 12.5, color: t.muted),
        ),
      ];
    }
    if (rec == null) {
      final double end = read.holes
          .map((Borehole b) => b.layers.isEmpty ? 0.0 : b.layers.last.toM)
          .reduce((double a, double b) => a > b ? a : b);
      return <Widget>[
        Text(
          noLayerAtFoundingRefusal(
            arabic: true,
            foundingDepthM: founding!,
            layersEndM: end,
          ),
          style: ts(context, size: 12.5, color: t.fail),
        ),
      ];
    }

    return <Widget>[
      engineLine(
        context,
        t,
        'Recommendation',
        rec.kind.labelAr,
      ),
      engineLine(
        context,
        t,
        'Water table',
        '${rec.gwtDepthM.toStringAsFixed(2)} m',
      ),
      engineLine(
        context,
        t,
        'Bearing layer',
        rec.bearingLayer == null
            ? tr('none read at the founding level')
            : '${rec.bearingLayer!.kind.labelAr} '
                  '${rec.bearingLayer!.fromM.toStringAsFixed(1)}–'
                  '${rec.bearingLayer!.toM.toStringAsFixed(1)} m',
      ),
      engineLine(
        context,
        t,
        'Area the load needs',
        rec.requiredAreaM2 <= 0
            ? tr('not computed: the service load is not entered')
            : '${rec.requiredAreaM2.toStringAsFixed(1)} m²',
      ),
      if (rec.areaFraction > 0)
        engineLine(
          context,
          t,
          'That area of the footprint',
          '${(rec.areaFraction * 100).toStringAsFixed(1)} %',
        ),
      for (final FoundationReason r in rec.reasons)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(r.text, style: ts(context, size: 12.5)),
              Text(r.source, style: ts(context, size: 10.5, color: t.faint)),
            ],
          ),
        ),
      if (rec.rejected.isNotEmpty) ...<Widget>[
        const SizedBox(height: 8),
        Text(
          tr('Considered and not chosen'),
          style: ts(context, size: 12, weight: FontWeight.w600),
        ),
        for (final FoundationReason r in rec.rejected)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${r.text} — ${r.source}',
              style: ts(context, size: 11.5, color: t.muted),
            ),
          ),
      ],
      if (rec.columnLoadNote.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            rec.columnLoadNote,
            style: ts(context, size: 11, color: t.faint),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        rec.caveat,
        style: ts(context, size: 11, color: t.faint),
      ),
    ];
  }
}
