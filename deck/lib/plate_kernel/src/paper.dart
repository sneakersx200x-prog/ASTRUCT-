/// Paper, margins and the title block.
library;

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

/// What the title block prints. A field left null is not printed at all, rather
/// than printed empty.
class TitleBlock {
  const TitleBlock({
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
  });

  final String project;
  final String title;
  final String sheetNo;
  final String? client;
  final String? consultant;
  final String? subtitle;

  /// The scale as the block prints it: one scale when the sheet has one, a
  /// phrase when its views differ.
  final String? scale;
  final String? revision;
  final String? date;
  final String? drawn;
  final String? checked;
  final List<String>? notes;

  /// Every field the block carries, in the order it prints. A field the model
  /// did not give is present and empty, and prints as a ruled line to be filled
  /// in: an invented project name prints, is sent, and is read as fact, while
  /// an empty one is visibly missing.
  /// The height the block needs to print every field at a readable size: a
  /// block that squeezes eleven fields into forty millimetres shrinks the words
  /// that are read most on the sheet.
  double get requiredHeightMm => fields.length * 5.2 + 4;

  Map<String, String> get fields => <String, String>{
    'PROJECT': project,
    'TITLE': title,
    'SHEET': sheetNo,
    'CLIENT': client ?? '',
    'CONSULTANT': consultant ?? '',
    'DISCIPLINE': subtitle ?? '',
    'SCALE': scale ?? '',
    'REV': revision ?? '',
    'DATE': date ?? '',
    'DRAWN': drawn ?? '',
    'CHECKED': checked ?? '',
  };
}

/// One sheet of paper: its size, its margins, its drawing area and the corner
/// the title block occupies.
class Paper {
  const Paper({
    required this.size,
    this.landscape = true,
    this.titleBlockWidthMm = 180,
    this.titleBlockHeightMm = 40,
    double? leftMarginMm,
    double? otherMarginMm,
  }) : _left = leftMarginMm,
       _other = otherMarginMm;

  final PaperSize size;
  final bool landscape;
  final double titleBlockWidthMm;
  final double titleBlockHeightMm;

  final double? _left;
  final double? _other;

  /// ISO 5457: 20 mm on the filing edge of A0 and A1, 10 mm everywhere else.
  double get leftMarginMm =>
      _left ?? ((size == PaperSize.a0 || size == PaperSize.a1) ? 20 : 10);

  double get otherMarginMm => _other ?? 10;

  double get widthMm => landscape ? size.longMm : size.shortMm;
  double get heightMm => landscape ? size.shortMm : size.longMm;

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
