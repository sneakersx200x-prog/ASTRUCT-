import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import '../engine/design/beam/beam_design.dart';
import '../engine/design/beam/beam_engine.dart';
import '../engine/design/beam/continuous_beam.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../painters/beam_section_geometry.dart';
import '../painters/beam_section_painter.dart';
import 'bar_shape.dart';
import '../theme/tokens.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';
import 'sheet_drawing_page.dart';
import 'arabic_shape.dart';

/// The sentence under the stirrups row: which number set the spacing, with the
/// requirement printed beside the clause maximum.
String _stirrupSpacingNote(String lang, BeamDesign design) {
  final String cap = docNumber(lang, design.stirrupMaxSpacingMm.toStringAsFixed(0));
  final double asked = design.result?.sCalc ?? 0;
  final String askedMm = docNumber(lang, asked.toStringAsFixed(0));
  switch (design.stirrupGovernor) {
    case 'shear':
      return docTrf(
        lang,
        'the shear asks {0} mm and that governs, against a maximum of {1} mm',
        <String>[askedMm, cap],
      );
    case 'minimum':
      return docTrf(
        lang,
        'minimum shear reinforcement at the maximum spacing, {0} mm',
        <String>[cap],
      );
    case 'torsion':
      return docTrf(
        lang,
        'the torsion spacing {0} mm governs, against a maximum of {1} mm',
        <String>[
          docNumber(
            lang,
            (design.result?.torsion?.steel?.spacingMm ?? 0).toStringAsFixed(0),
          ),
          cap,
        ],
      );
    case 'compression':
      return docTrf(
        lang,
        'the {0} mm limit over the compression bars governs, against a maximum of {1} mm',
        <String>[
          docNumber(
            lang,
            (design.result?.compressionStirrupLimitMm ?? 0).toStringAsFixed(0),
          ),
          cap,
        ],
      );
    default:
      return docTrf(
        lang,
        'the shear asks {0} mm, against a maximum of {1} mm',
        <String>[askedMm, cap],
      );
  }
}

/// One beam as a sheet: the loads it carries, the section that came out, the
/// steel, and the shear, every number read from the engine's own result.
///
/// The old app had this as `BeamPdfReport` and it did not come across. The deck
/// has `designBeamLine` and `ContinuousBeam.solve` and nothing that puts them on
/// paper, so a beam could be designed and not reported.
///
/// A row's source is a field, not a number typed here: `As` on the sheet is
/// `design.asPosMm2` or it is not printed. A sheet an engineer signs cannot carry
/// a number whose provenance is the report.
/// The height the section is drawn for, in points: 56 mm of paper.
const double _sectionPaperHeight = 46 / 25.4 * 72;

/// The width the section is drawn in, in paper millimetres: the section's own
/// proportions at the height above, plus the depth dimension beside it and the
/// pad on both sides. A drawing sized to a round 60 mm left the section a
/// narrow strip in the middle of a wide white box; this is the section's own
/// shape, so the pen is the drawing's and not the paper's.
double _sectionPaperWidthMm(
  BeamDesign design,
  BeamDesignInputs inputs,
  double heightMm,
) {
  final double w = inputs.widthMm <= 0 ? 1 : inputs.widthMm;
  final double d = design.depthMm <= 0 ? w : design.depthMm;
  final double sectionH = heightMm - 15 - 3;
  return sectionH * w / d + 12 + 2 * 3;
}

/// The tallest the section is drawn: past this the drawing stops being a
/// section on a sheet and starts being a poster. The numbers keep their 2.6 mm
/// at any size, because the page places them in millimetres and does not scale
/// them with the drawing.
const double _sectionMaxHeightMm = 150;

/// Why the beam has no section to draw, or null when it has one. A sheet that
/// prints "250 × 0 mm" and a blank box is a sheet that pretends to know a
/// section it was never given.
String? beamSizeRefusal(BeamDesignInputs inputs, BeamDesign design,
        [String lang = 'en']) =>
    inputs.widthMm <= 0 || design.depthMm <= 0
        ? docTr(lang, 'NO SECTION: the width or the depth is not entered, so '
            'the sheet has no section to draw. Enter the section and print '
            'again.')
        : null;

class BeamSheet {
  const BeamSheet._();

  /// The page, from the shell every sheet shares: the same margins, the same
  /// title block, the same footer, in the sheet's own language.
  /// How tall the section is drawn, in millimetres: the room the sheet gives
  /// it in points, capped, and never smaller than the old fixed size.
  static double _sectionDrawnHeightMm(double heightPt) {
    final double roomMm = heightPt / ptPerMm;
    final double want = roomMm > _sectionMaxHeightMm
        ? _sectionMaxHeightMm
        : roomMm;
    return want < _sectionPaperHeight / ptPerMm
        ? _sectionPaperHeight / ptPerMm
        : want;
  }

  /// The bar call with each group named: bottom first, then top, then the
  /// stirrup. The Arabic line is shaped here because a PDF text widget sets the
  /// logical order and the sheet is read right to left.
  static String _namedBarCall(
    BeamDesign design,
    BeamDesignInputs inputs,
    String lang,
  ) {
    final String call = BeamSectionPainter.barCallFor(
      design,
      inputs,
      bottomName: docTr(lang, 'bottom'),
      topName: docTr(lang, 'top'),
    );
    return ReportShell.isArabic(lang) ? shapeArabic(call) : call;
  }

  /// The section, as the marks it is made of.
  static BeamSectionGeometry _sectionGeometry(
    BeamDesign design,
    BeamDesignInputs inputs,
    double heightMm,
  ) =>
      BeamSectionGeometry.build(
        paperW: _sectionPaperWidthMm(design, inputs, heightMm),
        paperH: heightMm,
        design: design,
        inputs: inputs,
        barCall: BeamSectionPainter.barCallFor(design, inputs),
        withBarCall: false,
      );

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required BeamDesign design,
    required ContinuousBeamResult result,
    required BeamDesignInputs inputs,
    // sheet: deliberately English - a default argument cannot be a dictionary
    // key, and the name is printed through docTr(lang, member) below.
    String member = 'Beam',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final double spanM = result.spans.isEmpty ? 0 : result.spans.first.lengthM;
    // cl 6-3-1-7 and cl 4-2-4-1: the engine's own data, read once here and
    // printed below. The sheet had no row for either of them.
    final LateralSlenderness? lat = design.result?.lateral;
    final BearingAtSupport? be = design.result?.bearing;
    final double moment = result.designMoment;
    final double shear = result.designShearAtFace(inputs.columnWidthM);
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(lang, 'ECP 203-2025 · reinforced concrete beam · one line'),
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        (docTr(lang, 'Section'),
            '${inputs.widthMm.round()} × ${design.depthMm.round()} mm'),
        (docTr(lang, 'f_cu'), '${docNumber(lang, inputs.fcu.toStringAsFixed(0))} N/mm²'),
        (docTr(lang, 'f_y'), '${docNumber(lang, inputs.fy.toStringAsFixed(0))} N/mm²'),
        (docTr(lang, 'Cover'),
            '${docNumber(lang, inputs.coverMm.toStringAsFixed(0))} mm'),
        (docTr(lang, 'Span'), '${docNumber(lang, spanM.toStringAsFixed(2))} m'),
      ],
      // The section, drawn by the beam's own painter and placed as an image at
      // the page's own resolution: a stretched thumbnail is a drawing nobody can
      // measure, and a beam sheet without the steel in it is not a sheet.
      // Printed at the size it was authored at, never stretched: the section
      // is laid out for 56 mm on paper, so its numbers print at 3 mm. Handing
      // the page's whole remaining height to it would blow the drawing up and
      // take the numbers with it.
      drawing: (double height) => pw.Center(
        child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (beamSizeRefusal(inputs, design, lang) != null)
            pw.LayoutBuilder(
              builder: (pw.Context ctx, pw.BoxConstraints? c) =>
                  ReportShell.paragraph(
                ctx,
                lang,
                beamSizeRefusal(inputs, design, lang)!,
                pw.TextStyle(
                  font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                  fontSize: 9,
                  color: PdfColors.black,
                ),
                maxWidth: c?.maxWidth ?? ReportShell.pageWidth,
              ),
            )
          else ...<pw.Widget>[
            // The drawing takes the room the sheet gives it, up to a cap. A
            // fixed 46 mm left two thirds of an A3 empty; and the numbers do
            // not grow with it, because the page places them in millimetres.
            sheetDrawing(
              marks: _sectionGeometry(
                      design, inputs, _sectionDrawnHeightMm(height))
                  .marks,
              labels: _sectionGeometry(
                      design, inputs, _sectionDrawnHeightMm(height))
                  .labels,
              fonts: f,
              widthMm: _sectionPaperWidthMm(
                  design, inputs, _sectionDrawnHeightMm(height)),
              heightMm: _sectionDrawnHeightMm(height),
            ),
            pw.SizedBox(height: 6),
            // The bar call under the section, in the sheet's own text: the same
            // line the drawing sets, from the same function, so the drawing and
            // the page cannot disagree about the steel.
            // Each group named by the face it sits on: an unnamed `4 Ø16 ·
            // 2 Ø16` under a section with two bars up and four down is read in
            // whichever order the man expects, and one of the two orders is
            // the wrong steel.
            pw.Text(
              _namedBarCall(design, inputs, lang),
              style: pw.TextStyle(
                font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                // The Arabic face carries no Ø: the diameter sign comes from
                // the Latin face behind it, or the bar call prints a box.
                fontFallback: <pw.Font>[
                  ReportShell.isArabic(lang) ? f.latin : f.arabic,
                ],
                fontSize: 8,
                color: PdfColors.black,
              ),
            ),
            // Where the section and the cover came from: the reviewer reads a
            // number the engine chose differently from one the engineer typed,
            // and the sheet is what he is given.
            pw.Text(
              ReportShell.isArabic(lang)
                  ? shapeArabic(docTr(lang,
                      'the section chosen by the engine · the cover from the '
                      'project, table 4-13'))
                  : docTr(lang,
                      'the section chosen by the engine · the cover from the '
                      'project, table 4-13'),
              style: pw.TextStyle(
                font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                fontSize: 6.5,
                color: PdfColors.grey700,
              ),
            ),
          ],
        ],
        ),
      ),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, docTr(lang, 'FLEXURE'), <pw.Widget>[
          ReportShell.row(
            f,
            lang,
            'Span moment  M',
            docNumber(lang, moment.toStringAsFixed(1)),
            'kN·m',
            'the span\'s own moment, before any override the design was given',
            'ARITHMETIC ONLY',
          ),
          ReportShell.steelRow(
            f,
            lang,
            'Steel required  As+',
            docNumber(lang, design.asPosMm2.toStringAsFixed(0)),
            'mm²',
            'sagging, from M',
            'DESIGN',
            shape: ScheduleShape.straight,
            diaMm: inputs.bottomBarMm,
          ),
          ReportShell.steelRow(
            f,
            lang,
            'Steel required  As-',
            docNumber(lang, design.asNegMm2.toStringAsFixed(0)),
            'mm²',
            'hogging, over the supports',
            'DESIGN',
            shape: ScheduleShape.straight,
            diaMm: inputs.topBarMm,
          ),
          ReportShell.row(
            f,
            lang,
            'Minimum steel  As min',
            docNumber(lang, design.asMinMm2.toStringAsFixed(0)),
            'mm²',
            'ECP 203-2025, the smaller of the two rules',
            'CODE',
          ),
          // Two numbers and the verdict between them, on one line. The row
          // that stood here printed design.muKNm - the design moment - under
          // the label "Moment capacity Mu", and the badge compared the
          // balanced limit with that same moment. A reader saw a capacity
          // below the demand with PASS beside it, and the PASS was answering
          // a question nobody had asked. There is no "capacity" row now: the
          // section's limit and the moment it is read against are printed
          // together, and the badge sits on that comparison.
          ReportShell.row(
            f,
            lang,
            'Design moment used  Mu',
            docNumber(lang, design.muKNm.toStringAsFixed(1)),
            'kN·m',
            'the moment this section was designed for',
            'DESIGN',
          ),
          ReportShell.row(
            f,
            lang,
            'Section limit  Mu lim',
            docNumber(lang, design.muLimKNm.toStringAsFixed(1)),
            'kN·m',
            'the balanced limit of the section as detailed',
            '',
          ),
          // The other question, on its own line and its own badge: what the
          // steel carries against what the beam is designed for. The limit row
          // below answers over-reinforcement; neither one is the other.
          ReportShell.row(
            f,
            lang,
            'Moment capacity  Mu',
            '${docNumber(lang, design.muCarriedKNm.toStringAsFixed(1))} ≥ '
                '${docNumber(lang, design.muKNm.toStringAsFixed(1))}',
            'kN·m',
            'the steel this section gives against the moment it is designed for',
            design.momentCapacityAdequate ? 'PASS' : 'FAIL',
          ),
          ReportShell.row(
            f,
            lang,
            'Moment against the section limit',
            '${docNumber(lang, design.muKNm.toStringAsFixed(1))} ≤ '
                '${docNumber(lang, design.muLimKNm.toStringAsFixed(1))}',
            'kN·m',
            'the design moment against the balanced limit',
            design.insideBalancedLimit ? 'PASS' : 'FAIL',
          ),
        ]),
        pw.SizedBox(height: 8),
        ReportShell.section(f, lang, docTr(lang, 'SHEAR'), <pw.Widget>[
          ReportShell.row(
            f,
            lang,
            'Design shear  Q',
            docNumber(lang, shear.toStringAsFixed(1)),
            'kN',
            'at the face of the support',
            'ARITHMETIC ONLY',
          ),
          ReportShell.row(
            f,
            lang,
            'Concrete stress  q',
            docNumber(lang, design.qMPa.toStringAsFixed(2)),
            'N/mm²',
            'against q cu ${docNumber(lang, design.qcuMPa.toStringAsFixed(2))} '
                'and q u,max ${docNumber(lang, design.qUmaxMPa.toStringAsFixed(2))}',
            design.qMPa <= design.qUmaxMPa ? 'PASS' : 'FAIL',
          ),
          ReportShell.row(
            f,
            lang,
            docTr(lang, 'Stirrups'),
            'Ø${docNumber(lang, inputs.stirrupMm.toStringAsFixed(0))} @ '
                '${docNumber(lang, design.stirrupSpacingMm.toStringAsFixed(0))}',
            'mm',
            // The spacing on the row is the smallest of four numbers, and the
            // note used to call it "spacing required" beside the maximum, which
            // is the one reading it is not: on a beam at 180 per cent of q_cu the
            // shear asks 604 mm and the 200 mm maximum governs. The note names
            // the number that set it, with the requirement beside the maximum.
            _stirrupSpacingNote(lang, design),
            'DESIGN',
          ),
        ]),
        pw.SizedBox(height: 8),
        // cl 6-3-1-7 and cl 4-2-4-1: the two checks the design has made since
        // it was written and this sheet never printed. The sheet is the copy
        // that leaves the app, so a check missing here is missing from the
        // document the engineer signs.
        ReportShell.section(
          f,
          lang,
          docTr(lang, 'BEARING AND LATERAL STABILITY'),
          <pw.Widget>[
            ReportShell.row(
              f,
              lang,
              docTr(lang, 'Lateral stability'),
              lat == null
                  ? '—'
                  : '${docNumber(lang, lat.unbracedMm.toStringAsFixed(0))}'
                        ' / ${docNumber(lang, lat.limitMm.toStringAsFixed(0))}',
              'mm',
              lat == null
                  ? docTr(lang, 'cl 6-3-1-7: not checked, the unbraced lateral '
                      'length is not held')
                  : docTrf(lang, 'cl 6-3-1-7: the unbraced length of the '
                      'compression zone against the clause limit, {0}',
                      <String>[lat.term]),
              lat == null
                  ? docTr(lang, 'NOT CHECKED')
                  : (lat.ok ? 'PASS' : 'FAIL'),
            ),
            ReportShell.row(
              f,
              lang,
              docTr(lang, 'Bearing at the support'),
              be == null
                  ? '—'
                  : '${docNumber(lang, be.reactionKN.toStringAsFixed(1))}'
                        ' / ${docNumber(lang, be.capacityKN.toStringAsFixed(1))}',
              'kN',
              be == null
                  ? docTr(lang, 'cl 4-2-4-1: not checked, the support width is '
                      'not entered')
                  : (design.result?.supportWidthAssumed ?? false)
                      ? docTrf(lang, 'cl 4-2-4-1: the reaction at the support '
                          'against the concrete bearing capacity, on {0} mm '
                          'assumed from the column: the verdict changes when the '
                          'width is entered',
                          <String>[
                            docNumber(lang,
                                (design.result?.supportWidthMm ?? 0).toStringAsFixed(0)),
                          ])
                      : docTr(lang, 'cl 4-2-4-1: the reaction at the support '
                          'against the concrete bearing capacity'),
              be == null || (design.result?.supportWidthAssumed ?? false)
                  ? docTr(lang, 'REVIEW')
                  : (be.ok ? 'PASS' : 'FAIL'),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        // cl. 4-3-2 and eq [4-83]: the width the section cracks at in service,
        // against the w_kmax of جدول (٤-١٢) p.4-69 for the project's exposure
        // section. The sheet carried flexure and shear and no crack row, so a
        // beam whose crack check refused printed a sheet that looked complete.
        ReportShell.section(f, lang, docTr(lang, 'CRACKING'), <pw.Widget>[
          if (design.crack == null)
            ReportShell.row(
              f,
              lang,
              docTr(lang, 'Crack width  w_k'),
              '—',
              'mm',
              docTr(lang, 'the design holds no crack check'),
              'NOT CHECKED',
            )
          else if (design.crack!.width == null)
            ReportShell.row(
              f,
              lang,
              docTr(lang, 'Crack width  w_k'),
              '—',
              'mm',
              docTr(lang, design.crack!.refusal?.key ?? 'the check was refused'),
              'NOT CHECKED',
            )
          else ...<pw.Widget>[
            ReportShell.row(
              f,
              lang,
              docTr(lang, 'Crack width  w_k'),
              docNumber(lang, design.crack!.width!.wkMm.toStringAsFixed(3)),
              'mm',
              docTr(lang, 'against the crack-width limit ') +
                  '${docNumber(lang, design.crack!.width!.wMaxMm.toStringAsFixed(2))} mm'
                  '${inputs.exposureSection == null ? '' : ', section ${docNumber(lang, inputs.exposureSection!.number.toString())}'}'
                  '${docTr(lang, " (table 4-12, p.4-69)")}',
              design.crack!.width!.wkMm <= design.crack!.width!.wMaxMm
                  ? 'PASS'
                  : 'FAIL',
            ),
          ],
        ]),
      ],
      note: docTr(
        lang,
        'Every number on this sheet is a field of the beam design: the moment '
        'from the continuous-beam solve, the steel from the section design, the '
        'shear at the support face. Nothing here is typed in by the report.',
      ) +
          // Why the depth is the depth. The record is the engine's; the words
          // are the sheet's, in the sheet's language.
          (design.governingKey.isEmpty
              ? ''
              : ' · ${docTr(lang, 'Governing')}: '
                  '${docTrf(lang, design.governingKey, design.governingArgs)}'),
      documentTitle: docTr(lang, member),
      // The sheet has no drawing of its own yet, so its drawing floor is the
      // smallest a sheet carries rather than the 150 pt a drawn view needs: a
      // floor the drawing does not use is a band of empty paper on every beam.
      minDrawingHeight: beamSizeRefusal(inputs, design, lang) == null ? 150 : 0,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  /// The sheet as bytes, for a caller that wants one member on its own rather
  /// than the whole set.
  static Future<Uint8List> pdf({
    required String lang,
    required Project project,
    required BeamDesign design,
    required ContinuousBeamResult result,
    required BeamDesignInputs inputs,
    // sheet: deliberately English - a default argument cannot be a dictionary
    // key, and the name is printed through docTr(lang, member) below.
    String member = 'Beam',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document(
      theme: f.theme(),
      title: '$member — ${project.name}',
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
    );
    doc.addPage(page(
      f: f,
      lang: lang,
      project: project,
      design: design,
      result: result,
      inputs: inputs,
      member: member,
      revision: revision,
      date: date,
      isDemo: isDemo,
    ));
    return doc.save();
  }
}
