// The plate sheets page: the open project's beam lines drawn as a plate set.
//
// It is routed ('plates' in screenFor) and it has its row in the nav, because a
// screen written and not routed is a screen nobody opens - the import guard on
// this branch exists for exactly that.
//
// The rows are the model's own: every span of every beam line, its length from
// BeamNode.spanM, its section and its bars from the design the beams page
// already shows. A line the engine refused is listed with the engine's reason
// and is NOT drawn: a plate that quietly leaves a beam out is a plate a fixer
// builds a building without.
//
// What this page does not do yet, and says so on the page: the column and slab
// plates are not wired to it. The bridge carries them; this page draws beams.
import 'package:flutter/material.dart';

import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../l10n/l10n.dart';
import '../../plate_kernel/plate_kernel.dart';
import '../../report/report_action.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';

class PlateSheetsScreen extends StatefulWidget {
  const PlateSheetsScreen({super.key});

  @override
  State<PlateSheetsScreen> createState() => _PlateSheetsScreenState();
}

class _PlateSheetsScreenState extends State<PlateSheetsScreen> {
  bool _busy = false;
  ExportResult? _last;
  List<String> _refusals = const <String>[];
  int _spans = 0;
  int _lines = 0;

  /// Bars as the section allows: the area the design chose, over the area of
  /// one bar of the diameter the inputs name. The same count the beams page
  /// draws, from the same two numbers.
  int _barCount(double areaMm2, double barMm) {
    final double one = 3.141592653589793 * barMm * barMm / 4;
    if (one <= 0) return 1;
    final int n = (areaMm2 / one).round();
    return n < 1 ? 1 : n;
  }

  /// Every span of every line as a row, or the reason the line could not be
  /// drawn.
  List<BeamRow> _rows(AppState app, List<String> refusals) {
    final BuildingModel? model = app.model;
    if (model == null) {
      refusals.add(tr('No project is open'));
      return const <BeamRow>[];
    }
    final List<BeamRow> rows = <BeamRow>[];
    final List<BeamLine> lines = model.beamLines;
    _lines = lines.length;
    for (final BeamLine line in lines) {
      final BeamLineDesign? design = designBeamLineWithLoads(model, line);
      if (design == null) {
        final String? key = beamLineRefusalKey(model, line);
        refusals.add(
          '${line.name}: ${key == null ? tr('Not computed') : tr(key)}',
        );
        continue;
      }
      final int bottom = _barCount(
        design.design.asPosMm2,
        design.inputs.bottomBarMm,
      );
      final int top = _barCount(design.design.asNegMm2, design.inputs.topBarMm);
      for (int i = 0; i < line.beams.length; i++) {
        final BeamNode span = line.beams[i];
        rows.add(
          BeamRow(
            mark: line.beams.length == 1 ? line.name : '${line.name}-${i + 1}',
            spanMm: span.spanM * 1000,
            widthMm: design.design.widthMm,
            depthMm: design.design.depthMm,
            coverMm: design.inputs.coverMm,
            stirrupDiameterMm: design.design.stirrupBarMm,
            stirrupSpacingMm: design.design.stirrupSpacingMm,
            stirrupLegs: design.design.stirrupLegs.toInt(),
            bottomBars: <BeamBarSet>[
              BeamBarSet(
                mark: '1',
                diameterMm: design.inputs.bottomBarMm,
                count: bottom,
                role: 'bottom',
              ),
            ],
            topBarsSupport: <BeamBarSet>[
              BeamBarSet(
                mark: '2',
                diameterMm: design.inputs.topBarMm,
                count: top,
                role: 'top',
                lengthMm: span.spanM * 1000 * 0.30,
              ),
            ],
            topBarLengthMm: span.spanM * 1000 * 0.30,
          ),
        );
      }
    }
    _spans = rows.length;
    return rows;
  }

  Future<void> _draw() async {
    setState(() {
      _busy = true;
      _last = null;
      _refusals = <String>[];
    });
    final AppState app = context.app;
    final List<String> refusals = <String>[];
    final List<BeamRow> rows = _rows(app, refusals);
    BridgeResult built = const BridgeResult();
    if (rows.isNotEmpty) {
      built = const PlateBridge().beamSheet(rows: rows, sheetNo: 'S-03');
    }
    final ExportResult out = built.ok
        ? const PlateExporter().write(built.plates)
        : ExportResult(refusals: <String>[...refusals, ...built.refusals]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _last = out;
      _refusals = <String>[...refusals, ...built.refusals];
    });
    if (!out.ok) return;
    // Saved where the app saves every report, and shared so the file reaches
    // the engineer: a PDF written into a folder nothing opens is a file nobody
    // has.
    for (int i = 0; i < out.pdfs.length; i++) {
      await ReportAction.save(
        fileName: 'plates-${i + 1}.pdf',
        build: () async => out.pdfs[i],
        share: i == 0,
      );
    }
    for (int i = 0; i < out.dxfs.length; i++) {
      await ReportAction.save(
        fileName: 'plates-${i + 1}.dxf',
        build: () async => out.dxfs[i].codeUnits,
        share: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    // The shell owns the Scaffold and the top bar; this page is its body, the
    // way every other routed screen is.
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(tr('Plate sheets'), style: ts(context, size: 20)),
          const SizedBox(height: 6),
          Text(
            '${tr('Beam lines')}: $_lines · ${tr('spans')}: $_spans',
            style: ts(context, size: 13, color: t.muted),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'Every span is drawn from its own length and its line design. '
              'Column and slab plates are not wired to this page yet.',
            ),
            style: ts(context, size: 12.5, color: t.muted),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: _busy ? null : _draw,
              icon: const Icon(Icons.architecture),
              label: Text(_busy ? tr('Drawing...') : tr('Draw the sheets')),
            ),
          ),
          if (_refusals.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(tr('Not drawn'), style: ts(context, size: 13, color: t.amber)),
            for (final String r in _refusals)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r, style: ts(context, size: 12.5, color: t.amber)),
              ),
          ],
          if (_last != null && _last!.ok) ...<Widget>[
            const SizedBox(height: 16),
            Text(tr('Drawn'), style: ts(context, size: 13, color: t.green)),
            for (final String line in _last!.lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line, style: ts(context, size: 12.5)),
              ),
          ],
        ],
      ),
    );
  }
}
