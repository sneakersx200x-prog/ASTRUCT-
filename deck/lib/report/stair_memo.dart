// The design calculation memo: Arabic, A4, and every number traced.
//
// The memo is where a sentence has room. The sheets carry the clause number and
// the page; this carries the sentence behind them, the assumptions kept apart
// from the project data, and the arithmetic in the order it was done. Where the
// clause has not arrived, the cell prints a dash and the register says so at the
// bottom - a memo that fills a gap with a plausible number is worse than one
// that says the number is missing.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'arabic_shape.dart';
import 'report_fonts.dart';
import 'stair_sheet.dart';

class StairMemo {
  const StairMemo({required this.d, required this.revision, required this.date});

  final StairSheetData d;
  final String revision;
  final String date;

  static String _n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 1);

  /// One Arabic paragraph, shaped before it is written: a letter takes its form
  /// from its neighbours, and the writer would otherwise set the sentence
  /// left to right.
  static pw.Widget ar(ReportFonts f, String text, {double size = 9.5,
      bool bold = false}) => pw.Directionality(
    textDirection: pw.TextDirection.rtl,
    child: pw.Text(
      shapeArabic(text),
      style: pw.TextStyle(
        font: bold ? f.bold : f.arabic,
        fontSize: size,
        lineSpacing: 3,
      ),
    ),
  );

  static pw.Widget heading(ReportFonts f, String text) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 10, bottom: 4),
    child: ar(f, text, size: 12, bold: true),
  );

  /// A row of the memo's tables: the item, the value, the unit, and where the
  /// number came from.
  static pw.TableRow row(ReportFonts f, String item, String value,
      String unit, String source) => pw.TableRow(
    children: [
      for (final (text, align) in [
        (item, pw.TextAlign.right),
        (value, pw.TextAlign.center),
        (unit, pw.TextAlign.center),
        (source, pw.TextAlign.right),
      ])
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 3),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text(
              shapeArabic(text),
              textAlign: align,
              style: pw.TextStyle(font: f.arabic, fontSize: 8.5),
            ),
          ),
        ),
    ],
  );

  static pw.TableRow head(ReportFonts f) => pw.TableRow(
    decoration: const pw.BoxDecoration(color: PdfColors.grey300),
    children: [
      for (final label in ['البند', 'القيمة', 'الوحدة', 'المصدر'])
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 3),
          child: pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Text(
              shapeArabic(label),
              style: pw.TextStyle(font: f.bold, fontSize: 9),
            ),
          ),
        ),
    ],
  );

  pw.Document build(ReportFonts f) {
    final doc = pw.Document(title: 'مذكرة حسابات سلم');
    final s = d.space;
    final r = d.design;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ar(f, 'مذكرة حسابات التصميم الإنشائي — سلم خرساني مسلح',
                size: 14, bold: true),
            pw.SizedBox(height: 2),
            ar(f, 'مراجعة $revision — $date — المشروع: ${d.project.name}',
                size: 9),
            pw.Divider(),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(children: [
              ar(f, 'صفحة', size: 8),
              pw.SizedBox(width: 4),
              pw.Text('${context.pageNumber} / ${context.pagesCount}',
                  style: pw.TextStyle(font: f.latin, fontSize: 8)),
            ]),
            ar(f, 'كل رقم في المذكرة دي من محرك التطبيق، ومفيش رقم مكتوب بالإيد.',
                size: 8),
          ],
        ),
        build: (context) => [
          heading(f, '١. الافتراضات مقابل بيانات المشروع'),
          ar(f,
              'المشروع ده تجريبي بالكامل، وكل بياناته افتراضية ومكتوبة كده على '
              'كل لوحة. الأرقام اللي جاية من محرك التطبيق مفصولة عن الافتراضات '
              'اللي اخترتها أنا، والجدولين تحت بيفرّقوا بينهم.'),
          pw.SizedBox(height: 6),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'ارتفاع الدور', _n(d.storeyMm), 'mm', 'بيانات المشروع'),
              row(f, 'الفتحة المتاحة', '${_n(d.spaceInput.openingLengthMm)} × '
                  '${_n(d.spaceInput.openingWidthMm)}', 'mm', 'بيانات المشروع'),
              row(f, 'الفتحة المطلوبة', '${_n(s.requiredLengthMm)} × '
                  '${_n(s.requiredWidthMm)}', 'mm', 'حل المساحة'),
              row(
                f,
                'الحكم: المتاحة ناقص المطلوبة',
                '${(d.spaceInput.openingLengthMm - s.requiredLengthMm)
                    .toStringAsFixed(0)} × '
                '${(d.spaceInput.openingWidthMm - s.requiredWidthMm)
                    .toStringAsFixed(0)}',
                'mm',
                s.fits ? 'كافية' : 'ناقصة',
              ),
              row(f, 'عرض القلبة', _n(d.widthMm), 'mm', 'بيانات المشروع'),
              row(f, 'سماكة القلبة', _n(d.waistMm), 'mm', 'افتراض'),
              row(f, 'الغطاء', _n(d.coverMm), 'mm', 'افتراض'),
              row(f, 'الخرسانة', 'C${_n(d.input.fcu ?? 30)}', 'MPa',
                  'افتراض'),
              row(f, 'الحديد', 'B${_n(d.input.fy ?? 420)}', 'MPa', 'افتراض'),
              row(f, 'الحمل الحي', _n(d.input.liveKnm2), 'kN/m2', 'افتراض'),
              row(f, 'التشطيبات', _n(d.input.finishesKnm2), 'kN/m2', 'افتراض'),
            ],
          ),

          heading(f, '٢. الهندسة اللي المحرك حلها'),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'عدد القوائم للدور', '${s.risersTotal}', '—',
                  'من ارتفاع الدور'),
              row(f, 'توزيعها على القلبتين',
                  s.risersPerFlight.join(' + '), '—', 'سقف 14 قائمة'),
              row(f, 'القائمة', _n(s.riserMm), 'mm', 'ارتفاع ÷ عدد'),
              row(f, 'النائمة', _n(s.treadMm), 'mm', 'معادلة الراحة'),
              row(f, '2R + T', _n(s.comfortMm), 'mm', 'معادلة الراحة'),
              row(f, 'النائمات للقلبة', '${s.goingsPerFlight}', '—',
                  'القوائم − 1'),
              row(f, 'بحر القلبة', _n(d.runMm), 'mm', 'نائمات × نائمة'),
              row(f, 'البسطة الوسطية', _n(d.landingMm), 'mm',
                  'أربع نائمات أو عرض القلبة'),
              row(f, 'الفتحة', _n(s.requiredLengthMm), 'mm',
                  'بحر + بسطة واحدة'),
              row(f, 'العرض الكلي', _n(d.overallWidthMm), 'mm',
                  'قلبتان + فاصل'),
              row(f, 'الميل', s.slopeDeg.toStringAsFixed(2), 'deg',
                  'atan(قائمة/نائمة)'),
              row(f, 'صافي الارتفاع', _n(s.headroomMm), 'mm',
                  'الدور − السماكة المائلة − التشطيبات'),
            ],
          ),
          ar(f,
              'الفتحة = بحر القلبة + بسطة واحدة، لأن بسطة الدور جزء من بلاطة '
              'الدور. مجموع بصمة السلم في المبنى = بحر + بسطتين، والفرق بينهم '
              'بسطة واحدة بالظبط.'),

          heading(f, '٣. الأحمال والعزوم'),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.2),
              1: pw.FlexColumnWidth(1.4),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              head(f),
              row(f, 'الوزن الذاتي', r.selfWeightKnm2.toStringAsFixed(2),
                  'kN/m2', 'السماكة المكافئة'),
              row(f, 'الحمل الميت الكلي', r.deadKnm2.toStringAsFixed(2),
                  'kN/m2', 'ذاتي + تشطيبات'),
              row(f, 'الحمل التصميمي', r.factoredKnm2.toStringAsFixed(2),
                  'kN/m2', 'معاملات الأحمال'),
              row(f, 'البحر الفعّال', r.spanM.toStringAsFixed(2), 'm',
                  'الفتحة + العمق'),
              row(f, 'العزم', r.momentKnmPerM.toStringAsFixed(2), 'kN.m/m',
                  'بحر بسيط الإسناد'),
              row(f, 'العمق الفعّال', _n(r.effectiveDepthMm), 'mm',
                  'السماكة − الغطاء − نصف القطر'),
              row(f, 'التسليح المطلوب', _n(r.asRequired), 'mm2/m',
                  'معادلة القطاع المستطيل'),
              row(f, 'الحد الأدنى', _n(r.asMinPerMetreMm2), 'mm2/m',
                  'بند الحد الأدنى'),
              row(f, 'التسليح المستخدم', _n(r.asProvided), 'mm2/m',
                  'القطر والمسافة'),
              row(f, 'المسافة', _n(r.spacingMm), 'mm', 'من المساحة'),
              row(f, 'التوزيع', _n(r.distribution), 'mm2/m', 'بند التوزيع'),
            ],
          ),

          heading(f, '٤. سجل البنود'),
          ar(f,
              'كل بند كودي في المذكرة دي لازم ييجي بنصه ورقم الصفحة والطبعة. '
              'الخانات اللي مكتوب فيها شرطة لسه بندها ما وصلش، ومش هتتكتب من '
              'الذاكرة ولا من طبعة تانية. اللوحات الستة مش بتتسلّم وفيها خانة '
              'بند فاضية.'),
          pw.SizedBox(height: 4),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(2.4),
              1: pw.FlexColumnWidth(1.0),
              2: pw.FlexColumnWidth(1.0),
              3: pw.FlexColumnWidth(2.2),
            },
            children: [
              head(f),
              row(f, 'السماكة الأدنى', '6-2-1-3-2', 'ص.6-7',
                  'اتقرأ على الورق'),
              row(f, 'تصميم القطاع للعزم', '6-2-1-3', 'ص.6-7',
                  'اتقرأ على الورق'),
              for (final item in [
                'الحد الأدنى للتسليح',
                'فحص القص',
                'الغطاء الخرساني',
                'أطوال التثبيت',
                'أطوال التراكب',
                'أقطار الثني والخطافات',
                'الهبوط والتشققات',
                'أحمال السلالم',
                '6-8-1-1 (مستخدم في التفصيل)',
              ])
                row(f, item, '—', '—', 'لسه متحققش'),
            ],
          ),
        ],
      ),
    );
    return doc;
  }
}
