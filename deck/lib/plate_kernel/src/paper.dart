/// Paper, margins and the title block.
library;

import 'scale.dart';

import 'geom.dart';

/// The sheet sizes a plate may be drawn on, in millimetres.
enum PaperSize {
  a0(841, 1189),
  a1(594, 841),
  a2(420, 594),
  a3(297, 420),
  a4(210, 297);

  const PaperSize(this.shortMm, this.longMm);

  /// The short edge, which is the width in portrait.
  final double shortMm;

  /// The long edge, which is the height in portrait.
  final double longMm;

  double get widthMm => shortMm;
  double get heightMm => longMm;

  String get code => name.toUpperCase();
}

/// The language a sheet's own words are printed in.
///
/// The engineer these plates are drawn for reads Arabic, and Arabic is the
/// language this is being built towards. It is not the default yet, and the
/// reason is mechanical: [PdfWriter] prints the standard-14 face and encodes
/// Latin-1, so an Arabic title block prints as empty boxes. Until the writer
/// embeds a font, the default is English and a sheet asked for in Arabic is
/// refused by name rather than printed as squares.
enum PlateLanguage { arabic, english }

/// What the title block prints. A field left null is not printed at all, rather
/// than printed empty.
class TitleBlock {
  /// The composer's own copy: the sheet number and the scale it drew at. The
  /// public constructor has no scale for the same reason this one is private -
  /// the scale has one source, and it is the drawing.
  const TitleBlock._withScale({
    required this.project,
    required this.title,
    required this.sheetNo,
    this.client,
    this.consultant,
    this.subtitle,
    this.scale,
    this.revision,
    this.date,
    this.drawn,
    this.checked,
    this.notes,
    this.language = PlateLanguage.english,
  });

  const TitleBlock({
    required this.project,
    required this.title,
    required this.sheetNo,
    this.client,
    this.consultant,
    this.subtitle,
    this.revision,
    this.date,
    this.drawn,
    this.checked,
    this.notes,
    this.language = PlateLanguage.english,
  }) : scale = null;

  final String project;
  final String title;
  final String sheetNo;

  /// The same block under a different sheet number: the number a plate carries
  /// comes from the register, and a plate split over two sheets takes the
  /// letter with it into its own title block.
  TitleBlock withSheetNo(String number, {String? scaleLabel}) =>
      TitleBlock._withScale(
        project: project,
        title: title,
        sheetNo: number,
        client: client,
        consultant: consultant,
        subtitle: subtitle,
        scale: scaleLabel ?? scale,
        revision: revision,
        date: date,
        drawn: drawn,
        checked: checked,
        notes: notes,
        language: language,
      );
  final String? client;
  final String? consultant;
  final String? subtitle;

  /// The scale as the block prints it.
  ///
  /// Set by the composer, from the scale it actually drew at, and by nothing
  /// else: a caller that could pass one would be a second source, and a block
  /// saying 1:500 over a drawing at 1:20 is worse than a block with no scale,
  /// because the reader trusts it and measures off it.
  final String? scale;
  final String? revision;
  final String? date;
  final String? drawn;
  final String? checked;
  final List<String>? notes;

  /// The language of the block's own field names and of the composer's note.
  final PlateLanguage language;

  /// Every field the block carries, in the order it prints. A field the model
  /// did not give is present and empty, and prints as a ruled line to be filled
  /// in: an invented project name prints, is sent, and is read as fact, while
  /// an empty one is visibly missing.
  /// The height the block needs to print every field at a readable size: a
  /// block that squeezes eleven fields into forty millimetres shrinks the words
  /// that are read most on the sheet.
  double get requiredHeightMm => fields.length * 5.2 + 4;

  Map<String, String> get fields => <String, String>{
    _label('PROJECT'): project,
    _label('TITLE'): title,
    _label('SHEET'): sheetNo,
    _label('CLIENT'): client ?? '',
    _label('CONSULTANT'): consultant ?? '',
    _label('DISCIPLINE'): subtitle ?? '',
    _label('SCALE'): scale == kNotToScale
        ? (language == PlateLanguage.arabic ? 'بدون مقياس' : kNotToScale)
        : scale ?? '',
    _label('REV'): revision ?? '',
    _label('DATE'): date ?? '',
    _label('DRAWN'): drawn ?? '',
    _label('CHECKED'): checked ?? '',
  };

  /// The name the SHEET field prints in this block's language: the emitter
  /// needs it to know which row carries the sheet's number.
  String sheetLabelOf() => _label('SHEET');

  /// The field's name in the block's language.
  String _label(String english) {
    if (language == PlateLanguage.english) return english;
    return const <String, String>{
      'PROJECT': 'المشروع',
      'TITLE': 'العنوان',
      'SHEET': 'الورقة',
      'CLIENT': 'العميل',
      'CONSULTANT': 'الاستشاري',
      'DISCIPLINE': 'التخصص',
      'SCALE': 'المقياس',
      'REV': 'المراجعة',
      'DATE': 'التاريخ',
      'DRAWN': 'الرسم',
      'CHECKED': 'الفحص',
    }[english] ??
        english;
  }
}

/// One sheet of paper: its size, its margins, its drawing area and the corner
/// the title block occupies.
class Paper {
  const Paper({
    required this.size,
    this.landscape,
    this.titleBlockWidthMm = 180,
    this.titleBlockHeightMm = 40,
    double? leftMarginMm,
    double? otherMarginMm,
  }) : _left = leftMarginMm,
       _other = otherMarginMm;

  final PaperSize size;

  /// The orientation the caller asked for: true landscape, false portrait,
  /// null when the caller did not say.
  ///
  /// Null is not a third orientation - it is the absence of one, and the
  /// composer fills it by trying both. A caller who said portrait and got a
  /// landscape sheet had his answer overwritten by a search that was only
  /// meant to run when he had no answer.
  final bool? landscape;

  /// The orientation the paper is drawn at: the stated one, or landscape when
  /// nobody stated one.
  bool get isLandscape => landscape ?? true;
  final double titleBlockWidthMm;
  final double titleBlockHeightMm;

  final double? _left;
  final double? _other;

  /// ISO 5457: 20 mm on the filing edge of A0 and A1, 10 mm everywhere else.
  double get leftMarginMm =>
      _left ?? ((size == PaperSize.a0 || size == PaperSize.a1) ? 20 : 10);

  double get otherMarginMm => _other ?? 10;

  double get widthMm => isLandscape ? size.longMm : size.shortMm;
  double get heightMm => isLandscape ? size.shortMm : size.longMm;

  /// The paper, with the origin at its lower left corner, in paper millimetres.
  BBox get sheetBox => BBox(0, 0, widthMm, heightMm);

  /// The area inside the margins.
  BBox get frameBox => BBox(
    leftMarginMm,
    otherMarginMm,
    widthMm - otherMarginMm,
    heightMm - otherMarginMm,
  );

  /// Where the title block sits: bottom right, inside the frame.
  BBox get titleBlockBox => BBox(
    frameBox.maxX - titleBlockWidthMm,
    frameBox.minY,
    frameBox.maxX,
    frameBox.minY + titleBlockHeightMm,
  );

  /// The area a view may be placed in: inside the frame, above the title block
  /// where the block reaches across, and clear of it entirely.
  BBox get drawingBox {
    final f = frameBox;
    final tb = titleBlockBox;
    return BBox(f.minX, tb.maxY, f.maxX, f.maxY);
  }

  /// The whole area available to the left of the title block, for a plate whose
  /// drawing needs the full height.
  BBox get drawingBoxFullHeight => BBox(
    frameBox.minX,
    frameBox.minY,
    titleBlockBox.minX,
    frameBox.maxY,
  );

  @override
  String toString() => 'Paper(${size.code} ${widthMm.toStringAsFixed(0)}x'
      '${heightMm.toStringAsFixed(0)})';
}
