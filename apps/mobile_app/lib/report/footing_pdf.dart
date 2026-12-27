// The foundation sheets: the model's own footings on one page, and his twelve
// beside them on the next as the parity case.
//
// The numbers are the footing engine's, the same call the Footings screen makes.
// Page one is the design a man would build from: every column of the model, its
// ground group named on the row, and each size compared with his in words. Page
// two is his own twelve rows through the same engine, with his summary figures
// printed beside the app's so the two can be read against each other.
//
// English only, the rule every sheet in this set follows: the pdf writer neither
// shapes nor reorders Arabic.

import 'package:pdf/widgets.dart' as pw;

import '../seismic_note_text.dart';

import '../footing_engine.dart';
import 'report_fonts.dart';
import 'doc_l10n.dart';
import 'report_shell.dart';
import 'thickness_sentence.dart';
import 'set_pdf.dart';
import '../app_identity.dart';

class FootingPdfReport {
  const FootingPdfReport({
    required this.lang,
    required this.projectName,
    required this.revision,
    required this.date,
    required this.design,
    required this.isDemo,
  });

  final String lang;
  final String projectName;
  final String revision;
  final DateTime date;

  /// The footings of this model, sized from its own columns' ground groups.
  final FootingsDesign design;

  final bool isDemo;

  static String _f(double v, int places) => v.toStringAsFixed(places);

  static ({
    double area,
    double rc,
    double plain,
    double steel,
    double exc,
    double back,
    double form,
  })
  _totals(FootingsDesign d) {
    var area = 0.0,
        rc = 0.0,
        plain = 0.0,
        steel = 0.0,
        exc = 0.0,
        back = 0.0,
        form = 0.0;
    for (final r in d.results) {
      area += r.sizeBM * r.sizeLM;
      rc += r.concreteM3;
      plain += r.leanM3;
      steel += r.kgTotal;
      exc += r.excavationM3;
      back += r.backfillM3;
      form += r.formworkM2;
    }
    return (
      area: area,
      rc: rc,
      plain: plain,
      steel: steel,
      exc: exc,
      back: back,
      form: form,
    );
  }

  static String _size(FootingResult r) =>
      '${_f(r.sizeBM, 2)} × ${_f(r.sizeLM, 2)} × ${_f(r.thicknessMm, 0)}';

  /// What this row is, in words: the design's own numbers and whether the
  /// pressure is inside the allowable. There is nothing to compare against any
  /// more, because the app no longer reads a workbook.
  String _standing(FootingResult r) =>
      '${_f(r.sizeBM, 2)} \u00D7 ${_f(r.sizeLM, 2)} m, '
      '${_f(r.thicknessMm, 0)} mm, set by ${r.thicknessGoverns}';

  String _tag(FootingResult r) => r.pressureWithinAllowable ? 'WITHIN' : 'OVER';

  /// Page one: the model's footings.
  /// The two pages as one file: the model's footings, then his twelve as the
  /// parity case. The screen's export button sends exactly this.
  /// How many footing rows one sheet carries.
  ///
  /// Measured on 2026-12-26 against the real page, not rounded: nineteen rows
  /// fit and twenty do not - twenty needs 546.0 pt and the flow has 540.2 pt,
  /// 5.8 pt over, and every row costs 26.7 pt after that. A page holds the rows
  /// it can prove, and the rest go on the next sheet with the same heading.
  static const int rowsPerSheet = 19;

  /// The sheets this file holds: the model's footings, then the detail sheet.
  int get sheetCount {
    final tables = (design.results.length / rowsPerSheet).ceil();
    return (tables < 1 ? 1 : tables) + 1;
  }

  /// Every page, numbered: the model's footings over as many sheets as it
  /// takes, then the detail sheet. The set numbers the member from these, so a
  /// project with forty footings is four sheets and not one overflowing page.
  List<pw.Page> pages(
    ReportFonts f,
    pw.Document doc, {
    int first = 1,
    int? total,
  }) {
    // The number of table sheets is this member's own, from the design; the
    // `total` the set hands in is the sheet count of the whole set and is only
    // what the footer prints. Deriving the table count from it printed fifty
    // two footing sheets in a set of fifty three.
    final count = total ?? sheetCount;
    final tables = sheetCount - 1;
    return [
      for (var i = 0; i < tables; i++)
        page(
          f,
          doc,
          sheetNumber: first + i,
          sheetCount: count,
          from: i * rowsPerSheet,
        ),
      detailPage(f, doc, sheetNumber: first + tables, sheetCount: count),
    ];
  }

  Future<List<int>> build() async {
    final f = await ReportFonts.load();
    final doc = pw.Document(
      title: '${docTr(lang, 'Footings')} — $projectName',
      author: SetPdfReport.author,
      subject: '$kAppName design report',
      creator: SetPdfReport.creator,
    );
    for (final p in pages(f, doc)) {
      doc.addPage(p);
    }
    return doc.save();
  }

  pw.Page page(
    ReportFonts f,
    pw.Document doc, {
    int sheetNumber = 1,
    int sheetCount = 1,
    int from = 0,
  }) {
    final results = design.results;
    final shown = results.skip(from).take(rowsPerSheet).toList();
    return ReportShell.page(
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      f: f,
      lang: lang,
      member: sheetNumber == 1 ? 'Footings' : 'Footings, continued',
      subtitle: 'ECP 203-2025 · isolated footings · cl 6-7-1, 4-2-4-1',
      projectName: projectName,
      revision: revision,
      date: date,
      isDemo: isDemo,
      documentTitle: 'Foundation sheet',
      meta: [
        ('Footings', '${results.length}'),
        ('Load', 'each column ground group, named on its row'),
        (
          'Soil',
          'net allowable ${_f(results.isEmpty ? 0 : results.first.netAllowable, 1)} kN/m²',
        ),
        (
          'Service ratio',
          design.config.serviceRatio == null
              ? 'Pu / not entered: the dead-to-live split comes from the loads'
              : 'Pu / ${_f(design.config.serviceRatio!, 3)}, this project\'s loads',
        ),
      ],
      flow: [
        ReportShell.section(
          f,
          lang,
          from == 0
              ? 'THE FOOTINGS OF THIS MODEL, FROM ITS OWN COLUMNS'
              : 'THE FOOTINGS OF THIS MODEL, CONTINUED '
                    '(${from + 1}–${from + shown.length} of ${results.length})',
          [
            for (var i = 0; i < shown.length; i++)
              ReportShell.row(
                f,
                lang,
                shown[i].code,
                _size(shown[i]),
                'm × mm',
                '${_standing(shown[i])} · '
                    'd ${_f(shown[i].dActualMm, 0)} · '
                    'As ${_f(shown[i].asB, 0)} / ${_f(shown[i].asL, 0)} mm²/m · '
                    'steel ${_f(shown[i].kgTotal, 1)} kg · q ${_f(shown[i].maxPressure, 1)} kN/m² · '
                    '${_momentSource(shown[i])}'
                    // The service load the pad was sized on, and his sheet's
                    // own division beside it when the two disagree: a footing
                    // whose load has two answers carries both on the row.
                    '${shown[i].serviceNote.isEmpty ? '' : ' · ${shown[i].serviceNote}'}',
                _tag(shown[i]),
              ),
          ],
        ),
      ],
      showDrawing: false,
      drawing: (height) => pw.SizedBox(height: height),
      note:
          'Every number on this page is the app footing engine on this model, the same call the '
          'Footings screen makes: each footing takes its column ground group axial and moments, the '
          'column section and the column bar count, because the dowels continue the column bars. The '
          'service load is the chain\'s own where the chain carries one and the factored load over the '
          'project\'s ratio where it does not, and where his sheet\'s division (J = E/sfr) would give '
          'another number the row prints it beside the one that sized the pad: sfr is the area-load '
          'ratio, and the beam, wall and column weights sit at 1.0 in both chains, so the two are '
          'different quantities rather than two roundings. The net allowable pressure is an input from '
          'the geotechnical report, and it is taken on the thickness the footing ADOPTS: his sheet '
          'computes it once on its 600 mm assumption and never goes back, so a pad that comes out at '
          '714 is sized on the net allowable of a pad that is not built. On this case the two are '
          '218.0 and 218.8 kN/m², the (25 - 18) x (0.714 - 0.600) difference, and the app\'s figure is '
          'the one that belongs to the pad it prints. The sheet\'s own single-pass value is kept beside '
          'it as netAllowableSheet so the comparison can be made rather than argued. Where a size differs from his, the row says by how many grid steps; where it is '
          'smaller than his, the row is REVIEW and says both plan areas rather than printing a '
          'smaller footing. His own twelve are on the next sheet, through the same engine. '
          // The same sentence the Footings screen carries, under the table it
          // qualifies: a bearing number that does not say the seismic action
          // never reached it is a number that looks sourced.
          '$kSeismicNote',
    );
  }

  /// Where the design moment came from, printed on the row itself.
  ///
  /// A man checking a footing on paper has to know which moment he is checking
  /// against, and "the app used it" is not an answer. The number is the frame
  /// analysis's first-storey moment for that column; a row with no analysis
  /// behind it says so instead of printing a zero.
  String _momentSource(FootingResult r) {
    final mx = r.frameMxKNm, my = r.frameMyKNm;
    if (mx == null && my == null) return 'M not from a frame · ';
    return 'M from the frame, first storey: '
        'Mx ${_f(mx ?? 0, 1)} / My ${_f(my ?? 0, 1)} kNm · ';
  }

  /// Page two: his twelve rows, the parity case.
  /// Page three: the governing footing's depth check and dowels, and this
  /// model's own summary. Both were on page one until the page ran out of room,
  /// and a section that falls off a page is a section that was never printed.
  pw.Page detailPage(
    ReportFonts f,
    pw.Document doc, {
    int sheetNumber = 3,
    int sheetCount = 3,
  }) {
    final results = design.results;
    // No footing designed is a sheet with nothing to govern, not a crash. The
    // reduce below threw Bad state: No element on an empty list, so exporting
    // the set with no allowable bearing pressure took the whole report down -
    // in the artefact he asks about more than any other. A page that says why is
    // the answer; a stack trace is not.
    if (results.isEmpty) {
      return ReportShell.page(
        sheetNumber: sheetNumber,
        sheetCount: sheetCount,
        f: f,
        lang: lang,
        member: 'Footings, detail',
        subtitle:
            'ECP 203-2025 · depth 4-2-1 and 4-2-2, dowel anchorage 4-2-5-1-ج',
        projectName: projectName,
        revision: revision,
        date: date,
        isDemo: isDemo,
        documentTitle: 'Footings, detail',
        meta: [('Governing', 'none'), ('Footings', '0')],
        drawing: (height) => pw.SizedBox(height: height),
        note:
            'Nothing on this sheet is a design: with no allowable bearing '
            'pressure there is no size to draw.',
        showDrawing: false,
        flow: [
          ReportShell.section(f, lang, 'NO FOOTING IS DESIGNED', [
            ReportShell.row(
              f,
              lang,
              'This sheet',
              'refused',
              '',
              design.refusal ?? 'the design produced no footing',
              'REFUSED',
            ),
          ]),
        ],
      );
    }
    final g = results.reduce((a, b) => a.utilisation >= b.utilisation ? a : b);
    final t = _totals(design);
    return ReportShell.page(
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      f: f,
      lang: lang,
      member: 'Footings, detail',
      subtitle:
          'ECP 203-2025 · depth 4-2-1 and 4-2-2, dowel anchorage 4-2-5-1-ج',
      projectName: projectName,
      revision: revision,
      date: date,
      isDemo: isDemo,
      documentTitle: 'Footings, detail',
      meta: [
        ('Governing', g.code),
        ('d required', '${_f(g.dRequired, 0)} mm'),
        ('Thickness', '${_f(g.thicknessMm, 0)} mm'),
        ('Footings', '${results.length}'),
      ],
      flow: [
        ReportShell.section(
          f,
          lang,
          'THE GOVERNING FOOTING: THE DEPTH IT NEEDED AND THE DOWELS IT CARRIES',
          [
            ReportShell.row(
              f,
              lang,
              'Governing footing',
              g.code,
              '',
              'the highest utilisation of the ${results.length} rows above',
              _tag(g),
            ),
            ReportShell.row(
              f,
              lang,
              'd for punching',
              _f(g.dPunching, 0),
              'mm',
              'from the punching check, cl 4-2-2-3',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'd for shear',
              _f(g.dShear, 0),
              'mm',
              'from one-way shear, cl 4-2-2-2 with eq 4-29, p.4-25',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'd for flexure',
              _f(g.dFlexure, 0),
              'mm',
              'from the flexure check, cl 4-2-1',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'd required',
              _f(g.dRequired, 0),
              'mm',
              'the largest of the three, which is what fixes the thickness',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Thickness adopted',
              _f(g.thicknessMm, 0),
              'mm',
              // The code's thickness rule, named: 6-7-1 for the floor and the
              // column section, 4-2-2-2 for shear on the concrete alone (eq
              // 4-29) and 4-2-2-3 for punching. Anchorage is not in this list,
              // and the row above carries it as the bar's own length.
              'd actual ${_f(g.dActualMm, 0)} mm, so the depth check clears by '
                  '${_f(g.dActualMm - g.dRequired, 0)} mm. cl 6-7-1, p.6-69: '
                  'not less than 300 mm, not less than the smaller column '
                  'dimension, with shear on the concrete alone per 4-2-2-2 '
                  '(eq 4-29) and punching per 4-2-2-3',
              'CLAUSE 6-7-1',
            ),
            ReportShell.row(
              f,
              lang,
              'Bars B',
              '${g.barsB} φ${_f(design.config.footingBarMm, 0)}',
              'no.',
              'at ${_f(g.spacingB, 0)} mm, ${_f(g.asB, 0)} mm²/m against '
                  '${_f(g.asMinTotalMm2, 0)} minimum',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Bars L',
              '${g.barsL} φ${_f(design.config.footingBarMm, 0)}',
              'no.',
              'at ${_f(g.spacingL, 0)} mm, ${_f(g.asL, 0)} mm²/m against '
                  '${_f(g.asMinTotalMm2, 0)} minimum',
              'ARITHMETIC',
            ),
            // Eq [6-59], printed p.6-70. The band is a row, not a footnote:
            // the report prints the spacing the strip is built at, and what
            // uniform would have put there, so the reduction can be read off
            // the page rather than reconstructed.
            if (g.hasBandB)
              ReportShell.row(
                f,
                lang,
                'Band B, central strip',
                '${g.bandBarsB} φ${_f(design.config.footingBarMm, 0)} '
                    '@ ${_f(g.bandSpacingBMm, 0)}',
                'mm',
                'the middle ${_f(g.bandWidthBMm, 0)} mm carries '
                    '${(g.bandShareB * 100).toStringAsFixed(0)}% of the B steel: '
                    '${_f(g.bandSteelBMm2 / g.sizeBM, 0)} mm²/m in the strip '
                    'against ${_f(g.asB, 0)} mm²/m spread evenly, the rest taken '
                    'from the edges, cl 6-7-2-2-5, Eq [6-59], p.6-70',
                'CLAUSE 6-7-2-2-5',
              ),
            if (g.hasBandL)
              ReportShell.row(
                f,
                lang,
                'Band L, central strip',
                '${g.bandBarsL} φ${_f(design.config.footingBarMm, 0)} '
                    '@ ${_f(g.bandSpacingLMm, 0)}',
                'mm',
                'the middle ${_f(g.bandWidthLMm, 0)} mm carries '
                    '${(g.bandShareL * 100).toStringAsFixed(0)}% of the L steel: '
                    '${_f(g.bandSteelLMm2 / g.sizeLM, 0)} mm²/m against '
                    '${_f(g.asL, 0)} mm²/m spread evenly, cl 6-7-2-2-5, Eq [6-59]',
                'CLAUSE 6-7-2-2-5',
              ),
            ReportShell.row(
              f,
              lang,
              'Bar length B / L',
              '${_f(g.barLengthB, 0)} / ${_f(g.barLengthL, 0)}',
              'mm',
              'the cut length the detail needs, before laps (laps are not carried)',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Dowel count',
              '${g.dowelCount}',
              'no.',
              'from the column bars, cl 4-2-5-1-ج, p 4-51',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Dowel anchorage into the footing',
              _f(g.anchorageMm, 0),
              'mm',
              // Two clauses, two subjects: cl 6-7-1 item 5 sizes the CONCRETE
              // (300 mm, the column, shear and punching) and cl 4-2-5-1 (ج)
              // sizes the BAR's embedment (40 phi, Table 4-9). The thickness
              // takes the larger of the two, which is why the dowel term is in
              // the thickness list; the embedment below is the room the footing
              // actually gives the bar.
              '40 φ of cl 4-2-5-1-ج, p.4-51 with Table 4-9 p.4-53 governs; eq '
                  '4-66 (β 0.45 in compression, Table 4-8 p.4-53) gives '
                  '${_f(g.dowelCompressionMm, 0)} mm and only beats the floor '
                  'below about fcu 18. The footing gives '
                  '${_f(g.dowelEmbedAvailableMm, 0)} mm below the column face'
                  '${g.dowelBent ? ', so the dowel is bent and the tail is ${_f(g.dowelTailMm, 0)} mm' : ', so the dowel is straight'}'
                  '. The tension length is ${_f(g.dowelTensionMm, 0)} mm and is '
                  'not needed where the column is in compression',
              'CLAUSE 4-2-5-1-ج',
            ),
            ReportShell.row(
              f,
              lang,
              'Dowel steel / mesh steel',
              '${_f(g.kgDowels, 1)} / ${_f(g.kgMesh, 1)}',
              'kg',
              'the two quantities that are in the total but were never on this page',
              'ARITHMETIC',
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        ReportShell.section(
          f,
          lang,
          'SUMMARY OF THIS MODEL, RECOMPUTED FROM THE ROWS ABOVE',
          [
            ReportShell.row(
              f,
              lang,
              'Footings',
              '${results.length}',
              '',
              '',
              'COUNTED',
            ),
            ReportShell.row(
              f,
              lang,
              'Footing area',
              _f(t.area, 2),
              'm²',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Reinforced concrete',
              _f(t.rc, 3),
              'm³',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Plain concrete',
              _f(t.plain, 3),
              'm³',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Steel',
              _f(t.steel / 1000, 3),
              't',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Excavation',
              _f(t.exc, 2),
              'm³',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Backfill',
              _f(t.back, 3),
              'm³',
              '',
              'ARITHMETIC',
            ),
            ReportShell.row(
              f,
              lang,
              'Formwork',
              _f(t.form, 3),
              'm²',
              '',
              'ARITHMETIC',
            ),
          ],
        ),
      ],
      showDrawing: false,
      drawing: (height) => pw.SizedBox(height: height),
      note:
          'The governing footing is the one whose utilisation is highest. '
          '${thicknessSentence(adoptedMm: g.thicknessMm, governing: g.thicknessGoverns, punchMm: g.depthPunchMm, shearMm: g.depthShearMm, flexureMm: g.depthFlexureMm, anchorageMm: g.anchorageMm, coverMm: design.config.coverMm)} '
          'The dowel count and its compression length are what the column detail '
          'needs and were never on this page before. The summary below is '
          'recomputed from the rows on page one and not copied from anywhere.',
    );
  }
}
