// The wind page: the chapter from the basic speed to the pressure on each face.
//
// The engine has computed chapter 7 since it was written and no page asked it:
// `windFor` was reachable from a test and from nowhere else, so the project
// stored a `wind/input` blob that no screen ever wrote and the app had no place
// to enter a wind speed at all.
//
// This page is the inputs in the chapter's own order, the chain with the page
// each number was read from, the refusals where a number is not computed, and
// the elevation the pressures act on. Nothing here computes: every number is
// the engine's, and a field left empty is a refusal with a name, never a zero.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/sheet_field.dart';
import '../../design/sheet_value.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/wind/wind_engine.dart';
import '../../engine/input/site/site_gate.dart';
import '../../engine/input/project/climate_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/wind_project.dart';
import '../../engine/input/tools/number_input.dart';
import '../../engine/input/tools/wind_tables.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/check_row.dart';
import '../../widgets/section_card.dart';
import '../../widgets/site_gate_card.dart';

/// One refusal, in the reader's language.
///
/// The engine carries the refusal's code and its English sentences, and an
/// engine that printed a sentence in one language would be an engine the other
/// language cannot use - the rule `engine_language_guard` holds. So the code is
/// the key: the sentence below is the dictionary's, and a code the dictionary
/// does not hold prints the code rather than a sentence nobody wrote.
const Map<String, String> _refusalSentence = <String, String>{
  'WIND_ROUTE_NOT_SET':
      'the design method is not chosen, so nothing below it is computed',
  'WIND_ROUTE_SPECIAL_STRUCTURE':
      'the special route of 7-1-4 reads the hourly mean wind speed at the '
          'nearest weather station, which this page does not offer',
  'WIND_SPEED_NOT_SET':
      'the basic wind speed is not entered: table (7-1) prints V against a site',
  'WIND_TERRAIN_NOT_SET':
      'the ground topography is not entered: table (7-2) reads C_t from it',
  'WIND_EXPOSURE_NOT_SET':
      'the exposure is not entered: table (7-3) reads k from it',
  'WIND_HEIGHT_NOT_SET': 'the building height is not entered',
  'WIND_DIMENSIONS_NOT_SET': 'the plan dimensions are not entered',
  'WIND_DIRECTION_NOT_SET': 'the wind direction is not entered',
  'WIND_OPENINGS_NOT_SET':
      'where most of the openings are is not entered, so C_i has no row',
  'WIND_ROOF_NOT_SET': 'the roof shape is not entered',
  'WIND_ROOF_SLOPE_NOT_SET': 'the roof slope is not entered',
  'WIND_BAY_CASE_NOT_SET':
      'which of the three several-bay cases the roof is is not entered',
  'WIND_INTERNAL_HEIGHT_NOT_SET':
      'the height the internal k is read at is not entered',
  'WIND_CS_NOT_ENTERED':
      'C_s is not entered, and the annex equation that would compute it is not '
          'implemented: its spectrum is printed with an exponent this app '
          'cannot defend',
  'CS_NOT_POSITIVE': 'C_s is zero or less, which would delete the wind',
  'K_ABOVE_TABLE':
      'the height is above the 240 m table (7-3) stops at',
  'K_INTERNAL_ABOVE_TABLE':
      'the internal height is above the 240 m table (7-3) stops at',
  'CI_CASE_NOT_IN_TABLE':
      'table (7-5) has no row for this opening case on a several-bay roof',
};

/// The wind page of the open project.
class WindScreen extends StatefulWidget {
  const WindScreen({super.key, this.project, this.save, this.initial});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  /// Given in a test, so a render can be a stated building.
  final WindPage? initial;

  @override
  State<WindScreen> createState() => _WindScreenState();
}

class _WindScreenState extends State<WindScreen> {
  final TextEditingController _height = TextEditingController();
  final TextEditingController _length = TextEditingController();
  final TextEditingController _width = TextEditingController();
  final TextEditingController _slope = TextEditingController();
  final TextEditingController _cs = TextEditingController();
  final TextEditingController _internal = TextEditingController();

  WindRoute? _route;
  WindSite? _site;

  /// A speed the engineer typed on the site page, m/s. It governs where it is
  /// given, and the row under the site says so - a typed number and a printed
  /// one are two different claims about the same site.
  double? _vTyped;
  WindTerrain? _terrain;
  WindExposure? _exposure;
  WindDirection? _direction;
  WindBuildingKind? _kind;
  WindRoofBays? _bays;
  RoofAccess? _access;
  RoofRigidity? _rigidity;
  WindOpenings? _openings;
  WindStructureMaterial? _material;
  bool _separated = false;
  bool _lattice = false;
  /// A page handed its inputs by the caller is already loaded: the
  /// project must not overwrite what the caller gave it.
  bool _appliedInitial = false;

  /// The project this page last read its fields from: the identity, not a
  /// flag, so a page opened before the project exists loads when it arrives.
  Project? _loadedFor;

  @override
  void initState() {
    super.initState();
    final WindPage? page = widget.initial;
    if (page != null) {
      _apply(page);
      _appliedInitial = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_appliedInitial) return;
    final Project? p0 = widget.project ?? context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    final WindPage? saved = decodeWindPage(p.value<String>(kWindModule, kWindInputKey));
    if (saved != null) _apply(saved);
    // The site page is the one record of the place. This page reads it rather
    // than asking the same question twice: the site it opens on is the site
    // the seismic page and the report are reading.
    final ClimateInput? climate = decodeClimateInput(
      p.value<String>(kClimateModule, kClimateInputKey),
    );
    if (climate != null) {
      if (_site == null) {
        for (final WindSite s in WindSite.values) {
          if (s.name == climate.windSite) _site = s;
        }
      }
      _vTyped ??= climate.vManual;
    }
  }

  /// The page the project holds, put back into the fields. A number the project
  /// does not hold stays empty: an empty field is an input nobody entered, and a
  /// field pre-filled with a plausible value is a design nobody asked for.
  void _apply(WindPage page) {
    final WindInputs i = page.inputs;
    _route = i.route;
    _site = i.site;
    _terrain = i.terrain;
    _exposure = i.exposure;
    _direction = i.direction;
    _kind = i.buildingKind;
    _bays = i.roofBays;
    _access = i.roofAccess;
    _rigidity = i.roofRigidity;
    _openings = i.openings;
    _material = i.material;
    _separated = i.separatedStoreys;
    _lattice = i.latticeTower;
    _height.text = fieldText(i.heightM);
    _length.text = fieldText(i.lengthM);
    _width.text = fieldText(i.widthM);
    _slope.text = fieldText(i.roofSlopeDeg);
    _cs.text = fieldText(i.csEntered);
    _internal.text = fieldText(i.internalHeightM);
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _height,
      _length,
      _width,
      _slope,
      _cs,
      _internal,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _n(TextEditingController c) {
    final String raw = c.text.trim();
    if (raw.isEmpty) return null;
    return parseNumber(raw);
  }

  /// The levels the building's own storeys give: one per storey, the ground at
  /// zero. The wind is shared out on these, so a building whose storeys are not
  /// entered gets no distribution and the page says which input it is waiting
  /// for. A second copy of the heights on this page would be a second building.
  List<double> get _storeyLevels {
    final BuildingModel? model = context.app.model;
    if (model == null) return const <double>[];
    final out = <double>[0];
    var z = 0.0;
    for (final double h in model.heightsM) {
      if (h <= 0) return const <double>[];
      z += h;
      out.add(z);
    }
    return out;
  }

  WindInputs get _inputs => WindInputs(
    route: _route,
    site: _site,
    vTyped: _vTyped,
    terrain: _terrain,
    exposure: _exposure,
    heightM: _n(_height),
    lengthM: _n(_length),
    widthM: _n(_width),
    direction: _direction,
    buildingKind: _kind,
    roofSlopeDeg: _n(_slope),
    roofAccess: _access,
    roofRigidity: _rigidity,
    roofBays: _bays,
    openings: _openings,
    csEntered: _n(_cs),
    material: _material,
    separatedStoreys: _separated,
    latticeTower: _lattice,
    internalHeightM: _n(_internal),
    storeyLevelsM: _storeyLevels,
  );

  WindPage get _page => WindPage(inputs: _inputs);

  /// The typed speed has one home, the site record. This page writes it there
  /// and keeps no copy, so the number the engine runs on is the number this
  /// page shows.
  void _writeTypedSpeed(double? v) {
    final AppState app = context.app;
    final Project? p = widget.project ?? app.project;
    if (p == null) return;
    final ClimateInput? c = decodeClimateInput(
      p.value<String>(kClimateModule, kClimateInputKey),
    );
    if (c == null) return;
    app.writeValue(
      kClimateModule,
      kClimateInputKey,
      encodeClimateInput(c.withVManual(v)),
    );
  }

  /// Writes the page into the project and saves it, so what the screen shows
  /// after a keystroke is what the phone holds. The project's other pages hear
  /// the write through the app's revision.
  void _changed() {
    setState(() {});
    final AppState app = context.app;
    app.writeValue(kWindModule, kWindInputKey, encodeWindPage(_page));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The place first: without it there is no speed to design with, and a page
    // that designed anyway would answer for a building nobody located.
    final SiteGate gate = siteGateOf(widget.project ?? context.app.project);
    if (!gate.isOpen) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SiteGateCard(gate: gate, page: tr('WIND')),
        ],
      );
    }
    final WindResult result = windFor(_inputs);
    final WindPath? path = result.path;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('WIND'),
          subtitle: tr('ECP 201, 2012 edition, chapter 7: from the basic wind speed to the pressure on each face'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _answerStrip(context, t, path),
              const SizedBox(height: 12),
              _choice<WindRoute>(
                context,
                tr('The design method, 7-1-4'),
                WindRoute.values,
                _route,
                (WindRoute v) => _route = v,
                (WindRoute v) => v == WindRoute.ordinary
                    ? tr('An ordinary building')
                    : tr('A structure on the special route'),
              ),
              const SizedBox(height: 10),
              _siteRow(context, t),
              const SizedBox(height: 10),
              _choice<WindExposure>(
                context,
                tr('The exposure, table (7-3)'),
                WindExposure.values,
                _exposure,
                (WindExposure v) => _exposure = v,
                (WindExposure v) => switch (v) {
                  WindExposure.a => tr('A, open and exposed'),
                  WindExposure.b => tr('B, villages and small-town suburbs'),
                  WindExposure.c => tr('C, the centres of large cities'),
                },
              ),
              const SizedBox(height: 10),
              _choice<WindTerrain>(
                context,
                tr('The ground, table (7-2)'),
                WindTerrain.values,
                _terrain,
                (WindTerrain v) => _terrain = v,
                (WindTerrain v) => switch (v) {
                  WindTerrain.flat => tr('Flat, slope not over 5 percent'),
                  WindTerrain.slope5to10 => tr('Uneven, 5 to 10 percent'),
                  WindTerrain.slope10to15 => tr('Uneven, 10 to 15 percent'),
                  WindTerrain.slope15to20 => tr('Uneven, 15 to 20 percent'),
                  WindTerrain.slopeAbove20 => tr('Uneven, over 20 percent'),
                  WindTerrain.foothills => tr('Foothills of mountains and plateaus'),
                  WindTerrain.peaks => tr('Mountain peaks and the tops of cliffs'),
                },
              ),
              const SizedBox(height: 6),
              SheetField(
                label: tr('The building height'),
                unit: 'm',
                hint: tr('not recorded'),
                controller: _height,
                onChanged: (String _) => _changed(),
              ),
              SheetField(
                label: tr('The plan length'),
                unit: 'm',
                hint: tr('not recorded'),
                controller: _length,
                onChanged: (String _) => _changed(),
              ),
              SheetField(
                label: tr('The plan width'),
                unit: 'm',
                hint: tr('not recorded'),
                controller: _width,
                onChanged: (String _) => _changed(),
              ),
              const SizedBox(height: 6),
              _choice<WindDirection>(
                context,
                tr('Which face the wind strikes'),
                WindDirection.values,
                _direction,
                (WindDirection v) => _direction = v,
                (WindDirection v) => v == WindDirection.onLongFace
                    ? tr('The long face')
                    : tr('The short face'),
              ),
              const SizedBox(height: 10),
              _choice<WindBuildingKind>(
                context,
                tr('The roof shape, figure (7-2a)'),
                WindBuildingKind.values,
                _kind,
                (WindBuildingKind v) => _kind = v,
                (WindBuildingKind v) => switch (v) {
                  WindBuildingKind.rectangular => tr('Walls and a flat roof'),
                  WindBuildingKind.pitchedRoof => tr('Pitched on both sides'),
                  WindBuildingKind.singleSlopeUp => tr('Rising away from the wind'),
                  WindBuildingKind.singleSlopeDown => tr('Falling away from the wind'),
                  WindBuildingKind.multiBayRoof => tr('One roof over several bays'),
                },
              ),
              if (_kind == WindBuildingKind.multiBayRoof) ...<Widget>[
                const SizedBox(height: 8),
                _choice<WindRoofBays>(
                  context,
                  tr('Which several-bay case, figure (7-6)'),
                  WindRoofBays.values,
                  _bays,
                  (WindRoofBays v) => _bays = v,
                  (WindRoofBays v) => switch (v) {
                    WindRoofBays.bothSlopes => tr('Pitched on both sides'),
                    WindRoofBays.up => tr('Rising with the wind'),
                    WindRoofBays.down => tr('Falling with the wind'),
                  },
                ),
              ],
              if (_kind != null && _kind != WindBuildingKind.rectangular)
                SheetField(
                  label: tr('The roof slope'),
                  unit: 'deg',
                  hint: tr('not recorded'),
                  controller: _slope,
                  onChanged: (String _) => _changed(),
                ),
              // The two beside the slope: table (4-1)'s roof row is chosen by
              // the slope and these, and the row changes with each of them.
              // They sit on this page because it is where the slope is asked.
              const SizedBox(height: 6),
              _choice<RoofAccess>(
                context,
                tr('The roof can be walked on?'),
                const <RoofAccess>[RoofAccess.accessible, RoofAccess.unreachable],
                _access,
                (RoofAccess v) {
                  _access = v;
                  _changed();
                },
                (RoofAccess v) => v == RoofAccess.accessible
                    ? tr('walked on')
                    : tr('not walked on'),
              ),
              const SizedBox(height: 6),
              _choice<RoofRigidity>(
                context,
                tr('The roof is rigid?'),
                const <RoofRigidity>[RoofRigidity.rigid, RoofRigidity.flexible],
                _rigidity,
                (RoofRigidity v) {
                  _rigidity = v;
                  _changed();
                },
                (RoofRigidity v) =>
                    v == RoofRigidity.rigid ? tr('rigid') : tr('flexible'),
              ),
              const SizedBox(height: 6),
              _choice<WindOpenings>(
                context,
                tr('Where most of the openings are, table (7-4)'),
                WindOpenings.values,
                _openings,
                (WindOpenings v) => _openings = v,
                (WindOpenings v) => switch (v) {
                  WindOpenings.windward => tr('On the windward face'),
                  WindOpenings.leeward => tr('On the leeward face'),
                  WindOpenings.sides => tr('On the two faces parallel to the wind'),
                  WindOpenings.allFour => tr('Spread over all four faces'),
                  WindOpenings.windwardAndLeeward => tr('On the windward and leeward faces'),
                },
              ),
              const SizedBox(height: 6),
              SheetField(
                label: tr('C_s, the structure coefficient, annex 7-A'),
                hint: tr('not recorded'),
                controller: _cs,
                source: tr('the annex prints 1.00 for three classes of building; it is entered, not assumed'),
                onChanged: (String _) => _changed(),
              ),
              const SizedBox(height: 6),
              _choice<WindStructureMaterial>(
                context,
                tr('The material, for the annex'),
                WindStructureMaterial.values,
                _material,
                (WindStructureMaterial v) => _material = v,
                (WindStructureMaterial v) => switch (v) {
                  WindStructureMaterial.steel => tr('Steel'),
                  WindStructureMaterial.composite => tr('Composite'),
                  WindStructureMaterial.concrete => tr('Concrete'),
                },
              ),
              const SizedBox(height: 6),
              SheetField(
                label: tr('The height the internal pressure is read at, 7-5-5'),
                unit: 'm',
                hint: tr('not recorded'),
                controller: _internal,
                source: tr('entered directly; the storey mean and the openings mean are the chapter\'s other two routes'),
                onChanged: (String _) => _changed(),
              ),
              _switchRow(
                context,
                tr('The storeys are separated, 7-5-5-a'),
                _separated,
                (bool v) => _separated = v,
              ),
              _switchRow(
                context,
                tr('A lattice tower, annex 7-A case 2'),
                _lattice,
                (bool v) => _lattice = v,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE CHAIN'),
          subtitle: path == null
              ? tr('not computed')
              : tr('every number with the page it was read from'),
          child: path == null ? _waiting(context, t, result) : _chain(context, t, path),
        ),
        if (path != null) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('THE FACES'),
            subtitle: tr('the outside pressure, the inside one, and the net the face is designed for'),
            child: _faces(context, t, path),
          ),
        ],
        if (path != null) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('WIND ON THE STOREYS'),
            subtitle: tr('the total shared out by the coefficient at each level'),
            child: _storeyForces(context, t, path),
          ),
        ],
        if (result.refusals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('NOT COMPUTED'),
            trailing: Text('${result.refusals.length}'),
            child: _refusals(context, result),
          ),
        ],
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE ELEVATION'),
          subtitle: tr('the face the wind strikes, and the one it leaves'),
          child: _elevation(context, t, path),
        ),
        if (path != null && path.notes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('NOTES'),
            trailing: Text('${path.notes.length}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final String n in path.notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(tr(n), style: ts(context, size: 11.5, color: t.muted)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// The four numbers the page exists for, in one strip: the speed, the
  /// velocity pressure, the exposure coefficient and the total force.
  ///
  /// A cell with no number prints a dash and not a zero: q = 0.00 beside a
  /// seismic shear is a comparison somebody reads as a computed one.
  Widget _answerStrip(BuildContext context, AppTokens t, WindPath? path) {
    Widget cell(String label, String symbol, String? value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: ts(context, size: 10.5, color: t.muted)),
          const SizedBox(height: 2),
          Text(
            value == null ? '—' : sym(value),
            style: ts(
              context,
              size: 15,
              weight: FontWeight.w600,
              color: value == null ? t.amber : t.text,
            ),
          ),
          Text(symbol, style: ts(context, size: 10, color: t.faint)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            cell(
              tr('The basic wind speed'),
              'V, m/s',
              path?.vMps.toStringAsFixed(0),
            ),
            cell(
              tr('The velocity pressure'),
              'q, kN/m2',
              path?.qKnm2.toStringAsFixed(2),
            ),
            cell(
              tr('The exposure coefficient'),
              'k',
              path?.kExternal.toStringAsFixed(2),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            cell(
              tr('The total force'),
              'F, kN',
              path?.totalForceKn.toStringAsFixed(1),
            ),
            cell(
              tr('The exposed area'),
              'A, m2',
              path?.exposedAreaM2.toStringAsFixed(1),
            ),
            cell(
              tr('The structure coefficient'),
              'C_s',
              path?.cs.toStringAsFixed(2),
            ),
          ],
        ),
      ],
    );
  }

  /// The site, and the speed table (7-1) prints against it.
  ///
  /// The speed is not a field: V is the table's number for the site the
  /// engineer picks, and the chapter gives a location the table does not list
  /// the value of the nearest site it does (7-4-2). A typed speed would be a
  /// second source for one number, and the engine has no field for one.
  Widget _siteRow(BuildContext context, AppTokens t) {
    final WindSite? site = _site;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          tr('The site, table (7-1)'),
          style: ts(context, size: 12.5, weight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Expanded(
              child: DropdownButton<WindSite>(
                value: site,
                isExpanded: true,
                hint: Text(tr('not stated'), style: ts(context, size: 12, color: t.amber)),
                items: <DropdownMenuItem<WindSite>>[
                  for (final WindSite s in WindSite.values)
                    DropdownMenuItem<WindSite>(
                      value: s,
                      child: Text(
                        '${s.labelIn(isArabic)} · ${ltrIsolate('${s.speedMps.toStringAsFixed(0)} m/s')}',
                        style: ts(context, size: 12.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (WindSite? s) {
                  _site = s;
                  // Picking a row is the engineer choosing the table's speed;
                  // a number he typed earlier is a different claim and stops
                  // governing the moment he picks the row himself. Clearing it
                  // here is a write to the site record, not a screen state: the
                  // engine reads that record, and a field left holding the old
                  // speed would keep governing a design this page no longer
                  // says it governs.
                  _vTyped = null;
                  _writeTypedSpeed(null);
                  _changed();
                },
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            _vTyped == null
                ? tr(
                    _site == null
                        ? 'no speed is written: pick the row the table prints for the site, and that is the speed the design uses'
                        : 'no speed is written: the design uses the ${_site!.speedMps.toStringAsFixed(0)} m/s table (7-1) prints for that site; a location the table does not list reads the nearest one it does, 7-4-2',
                  )
                : tr('the speed is typed by you on the site page, not the table\'s: it is kept in the site record, and the site row above is the place it was typed for'),
            style: ts(context, size: 10.5,
                color: _vTyped == null ? t.faint : t.amber),
          ),
        ),
      ],
    );
  }

  /// A set of choices, with the one picked marked. The pick is written to the
  /// project in the same keystroke: a choice that lives only on the screen is a
  /// choice the project cannot print.
  Widget _choice<T>(
    BuildContext context,
    String label,
    List<T> values,
    T? chosen,
    void Function(T) onPick,
    String Function(T) name,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(label, style: ts(context, size: 12.5, weight: FontWeight.w600)),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (final T v in values)
            ChoiceChip(
              label: Text(name(v), style: ts(context, size: 11.5)),
              selected: chosen == v,
              onSelected: (_) {
                onPick(v);
                _changed();
              },
            ),
        ],
      ),
    ],
  );

  Widget _switchRow(
    BuildContext context,
    String label,
    bool value,
    void Function(bool) onChanged,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: <Widget>[
        Expanded(child: Text(label, style: ts(context, size: 12.5))),
        Switch(
          value: value,
          onChanged: (bool v) {
            onChanged(v);
            _changed();
          },
        ),
      ],
    ),
  );

  /// What the page is still missing, named, before any number exists.
  Widget _waiting(BuildContext context, AppTokens t, WindResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          tr('nothing is computed until these are entered'),
          style: ts(context, size: 12, color: t.muted),
        ),
        const SizedBox(height: 6),
        for (final WindRefusal r in result.refusals)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              '· ${tr(_refusalSentence[r.code] ?? r.code)}',
              style: ts(context, size: 11.5, color: t.amber),
            ),
          ),
      ],
    );
  }

  /// The chain: V, C_t, C_s, q, k, the area and the total force, each with the
  /// table, the equation and the page it came from.
  Widget _chain(BuildContext context, AppTokens t, WindPath path) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SheetValue(
          label: tr('The basic wind speed'),
          value: path.vMps.toStringAsFixed(0),
          unit: 'm/s',
          source: ltrIsolate(path.vReading.source),
        ),
        SheetValue(
          label: tr('The ground topography coefficient'),
          value: path.ct.toStringAsFixed(2),
          unit: '',
          source: ltrIsolate(path.ctReading.source),
        ),
        SheetValue(
          label: tr('The structure coefficient'),
          value: path.cs.toStringAsFixed(2),
          unit: '',
          // The annex floor is the screen's sentence and not the engine's: an
          // engine that printed it would print it in one language only.
          source: (_inputs.csEntered ?? 0) < 1.0 - 1e-9
              ? tr('entered below 1.00, and the annex floor raises it to 1.00')
              : tr('entered by the engineer; the annex equation is not implemented here'),
        ),
        SheetValue(
          label: tr('The velocity pressure'),
          value: path.qKnm2.toStringAsFixed(3),
          unit: 'kN/m2',
          source: tr('Eq. (7-4), p. 7-85: q = 0.5 x 1.25 x V^2 x C_t x C_s'),
        ),
        SheetValue(
          label: tr('The exposure coefficient at the height'),
          value: path.kExternal.toStringAsFixed(2),
          unit: '',
          source: ltrIsolate(path.kExternalReading.source),
        ),
        SheetValue(
          label: tr('The exposure coefficient for the internal pressure'),
          value: path.kInternal.toStringAsFixed(2),
          unit: '',
          source: '${ltrIsolate(path.kInternalReading.source)} · ${tr('entered directly on this page')}',
        ),
        SheetValue(
          label: tr('The area the wind acts on'),
          value: path.exposedAreaM2.toStringAsFixed(1),
          unit: 'm2',
          source: tr('the width across the wind times the height'),
        ),
        SheetValue(
          label: tr('The total force on the building'),
          value: path.totalForceKn.toStringAsFixed(1),
          unit: 'kN',
          source: path.cfNote,
        ),
      ],
    );
  }

  /// Every face the chapter gives, with the outside coefficient, the inside
  /// one, and the net the face is designed for.
  Widget _faces(BuildContext context, AppTokens t, WindPath path) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final SurfacePressure s in path.surfaces)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CheckRow(
              name: _surfaceName(s.surface),
              value: '${sym(s.governingNet.toStringAsFixed(2))} kN/m2',
              verdict: s.governingNet >= 0 ? tr('into the face') : tr('away from the face'),
              verdictColor: s.governingNet >= 0 ? t.blue : t.rose,
              note: trf('C_e {0} · C_i {1} · {2}', <String>[
                ltrIsolate(s.ceValues.map((TableReading r) => r.text).join(' / ')),
                ltrIsolate(
                  s.ciValues.map((double v) => v.toStringAsFixed(2)).join(' / '),
                ),
                tr(s.note),
              ]),
            ),
          ),
      ],
    );
  }

  /// The force each storey carries.
  ///
  /// The chapter reads k at the height of the point (7-5-4), so a storey's
  /// share is its mean height's k times its own height, and the shares are
  /// normalised to the total on the building. A frame takes these as the nodal
  /// loads it is solved with, which is what makes the wind a load and not a
  /// number on a page.
  Widget _storeyForces(BuildContext context, AppTokens t, WindPath path) {
    if (path.storeyForcesKN.isEmpty) {
      return Text(
        tr('not computed: the storey heights are not in the model'),
        style: ts(context, size: 12, color: t.amber),
      );
    }
    final WindExposure? exposure = _inputs.exposure;
    var sum = 0.0;
    for (final double f in path.storeyForcesKN) {
      sum += f;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < path.storeyForcesKN.length; i++)
          SheetValue(
            label: trf('Storey at {0} m', <String>[
              path.storeyLevelsM[i].toStringAsFixed(2),
            ]),
            value: path.storeyForcesKN[i].toStringAsFixed(1),
            unit: 'kN',
            source: exposure == null
                ? ''
                : ltrIsolate(
                    kAt(zM: path.storeyLevelsM[i], exposure: exposure)?.source ??
                        '',
                  ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            trf('the sum is {0} kN, the total on the building', <String>[
              sum.toStringAsFixed(1),
            ]),
            style: ts(context, size: 11.5, color: t.muted),
          ),
        ),
      ],
    );
  }

  String _surfaceName(WindSurface s) => switch (s) {
    WindSurface.windward => tr('The windward face'),
    WindSurface.leeward => tr('The leeward face'),
    WindSurface.side => tr('The side faces'),
    WindSurface.roof => tr('The roof'),
    WindSurface.roofRest => tr('The roof, the bays after the first'),
  };

  /// Every refusal the engine returned, with the code it carries and the input
  /// it is about. A refusal is printed as a refusal: there is no number beside
  /// it to soften it.
  Widget _refusals(BuildContext context, WindResult result) {
    final AppTokens t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final WindRefusal r in result.refusals)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CheckRow(
              // The sentence, not the engine's code: a code is a name a test
              // asserts on, and `WIND_ROUTE_NOT_SET` broken over two lines is
              // not a sentence an engineer reads. The clause and the page are
              // the address he looks the question up at.
              name: tr(_refusalSentence[r.code] ?? r.code),
              value: <String>[
                if (r.clause.isNotEmpty) 'cl. ${r.clause}',
                if (r.page.isNotEmpty) 'p. ${r.page}',
              ].join(' · '),
              verdict: tr('not computed'),
              verdictColor: t.amber,
            ),
          ),
      ],
    );
  }

  /// The elevation the pressures act on: the building, the wind, and the two
  /// faces it strikes and leaves.
  Widget _elevation(BuildContext context, AppTokens t, WindPath? path) {
    final WindInputs i = _inputs;
    final double? width = i.acrossWindM;
    final double? height = i.heightM;
    final SurfacePressure? ward = path?.surface(WindSurface.windward);
    final SurfacePressure? lee = path?.surface(WindSurface.leeward);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 200,
          child: CustomPaint(
            painter: _WindElevationPainter(
              widthM: width,
              heightM: height,
              windwardKNm2: ward?.governingNet,
              leewardKNm2: lee?.governingNet,
              ground: t.faint,
              building: t.surfaceAlt,
              edge: t.borderStrong,
              wind: t.cyan,
              ward: t.blue,
              lee: t.rose,
              textStyle: ts(context, size: 10, color: t.muted),
              windLabel: tr('wind'),
              wardLabel: tr('windward'),
              leeLabel: tr('leeward'),
              notComputed: tr('not computed'),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          width == null || height == null
              ? tr('the drawing needs the height and the width across the wind')
              : trf('H {0} m · B {1} m across the wind', <String>[
                  height.toStringAsFixed(2),
                  width.toStringAsFixed(2),
                ]),
          textAlign: TextAlign.center,
          style: ts(context, size: 10.5, color: t.faint),
        ),
      ],
    );
  }
}

/// The building in elevation, with the wind on it.
///
/// It draws the two dimensions the force is made of - the width across the wind
/// and the height - and an arrow on each face whose length is the pressure the
/// engine computed there. No number, no arrow: a drawing with a plausible arrow
/// and no pressure behind it is a picture of a design that did not run.
class _WindElevationPainter extends CustomPainter {
  _WindElevationPainter({
    required this.widthM,
    required this.heightM,
    required this.windwardKNm2,
    required this.leewardKNm2,
    required this.ground,
    required this.building,
    required this.edge,
    required this.wind,
    required this.ward,
    required this.lee,
    required this.textStyle,
    required this.windLabel,
    required this.wardLabel,
    required this.leeLabel,
    required this.notComputed,
  });

  final double? widthM;
  final double? heightM;
  final double? windwardKNm2;
  final double? leewardKNm2;
  final Color ground;
  final Color building;
  final Color edge;
  final Color wind;
  final Color ward;
  final Color lee;
  final TextStyle textStyle;
  final String windLabel;
  final String wardLabel;
  final String leeLabel;
  final String notComputed;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = edge;
    final Paint fill = Paint()..color = building;
    final Paint arrow = Paint()..color = wind;

    // The ground, and the box the building stands in.
    final double groundY = size.height - 22;
    canvas.drawLine(
      Offset(0, groundY),
      Offset(size.width, groundY),
      Paint()
        ..color = ground
        ..strokeWidth = 1,
    );

    final double left = size.width * 0.34;
    final double right = size.width * 0.66;
    final double top = 16;
    final Rect box = Rect.fromLTRB(left, top, right, groundY);
    canvas.drawRect(box, fill);
    canvas.drawRect(box, stroke);

    // The wind: three arrows on the windward face, one on the leeward face.
    for (int k = 0; k < 3; k++) {
      final double y = top + (groundY - top) * (0.25 + 0.25 * k);
      _arrow(canvas, Offset(6, y), Offset(left - 4, y), arrow);
    }
    _text(canvas, windLabel, Offset(6, groundY - 16), wind);

    final double? w = windwardKNm2;
    final double? l = leewardKNm2;
    if (w != null) {
      final double len = _length(w);
      _arrow(canvas, Offset(left, top + 22), Offset(left - len, top + 22), Paint()..color = ward);
      _text(canvas, '${w.toStringAsFixed(2)} kN/m2', Offset(4, top + 30), ward);
      // The label sits under the box's top edge, on the wall it names, so it
      // reads as that face's label and not as the building's.
      _text(canvas, wardLabel, Offset(left + 4, top + 2), ward);
    }
    if (l != null) {
      final double len = _length(l);
      _arrow(canvas, Offset(right, top + 48), Offset(right + len, top + 48), Paint()..color = lee);
      _text(canvas, '${l.toStringAsFixed(2)} kN/m2', Offset(right + 2, top + 56), lee);
      _text(canvas, leeLabel, Offset(right - 52, top + 2), lee);
    }
    if (w == null && l == null) {
      _text(canvas, notComputed, Offset(left + 4, top + 10), ground);
    }

    // The two dimensions the force is made of.
    _dimension(canvas, Offset(right + 6, top), Offset(right + 6, groundY), ground);
    _text(
      canvas,
      heightM == null ? '' : 'H ${heightM!.toStringAsFixed(2)} m',
      Offset(right + 10, groundY - 34),
      ground,
    );
    _dimension(canvas, Offset(left, groundY + 10), Offset(right, groundY + 10), ground);
    _text(
      canvas,
      widthM == null ? '' : 'B ${widthM!.toStringAsFixed(2)} m',
      Offset(left, groundY + 14),
      ground,
    );
  }

  /// An arrow whose length says how big the pressure is, capped so the drawing
  /// keeps its proportions: 2.00 kN/m2 is the longest an arrow is drawn.
  double _length(double p) => (p.abs() / 2.0).clamp(0.15, 1.0) * 46;

  void _arrow(Canvas canvas, Offset from, Offset to, Paint paint) {
    final Paint p = Paint()
      ..color = paint.color
      ..strokeWidth = 1.4;
    canvas.drawLine(from, to, p);
    final double angle = (to - from).direction;
    const double head = 5;
    final Path path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(
        to.dx - head * math.cos(angle - 0.45),
        to.dy - head * math.sin(angle - 0.45),
      )
      ..lineTo(
        to.dx - head * math.cos(angle + 0.45),
        to.dy - head * math.sin(angle + 0.45),
      )
      ..close();
    canvas.drawPath(path, Paint()..color = paint.color);
  }

  void _dimension(Canvas canvas, Offset a, Offset b, Color color) {
    final Paint p = Paint()
      ..color = color
      ..strokeWidth = 0.8;
    canvas.drawLine(a, b, p);
    final bool vertical = (a.dx - b.dx).abs() < 0.5;
    canvas.drawLine(
      a.translate(vertical ? -3 : 0, vertical ? 0 : -3),
      a.translate(vertical ? 3 : 0, vertical ? 0 : 3),
      p,
    );
    canvas.drawLine(
      b.translate(vertical ? -3 : 0, vertical ? 0 : -3),
      b.translate(vertical ? 3 : 0, vertical ? 0 : 3),
      p,
    );
  }

  void _text(Canvas canvas, String text, Offset at, Color color) {
    if (text.isEmpty) return;
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: textStyle.copyWith(color: color)),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 110);
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_WindElevationPainter old) =>
      old.widthM != widthM ||
      old.heightM != heightM ||
      old.windwardKNm2 != windwardKNm2 ||
      old.leewardKNm2 != leewardKNm2;
}
