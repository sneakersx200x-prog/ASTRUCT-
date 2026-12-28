import 'dart:typed_data';

import 'dart:ui' show Color;

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import '../painters/building_3d.dart';
import '../painters/painter_png.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// One number the plan page prints, with the part of the model it came from.
///
/// The page is a reading of the model and nothing else: every figure here is
/// taken from [BuildingModel], the same object the plan is drawn from, so the
/// picture and the numbers beside it cannot be about two buildings.
class PlanFact {
  const PlanFact({required this.label, required this.value, required this.unit});

  /// A key in the dictionary, so an Arabic set prints an Arabic label.
  final String label;
  final String value;

  /// The unit as it prints: `m`, `mm`, `m²`, or empty for a count.
  final String unit;
}

/// The structural plan, as a page of the report.
///
/// He pointed at the page in the old app's report and said it was weak, and that
/// it must not be deleted. The tree it was deleted from had no report layer at
/// all, so this is the page rebuilt where the report now lives - and rebuilt
/// from the model, not transcribed from a picture: the bays, the floors, the
/// columns and the slab are the model's own, and the plan is the same painter
/// the model screen draws with.
class PlanPage {
  const PlanPage._();

  /// The facts, in the order a reader checks them: what the building is, then
  /// what it is made of.
  ///
  /// Nothing is invented for a value the model does not hold: a project with no
  /// column sections prints the single side the model carries, and a project
  /// with no panels prints no panel line at all.
  static List<PlanFact> facts(BuildingModel model) {
    final List<PlanFact> out = <PlanFact>[];
    if (model.xSpans.isNotEmpty && model.ySpans.isNotEmpty) {
      out.add(
        PlanFact(
          label: 'Bays',
          value: '${_n(model.xSpans.length)} × ${_n(model.ySpans.length)}',
          unit: '',
        ),
      );
      out.add(
        PlanFact(
          label: 'Overall',
          value: '${_m(model.widthM)} × ${_m(model.depthM)}',
          unit: 'm',
        ),
      );
    }
    final List<PanelNode> panels = model.panels;
    if (panels.isNotEmpty) {
      final double w = panels.first.x1 - panels.first.x0;
      final double d = panels.first.y1 - panels.first.y0;
      out.add(
        PlanFact(
          label: 'Panels',
          value: '${_n(panels.length)} × ${_m(w)} × ${_m(d)}',
          unit: 'm',
        ),
      );
    }
    out.add(PlanFact(label: 'Floors', value: _n(model.floors), unit: ''));
    out.add(
      PlanFact(
        label: 'Storey height',
        value: _m(model.heightM / (model.floors == 0 ? 1 : model.floors)),
        unit: 'm',
      ),
    );
    out.add(
      PlanFact(
        label: 'Columns per floor',
        value: _n(model.columns.length),
        unit: '',
      ),
    );
    final double largest = _largestColumnMm(model);
    if (largest > 0) {
      out.add(
        PlanFact(label: 'Largest column', value: _n(largest), unit: 'mm'),
      );
    }
    out.add(
      PlanFact(
        label: 'Slab thickness',
        value: _n(model.slabThicknessM * 1000),
        unit: 'mm',
      ),
    );
    return out;
  }

  /// The plan, drawn by the painter the model screen uses.
  ///
  /// A raster on the page: the vector deliverable is the DXF set, and the plan
  /// in a report is a picture to read the numbers against. 200 dpi keeps a 250
  /// mm bay edge sharp on paper.
  static Future<Uint8List> png(BuildingModel model) => PainterPng.render(
        BuildingPlanPainter(
          model: model,
          ink: const Color(0xFF000000),
          soft: const Color(0xFF6B6B6B),
          ground: const Color(0xFFE6E6E6),
        ),
        widthMm: 297,
        heightMm: 190,
      );

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required BuildingModel model,
    required Uint8List drawing,
    required String member,
    required String revision,
    required DateTime date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final pw.MemoryImage image = pw.MemoryImage(drawing);
    final List<pw.Widget> flow = <pw.Widget>[
      ReportShell.heading(f, lang, docTr(lang, 'The building the numbers are for')),
      pw.SizedBox(height: 2),
      for (final PlanFact fact in facts(model))
        ReportShell.row(
          f,
          lang,
          docTr(lang, fact.label),
          fact.value,
          fact.unit,
          '',
          '',
        ),
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(
        lang,
        'ECP 203-2025 · the plan the design is read against, from the model '
        'the project holds',
      ),
      projectName: project.name,
      revision: revision,
      date: date,
      isDemo: isDemo,
      meta: const <(String, String)>[],
      flow: flow,
      // The plan is the reason the page exists, so it takes the floor it needs
      // rather than the shell's default: 297 mm by 190 mm is the picture's own
      // size, handed over in points.
      minDrawingHeight: 190 * 72 / 25.4,
      drawing: (double height) => pw.Center(
        child: pw.Image(image, fit: pw.BoxFit.contain),
      ),
      note: docTr(
        lang,
        'Every figure on this page is read from the model the plan is drawn '
        'from: the picture and the numbers cannot be about two buildings. The '
        'picture is fitted to the sheet and carries no scale - the DXF set is '
        'the drawing to measure off.',
      ),
      documentTitle: member,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  /// The largest column section the model carries, in millimetres.
  ///
  /// A model with per-column sections knows them; one without carries a single
  /// side for every column, and that is the number printed rather than a
  /// guessed spread.
  static double _largestColumnMm(BuildingModel model) {
    final Map<String, (double, double)> sections = model.columnSectionsMm;
    if (sections.isNotEmpty) {
      double best = 0;
      for (final (double a, double b) in sections.values) {
        best = a > best ? a : best;
        best = b > best ? b : best;
      }
      return best;
    }
    return model.columnSideM * 1000;
  }

  static String _n(num v) =>
      v is double && v == v.roundToDouble() ? v.round().toString() : '$v';

  static String _m(double v) => v.toStringAsFixed(2);
}
