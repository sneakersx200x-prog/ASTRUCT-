// The site: one place, and the three numbers the code reads from it.
//
// The wind page asked for a site out of table (7-1) and the seismic page asked
// for a place by name, so the same building had two sites and neither page
// knew what the other had. This page is the one record both read: a row of
// table (8-2-b) p.119, which gives the seismic zone and, through table (8-2-a)
// p.116, a_g; and the row of table (7-1) p.7-86 that gives the basic wind
// speed V - the place's own row where the table prints one, and the nearest
// printed site per clause 7-4-2 where it does not.
//
// The coordinate route is a way of naming the row, not a second source of
// numbers: both routes end in [readingOfPlace] and [resolveSiteFix], and a
// test holds that the same place gives the same V, zone and a_g either way.
//
// Nothing here is guessed. A place the tables do not name is refused with the
// distance to the nearest row; a fix whose stated accuracy is worse than the
// limit is refused with that accuracy; the nearest printed wind site is always
// named with its distance, and past the auto distance it is proposed and waits
// for the engineer's approval, which the project records.
import 'package:flutter/material.dart';

import '../../engine/input/project/climate_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/site/place_table.dart';
import '../../engine/input/site/site_resolver.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// Reads the device's coordinate. Given in a test; on the phone it is the
/// platform's own location service, and a refusal is a null.
typedef SiteFixReader = Future<SiteFix?> Function();

class SiteScreen extends StatefulWidget {
  const SiteScreen({super.key, this.project, this.initial, this.readFix});

  final Project? project;

  /// Given in a test, so a render can be a stated site.
  final ClimateInput? initial;

  /// The device's fix. Null means the page runs on the picker alone, which is
  /// how the app works with the location off.
  final SiteFixReader? readFix;

  @override
  State<SiteScreen> createState() => _SiteScreenState();
}

class _SiteScreenState extends State<SiteScreen> {
  final TextEditingController _v = TextEditingController();
  final TextEditingController _ag = TextEditingController();

  CodePlace? _place;
  SiteReading? _reading;
  SiteResolution? _refusal;
  bool _approved = false;
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final ClimateInput? saved =
        widget.initial ??
        decodeClimateInput(
          (widget.project ?? context.app.project)?.value<String>(
            kClimateModule,
            kClimateInputKey,
          ),
        );
    if (saved == null) return;
    final CodePlace? p = codePlaceById(saved.placeId);
    // Restored, not chosen: the fields are set here without setState and
    // without a save. Writing the project from didChangeDependencies marks the
    // tree dirty while it is being built, which the framework refuses - the
    // page threw on open until this line stopped calling the picker's path.
    if (p != null) {
      _place = p;
      _reading = readingOfPlace(p, approved: saved.windApproved ?? false);
      _approved = saved.windApproved ?? false;
    }
    _v.text = saved.vManual?.toStringAsFixed(0) ?? '';
    _ag.text = saved.agManual?.toString() ?? '';
  }

  @override
  void dispose() {
    _v.dispose();
    _ag.dispose();
    super.dispose();
  }

  void _setPlace(CodePlace place, {bool approved = false}) {
    setState(() {
      _place = place;
      _reading = readingOfPlace(place, approved: approved);
      _refusal = null;
      _approved = approved;
    });
    _save();
  }

  double? _typedV() {
    final raw = _v.text.trim();
    if (raw.isEmpty) return null;
    return parseNumber(raw);
  }

  double? _typedAg() {
    final raw = _ag.text.trim();
    if (raw.isEmpty) return null;
    return parseNumber(raw);
  }

  /// Writes the site into the project. The record is the place's id and what
  /// the engineer typed; the numbers themselves are read from the tables again
  /// on the way in, so a table correction reaches an old project.
  void _save() {
    final AppState app = context.app;
    final SiteReading? r = _reading;
    app.writeValue(
      kClimateModule,
      kClimateInputKey,
      encodeClimateInput(
        ClimateInput(
          governorate: r?.place.governorateAr,
          windSite: r?.wind.site.name,
          seismicPlace: r?.place.labelAr,
          vManual: _typedV(),
          agManual: _typedAg(),
          placeId: r?.place.id,
          windNearestKm: r == null || r.wind.isOwnRow ? null : r.wind.km,
          windApproved: r == null ? null : _approved,
          fixLat: r?.fix?.lat,
          fixLon: r?.fix?.lon,
          fixAccuracyM: r?.fix?.accuracyM,
          fixAt: r?.fix?.at.toIso8601String(),
        ),
      ),
    );
  }

  Future<void> _useLocation() async {
    final SiteFixReader? read = widget.readFix;
    if (read == null) return;
    final SiteFix? fix = await read();
    final SiteResolution res = resolveSiteFix(fix);
    setState(() {
      if (res.ok) {
        _reading = res.reading;
        _place = res.reading!.place;
        _refusal = null;
        _approved = false;
      } else {
        _refusal = res;
      }
    });
    if (res.ok) _save();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final SiteReading? r = _reading;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          tr('The site'),
          style: ts(context, size: 20, weight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'ECP 201-2012 · tables (7-1) (7-2) (7-3) (8-2-b)',
          style: ts(context, size: 11, color: t.faint),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The place'),
          subtitle: tr(
            'one row of the table gives the wind speed, the seismic zone and '
            'the design ground acceleration',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _placePicker(context, t),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: widget.readFix == null ? null : _useLocation,
                  icon: const Icon(Icons.my_location, size: 16),
                  label: Text(tr('Use my location'), style: ts(context, size: 12)),
                ),
              ),
              if (_refusal != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _refusal!.refusal == SiteRefusal.accuracyWorseThanLimit
                      ? tr('the fix is not accurate enough to be a site')
                      : tr('the site is not in the tables'),
                  style: ts(context, size: 12, weight: FontWeight.w600, color: t.rose),
                ),
                const SizedBox(height: 2),
                Text(
                  ltrIsolate(_refusal!.refusalDetail),
                  style: ts(context, size: 11, color: t.muted),
                ),
              ],
            ],
          ),
        ),
        if (r != null) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('What the tables read from this site'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The three are readings, so they are drawn the same way: a
                // value, its unit, and the page it was read on. A field for
                // one of them and a printed number for another would say that
                // one was entered and the others computed, which is not what
                // happened - all three are the tables'.
                Row(
                  children: <Widget>[
                    _cell(context, t, tr('The basic wind speed'), 'V, m/s',
                        _typedV() ?? r.vMps, _typedV() != null),
                    _cell(context, t, tr('The seismic zone'), '', null,
                        false, zone: r.zone),
                    _cell(context, t, tr('The design ground acceleration'),
                        'a_g, g', _typedAg() ?? r.agG, _typedAg() != null),
                  ],
                ),
                const SizedBox(height: 10),
                _source(context, t, r.vSource, typed: _typedV() != null,
                    tableValue: r.vMps, unit: 'm/s'),
                const SizedBox(height: 4),
                _source(context, t, r.zoneSourceFor(isArabic)),
                const SizedBox(height: 4),
                _source(context, t, r.agSource, typed: _typedAg() != null,
                    tableValue: r.agG, unit: 'g'),
                const SizedBox(height: 12),
                Text(
                  tr('Your own numbers, if you have them'),
                  style: ts(context, size: 12, weight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    _override(context, t, _v, 'V, m/s'),
                    const SizedBox(width: 12),
                    _override(context, t, _ag, 'a_g, g'),
                  ],
                ),
                if (r.place.wholeGovernorate) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'the zone is the governorate row: its coordinate is the '
                      'governorate capital, not the project site',
                    ),
                    style: ts(context, size: 11, color: t.amber),
                  ),
                ],
                if (r.windWaitsForApproval) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'the nearest printed wind site is farther than the auto '
                      'distance, so this reading waits for your approval',
                    ),
                    style: ts(context, size: 11, color: t.amber),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    onPressed: () => _setPlace(r.place, approved: true),
                    child: Text(tr('I approve this printed site'), style: ts(context, size: 12)),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  tr(
                    'coordinates: GeoNames, CC BY 4.0, downloaded 30 December 2026',
                  ),
                  style: ts(context, size: 10, color: t.faint),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _placePicker(BuildContext context, AppTokens t) {
    final List<String> governorates = <String>[
      for (final p in kCodePlaces)
        if (!governoratesContains(p)) p.governorateAr,
    ];
    final String? gov = _place?.governorateAr;
    final List<CodePlace> cities = <CodePlace>[
      for (final p in kCodePlaces)
        if (p.governorateAr == gov) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr('The governorate'), style: ts(context, size: 12, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        DropdownButton<String>(
          value: gov,
          isExpanded: true,
          hint: Text(tr('not stated'), style: ts(context, size: 12, color: t.amber)),
          items: <DropdownMenuItem<String>>[
            for (final String g in governorates)
              DropdownMenuItem<String>(value: g, child: Text(g, style: ts(context, size: 12.5))),
          ],
          onChanged: (String? g) {
            if (g == null) return;
            final CodePlace first = kCodePlaces.firstWhere(
              (CodePlace p) => p.governorateAr == g,
            );
            _setPlace(first);
          },
        ),
        const SizedBox(height: 8),
        Text(tr('The city inside the governorate'), style: ts(context, size: 12, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        DropdownButton<CodePlace>(
          value: _place != null && cities.contains(_place) ? _place : null,
          isExpanded: true,
          hint: Text(tr('not stated'), style: ts(context, size: 12, color: t.amber)),
          items: <DropdownMenuItem<CodePlace>>[
            for (final CodePlace p in cities)
              DropdownMenuItem<CodePlace>(
                value: p,
                child: Text(
                  '${p.labelAr} · ${p.zone}',
                  style: ts(context, size: 12.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (CodePlace? p) {
            if (p != null) _setPlace(p);
          },
        ),
      ],
    );
  }

  bool governoratesContains(CodePlace p) {
    var seen = 0;
    for (final q in kCodePlaces) {
      if (q.governorateAr == p.governorateAr) {
        seen++;
        if (seen > 1) return true;
      }
    }
    return false;
  }

  /// One number, its unit, the line that says where it came from, and - where
  /// the engineer typed his own - the table's value beside it, because a typed
  /// number and a printed one are two numbers and the reader has to see both.
  /// One reading: its name, its value, its unit. All three readings on the
  /// page are drawn by this, so the engineer reads one shape, not a mixture.
  Widget _cell(
    BuildContext context,
    AppTokens t,
    String label,
    String unit,
    double? value,
    bool typed, {
    String? zone,
  }) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: ts(context, size: 10.5, color: t.muted)),
        const SizedBox(height: 2),
        Text(
          ltrIsolate(zone ?? (value?.toStringAsFixed(2) ?? '—')),
          style: ts(context, size: 16, weight: FontWeight.w700,
              color: typed ? t.amber : t.text),
        ),
        if (unit.isNotEmpty)
          Text(ltrIsolate(unit), style: ts(context, size: 10, color: t.faint)),
      ],
    ),
  );

  /// The page a reading came from. A typed number prints the table's value
  /// beside it: two numbers, and the reader has to see both.
  Widget _source(
    BuildContext context,
    AppTokens t,
    String source, {
    bool typed = false,
    double? tableValue,
    String unit = '',
  }) => Text(
    typed
        ? '${tr('typed by you')} · ${tr('the table prints')} '
              '${ltrIsolate('${tableValue?.toStringAsFixed(2) ?? '—'} $unit')}'
        : ltrIsolate(source),
    style: ts(context, size: 10.5, color: typed ? t.amber : t.faint),
  );

  /// A field the engineer types his own number into. It sits under the
  /// readings, not among them: a number he entered is not a number the table
  /// printed, and the shape of the page says so before the line does.
  Widget _override(
    BuildContext context,
    AppTokens t,
    TextEditingController c,
    String unit,
  ) => Expanded(
    child: TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: ts(context, size: 13),
      decoration: InputDecoration(
        isDense: true,
        labelText: ltrIsolate(unit),
        labelStyle: ts(context, size: 11, color: t.faint),
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) {
        setState(() {});
        _save();
      },
    ),
  );
}
