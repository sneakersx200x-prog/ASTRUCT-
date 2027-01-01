// The soil report: the borehole, its layers, the water, the test piles, and the
// foundation the ground supports - each answer with its reason.
//
// The geotechnical engine has read the project's ground block since it was
// written: `recommendFoundation` names a foundation and says why, refuses by
// name on missing data, and `pileCapacity` turns the layers into a pile's
// capacity. Nothing in `lib` wrote that block. The layers were typed into tests
// and drawing tools and no screen could enter them, so an engineer holding a
// soil report had no door into the app at all - which is the gap this page is.
//
// The numbers keep one home. The founding level is `soil/foundingDepth`, the key
// the soil card on Inputs writes: this page writes it through the same
// `setSoilNumber`, which takes the ground block's older copy out, so the level
// the layers are read at and the level the design reads cannot be two numbers.
// Everything else here is the block's own: `geotech/gwt`, `geotech/groundLevel`,
// `geotech/soilKind`, `geotech/layers` and `geotech/piles`.
//
// Nothing on this page computes. Every number is the engine's, and a field left
// empty is a refusal with a name, never a zero.
import 'package:flutter/material.dart';

import '../../engine/design/geotech/geotech_engine.dart';
import '../../engine/input/project/geotech_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/soil_inputs.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// The water level nobody entered, held out of the recommendation.
///
/// `Borehole.gwtDepthM` reads zero as "water at the surface", and the block
/// stores nothing at all for a level the report did not give - the two states
/// arrive here as the same number. A recommendation told "water at 0.00 m" adds
/// the dewatering line to a site nobody said was wet, so an absent level is
/// held out of the depth the engine compares, and the page says the line is not
/// decided. Nothing is printed from this value.
const double _kNoWaterRecorded = double.infinity;

/// The page.
class GeotechScreen extends StatefulWidget {
  const GeotechScreen({super.key});

  @override
  State<GeotechScreen> createState() => _GeotechScreenState();
}

class _GeotechScreenState extends State<GeotechScreen> {
  final TextEditingController _founding = TextEditingController();
  final TextEditingController _gwt = TextEditingController();
  final TextEditingController _level = TextEditingController();
  final List<_LayerRow> _layers = <_LayerRow>[];
  final List<_PileRow> _piles = <_PileRow>[];
  SoilKind? _kind;
  /// The project this page was last loaded from, by identity. A page that
  /// gates on a bool loads once and then shows the first project for ever.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p = context.app.project;
    if (p == null || identical(_loadedFor, p)) return;
    _loadedFor = p;
    _load(p);
  }

  /// The project's own ground, put back into the fields. A number the project
  /// does not hold stays empty: a field pre-filled with a plausible value is a
  /// design nobody asked for.
  void _load(Project? p) {
    if (p == null) return;
    _founding.text = fieldText(foundingDepthOf(p).value);
    _gwt.text = fieldText(p.maybeNumber(kGeotechModule, 'gwt'));
    // Zero is the block's "the report gave no levels", not a level of 0.00 m
    // above the sea: the field opens empty, and an empty field clears the key.
    final double? level = p.maybeNumber(kGeotechModule, 'groundLevel');
    _level.text = fieldText(level == null || level == 0 ? null : level);
    final int? kind = p.maybeNumber(kGeotechModule, 'soilKind')?.round();
    _kind = kind != null && kind >= 0 && kind < SoilKind.values.length
        ? SoilKind.values[kind]
        : null;
    // The rows come from the project's own maps, not from `SoilLayer`: the
    // reader hands the engine 0 for a strength the row does not carry, and a
    // field that printed that 0 would show a measurement nobody took. A key the
    // row does not hold opens empty here.
    final Object? rawLayers = p.value<Object>(kGeotechModule, 'layers');
    if (rawLayers is List) {
      for (final Object? raw in rawLayers) {
        if (raw is! Map) continue;
        final int? k = (raw['kind'] as num?)?.round();
        if (k == null || k < 0 || k >= SoilKind.values.length) continue;
        _layers.add(
          _LayerRow(
            from: _numberIn(raw['from']),
            to: _numberIn(raw['to']),
            kind: SoilKind.values[k],
            qAll: _numberIn(raw['qAll']),
            cu: _numberIn(raw['cu']),
            phi: _numberIn(raw['phi']),
            gamma: _numberIn(raw['gamma']),
            spt: (raw['spt'] as num?)?.toInt(),
            description: raw['description'] is String
                ? raw['description'] as String
                : '',
          ),
        );
      }
    }
    final Object? raw = p.value<Object>(kGeotechModule, 'piles');
    if (raw is List) {
      for (final Object? row in raw) {
        if (row is! Map) continue;
        final int? t = (row['type'] as num?)?.round();
        if (t == null || t < 0 || t >= PileType.values.length) continue;
        _piles.add(
          _PileRow(
            type: PileType.values[t],
            diameterMm: (row['diameterMm'] as num?)?.toDouble(),
            lengthM: (row['lengthM'] as num?)?.toDouble(),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _founding,
      _gwt,
      _level,
    ]) {
      c.dispose();
    }
    for (final _LayerRow r in _layers) {
      r.dispose();
    }
    for (final _PileRow r in _piles) {
      r.dispose();
    }
    super.dispose();
  }

  /// A number as the project stores it: a value, or null when the row holds
  /// nothing under that key.
  static double? _numberIn(Object? v) =>
      v is num ? v.toDouble() : (v is String ? parseNumber(v) : null);

  double? _n(TextEditingController c) {
    final String raw = c.text.trim();
    if (raw.isEmpty) return null;
    return parseNumber(raw);
  }

  /// One block key, written and saved. A null clears it: a number the engineer
  /// withdrew is not a zero.
  Future<void> _write(String key, Object? value) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return Future<void>.value();
    if (value == null) {
      p.clear(kGeotechModule, key);
      app.noteValueWritten();
      return app.saveProject(p).then((_) {});
    }
    return app.writeValue(kGeotechModule, key, value).then((_) {});
  }

  /// The founding level, where it lives: the soil card's key, through the one
  /// writer, which takes the block's older copy out with it.
  void _writeFounding() {
    final AppState app = context.app;
    if (app.project == null) return;
    app.writeSoilNumber(kSoilFoundingDepthKey, _n(_founding));
  }

  void _writeLayers() {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (final _LayerRow r in _layers) {
      final double? from = _n(r.from);
      final double? to = _n(r.to);
      if (from == null || to == null || r.kind == null) continue;
      rows.add(
        geotechLayerRow(
          fromM: from,
          toM: to,
          kind: r.kind!,
          qAllKpa: _n(r.qAll),
          cuKpa: _n(r.cu),
          phiDeg: _n(r.phi),
          gammaKnm3: _n(r.gamma),
          sptN: _n(r.spt)?.round(),
          description: r.description.text.trim(),
        ),
      );
    }
    _write('layers', rows.isEmpty ? null : rows);
  }

  void _writePiles() {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (final _PileRow r in _piles) {
      final double? d = _n(r.diameter);
      final double? l = _n(r.length);
      if (r.type == null || d == null || l == null) continue;
      rows.add(<String, dynamic>{
        'type': r.type!.index,
        'diameterMm': d,
        'lengthM': l,
      });
    }
    _write('piles', rows.isEmpty ? null : rows);
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final Project? p = context.app.project;
    final GeotechInputs g = geotechOf(p);
    final BearingRead bearing = bearingKpaOf(p);
    final bool gwtEntered = p?.value<Object>(kGeotechModule, 'gwt') != null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('SOIL REPORT'),
          subtitle: tr(
              'the boreholes, their layers, the water, and the foundation the ground supports'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _numberField(
                context,
                label: tr('Founding depth'),
                controller: _founding,
                unit: 'm',
                source: tr(
                    'the level the layers are read at, and the level the design reads: Inputs!C91'),
                onChanged: (_) {
                  _changed();
                  _writeFounding();
                },
              ),
              _numberField(
                context,
                label: tr('The water table'),
                controller: _gwt,
                unit: 'm',
                source: tr(
                    'depth below the ground surface, as the soil report gives it'),
                onChanged: (_) {
                  _changed();
                  _write('gwt', _n(_gwt));
                },
              ),
              _numberField(
                context,
                label: tr('The ground level'),
                controller: _level,
                unit: 'm',
                source: tr(
                    'the report\'s own levels; left empty, the levels are depths below the surface'),
                onChanged: (_) {
                  _changed();
                  _write('groundLevel', _n(_level));
                },
              ),
              const SizedBox(height: 8),
              _kindRow(context, t, ar),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE BOREHOLE LAYERS'),
          subtitle: tr(
              'one borehole, from the top down, in the order the report logged it'),
          trailing: Text('${_layers.length}',
              style: ts(context, size: 12, color: t.muted)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_layers.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    tr('no layer is entered: add the first one from the soil report, and the recommendation and the pile capacity start working on your site'),
                    style: ts(context, size: 12, color: t.muted, height: 1.4),
                  ),
                ),
              for (int i = 0; i < _layers.length; i++)
                _layerCard(context, t, ar, i),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _layers.add(_LayerRow()));
                      _writeLayers();
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(tr('Add a layer')),
                  ),
                  const SizedBox(width: 8),
                  if (_layers.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        final _LayerRow last = _layers.removeLast();
                        last.dispose();
                        setState(() {});
                        _writeLayers();
                      },
                      icon: const Icon(Icons.remove, size: 18),
                      label: Text(tr('Remove the last layer')),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE TEST PILES'),
          subtitle: pickText(kPileBasis, kPileBasisEn),
          trailing: Text('${_piles.length}',
              style: ts(context, size: 12, color: t.muted)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < _piles.length; i++)
                _pileCard(context, t, ar, i, g, gwtEntered),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _piles.add(_PileRow()));
                      _writePiles();
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(tr('Add a test pile')),
                  ),
                  const SizedBox(width: 8),
                  if (_piles.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        final _PileRow last = _piles.removeLast();
                        last.dispose();
                        setState(() {});
                        _writePiles();
                      },
                      icon: const Icon(Icons.remove, size: 18),
                      label: Text(tr('Remove the last pile')),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _recommendationCard(context, t, ar, p, g, bearing, gwtEntered),
      ],
    );
  }

  Widget _kindRow(BuildContext context, AppTokens t, bool ar) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('The soil at the founding level'),
                    style: ts(context,
                        size: 12.5, weight: FontWeight.w600, color: t.text)),
                const SizedBox(height: 2),
                Text(tr('what the report calls the layer the footing bears on'),
                    style: ts(context, size: 9.5, color: t.faint)),
              ],
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<SoilKind>(
              value: _kind,
              hint: Text(tr('not entered'),
                  style: ts(context, size: 12, color: t.faint)),
              isDense: true,
              items: <DropdownMenuItem<SoilKind>>[
                for (final SoilKind k in SoilKind.values)
                  DropdownMenuItem<SoilKind>(
                    value: k,
                    child: Text(ar ? k.labelAr : k.labelEn,
                        style: ts(context, size: 12.5)),
                  ),
              ],
              onChanged: (SoilKind? v) {
                setState(() => _kind = v);
                _write('soilKind', v?.index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _layerCard(BuildContext context, AppTokens t, bool ar, int i) {
    final _LayerRow r = _layers[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  trf('Layer {0}', <String>['${i + 1}']),
                  style: ts(context,
                      size: 12, weight: FontWeight.w700, color: t.muted),
                ),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<SoilKind>(
                  value: r.kind,
                  hint: Text(tr('kind'),
                      style: ts(context, size: 11.5, color: t.faint)),
                  isDense: true,
                  items: <DropdownMenuItem<SoilKind>>[
                    for (final SoilKind k in SoilKind.values)
                      DropdownMenuItem<SoilKind>(
                        value: k,
                        child: Text(ar ? k.labelAr : k.labelEn,
                            style: ts(context, size: 12)),
                      ),
                  ],
                  onChanged: (SoilKind? v) {
                    setState(() => r.kind = v);
                    _writeLayers();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _small(context, 'from', r.from, 'm'),
              _small(context, 'to', r.to, 'm'),
              _small(context, 'q_all', r.qAll, 'kN/m²'),
              _small(context, 'cu', r.cu, 'kN/m²'),
              _small(context, 'phi', r.phi, 'deg'),
              _small(context, 'gamma', r.gamma, 'kN/m³'),
              _small(context, 'SPT', r.spt, ''),
            ],
          ),
          const SizedBox(height: 6),
          // The report's own words for the layer. Nothing computes from it: it
          // is what makes a row typed today recognisable against the paper it
          // came from, and it is written under the same key `layersOf` reads.
          TextField(
            controller: r.description,
            onChanged: (_) {
              _changed();
              _writeLayers();
            },
            textDirection: TextDirection.rtl,
            style: ts(context, size: 12),
            decoration: InputDecoration(
              isDense: true,
              labelText: tr('description'),
              hintText: tr('as the report words it'),
              hintStyle: ts(context, size: 10.5, color: t.faint),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _small(BuildContext context, String label, TextEditingController c,
      String unit) {
    final AppTokens t = context.tokens;
    return SizedBox(
      width: 78,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr(label), style: ts(context, size: 10.5, color: t.muted)),
          const SizedBox(height: 2),
          TextField(
            controller: c,
            onChanged: (_) {
              _changed();
              _writeLayers();
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: ts(context, size: 13, weight: FontWeight.w600, tnum: true),
            decoration: InputDecoration(
              isDense: true,
              hintText: unit.isEmpty ? null : unit,
              hintStyle: ts(context, size: 10, color: t.faint),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numberField(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    required String unit,
    required String source,
    required ValueChanged<String> onChanged,
  }) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label,
                    style: ts(context,
                        size: 12.5, weight: FontWeight.w600, color: t.text)),
                const SizedBox(height: 2),
                Text(source, style: ts(context, size: 9.5, color: t.faint)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 88,
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.end,
              style: ts(context, size: 14, weight: FontWeight.w600, tnum: true),
              decoration: InputDecoration(
                isDense: true,
                suffixText: unit.isEmpty ? null : tr(unit),
                suffixStyle: ts(context, size: 10, color: t.faint),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pileCard(BuildContext context, AppTokens t, bool ar, int i,
      GeotechInputs g, bool gwtEntered) {
    final _PileRow r = _piles[i];
    final double? d = _n(r.diameter);
    final double? l = _n(r.length);
    PileCapacityResult? capacity;
    if (r.type != null &&
        d != null &&
        l != null &&
        g.layers.isNotEmpty &&
        l > 0) {
      capacity = pileCapacity(
        PileInputs(
          type: r.type!,
          diameterMm: d,
          lengthM: l,
          layers: g.layers,
          gwtDepthM: gwtEntered ? g.gwtDepthM : 0,
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(trf('Pile {0}', <String>['${i + 1}']),
                    style: ts(context,
                        size: 12, weight: FontWeight.w700, color: t.muted)),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<PileType>(
                  value: r.type,
                  hint: Text(tr('type'),
                      style: ts(context, size: 11.5, color: t.faint)),
                  isDense: true,
                  items: <DropdownMenuItem<PileType>>[
                    for (final PileType type in PileType.values)
                      DropdownMenuItem<PileType>(
                        value: type,
                        child: Text(
                          ar
                              ? pileTypes[type]!.labelAr
                              : pileTypes[type]!.labelEn,
                          style: ts(context, size: 12),
                        ),
                      ),
                  ],
                  onChanged: (PileType? v) {
                    setState(() => r.type = v);
                    _writePiles();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _small(context, 'diameter', r.diameter, 'mm'),
              _small(context, 'length', r.length, 'm'),
            ],
          ),
          if (capacity != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              trf(
                  'the layers give {0} kN allowable, {1} kN ultimate, at a safety factor of {2}',
                  <String>[
                    capacity.allowableKN.toStringAsFixed(0),
                    capacity.ultimateKN.toStringAsFixed(0),
                    capacity.safetyFactor.toStringAsFixed(1),
                  ]),
              style: ts(context,
                  size: 12,
                  weight: FontWeight.w600,
                  color: t.text,
                  height: 1.35),
            ),
            if (capacity.review)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  tr('the number is held up by an input the report has and this page does not: read it as incomplete'),
                  style: ts(context, size: 10.5, color: t.warn, height: 1.35),
                ),
              ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('no capacity: the type, the diameter and the length are needed, and the layers above'),
                style: ts(context, size: 10.5, color: t.faint, height: 1.35),
              ),
            ),
        ],
      ),
    );
  }

  Widget _recommendationCard(
    BuildContext context,
    AppTokens t,
    bool ar,
    Project? p,
    GeotechInputs g,
    BearingRead bearing,
    bool gwtEntered,
  ) {
    // The water a report did not give is held out of the depth the engine
    // compares, so the dewatering line is not added to a site nobody said was
    // wet. See [_kNoWaterRecorded].
    final List<Borehole> holes = <Borehole>[
      for (final Borehole b in g.boreholes)
        Borehole(
          id: b.id,
          xM: b.xM,
          yM: b.yM,
          gwtDepthM: gwtEntered ? b.gwtDepthM : _kNoWaterRecorded,
          groundLevelM: b.groundLevelM,
          layers: b.layers,
        ),
    ];
    final FoundationRecommendation? rec = recommendFoundation(
      FoundationInputs(
        boreholes: holes,
        foundingDepthM: g.foundingDepthM,
        allowableBearingKpa: bearing.kpa,
      ),
    );

    String? refusal;
    if (p == null) {
      refusal = tr('No project open');
    } else if (g.layers.isEmpty) {
      refusal = pickText(kNoSoilRefusalAr, kNoSoilRefusalEn);
    } else if (g.foundingDepthM <= 0) {
      refusal = pickText(kNoFoundingRefusalAr, kNoFoundingRefusalEn);
    } else if (holes.first.layerAt(g.foundingDepthM) == null) {
      final double bottom = holes.first.bottomM;
      refusal = noLayerAtFoundingRefusal(
        arabic: ar,
        foundingDepthM: g.foundingDepthM,
        layersEndM: bottom,
        inGap: g.foundingDepthM < bottom,
      );
    }

    return SectionCard(
      title: tr('THE RECOMMENDATION'),
      subtitle: tr(
          'the foundation the ground supports, with the reason for it and for each one left out'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // What the ground is still missing, by name, before the refusal or the
          // recommendation: "not computed" is a sentence about the app, and the
          // reader's next move is the name of the input that is absent.
          if (g.missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                trf('still missing: {0}',
                    <String>[g.missing.map(tr).join(' · ')]),
                style: ts(context, size: 11, color: t.warn, height: 1.4),
              ),
            ),
          if (refusal != null)
            Text(refusal,
                style: ts(context, size: 12.5, color: t.warn, height: 1.45))
          else if (rec != null) ...<Widget>[
            Text(
              ar ? rec.kind.labelAr : rec.kind.labelEn,
              style:
                  ts(context, size: 16, weight: FontWeight.w700, color: t.text),
            ),
            const SizedBox(height: 8),
            for (final FoundationReason r in rec.reasons) ...<Widget>[
              _reason(context, t, ar, r, t.text),
              const SizedBox(height: 6),
            ],
            if (rec.requiredAreaM2 > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  trf(
                      'the load needs {0} m² of footing at this pressure, {1}% of the footprint',
                      <String>[
                        rec.requiredAreaM2.toStringAsFixed(0),
                        (rec.areaFraction * 100).toStringAsFixed(0),
                      ]),
                  style: ts(context, size: 12, color: t.text, height: 1.35),
                ),
              ),
            const SizedBox(height: 4),
            Text(tr('Why not the others'),
                style: ts(context,
                    size: 11.5, weight: FontWeight.w700, color: t.muted)),
            const SizedBox(height: 4),
            for (final FoundationReason r in rec.rejected) ...<Widget>[
              _reason(context, t, ar, r, t.muted),
              const SizedBox(height: 4),
            ],
          ],
          if (rec != null && !gwtEntered)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('the water level is not entered, so the recommendation says nothing about dewatering'),
                style: ts(context, size: 11, color: t.warn, height: 1.35),
              ),
            ),
          if (rec != null && rec.requiredAreaM2 == 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('the area checks (the raft and the combined footing) need the total service load, which this page does not ask for: the recommendation reads the ground alone'),
                style: ts(context, size: 10.5, color: t.faint, height: 1.35),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            foundationCaveatIn(arabic: ar),
            style: ts(context, size: 10, color: t.faint, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _reason(BuildContext context, AppTokens t, bool ar, FoundationReason r,
      Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(r.textIn(arabic: ar),
            style: ts(context, size: 12, color: color, height: 1.4)),
        Text(r.sourceIn(arabic: ar),
            style: ts(context, size: 9.5, color: t.faint)),
      ],
    );
  }
}

/// One layer row, as the fields hold it.
class _LayerRow {
  _LayerRow({
    double? from,
    double? to,
    this.kind,
    double? qAll,
    double? cu,
    double? phi,
    double? gamma,
    int? spt,
    String description = '',
  })  : from = TextEditingController(text: fieldText(from)),
        description = TextEditingController(text: description),
        to = TextEditingController(text: fieldText(to)),
        qAll = TextEditingController(text: fieldText(qAll)),
        cu = TextEditingController(text: fieldText(cu)),
        phi = TextEditingController(text: fieldText(phi)),
        gamma = TextEditingController(text: fieldText(gamma)),
        spt = TextEditingController(text: spt == null ? '' : '$spt');

  final TextEditingController from, to, qAll, cu, phi, gamma, spt, description;
  SoilKind? kind;

  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      from,
      to,
      qAll,
      cu,
      phi,
      gamma,
      spt,
      description,
    ]) {
      c.dispose();
    }
  }
}

/// One test pile, as the fields hold it.
class _PileRow {
  _PileRow({this.type, double? diameterMm, double? lengthM})
      : diameter = TextEditingController(text: fieldText(diameterMm)),
        length = TextEditingController(text: fieldText(lengthM));

  final TextEditingController diameter, length;
  PileType? type;

  void dispose() {
    diameter.dispose();
    length.dispose();
  }
}
