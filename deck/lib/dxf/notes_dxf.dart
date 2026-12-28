import 'dart:math' as math;

import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The general notes plate: the numbers the set is built to, one line each, with
// where each one came from.
//
// A note with no source in the project is not printed. "All dimensions in mm"
// is true of every sheet this app draws and is not a fact about this building;
// the notes that matter are the grades, the cover and the mix, and each of them
// is on the plate only because the project holds it - with the field it was
// read from beside it, so a man can find the number and change it.
class NotesDxf {
  const NotesDxf({
    required this.notes,
    this.title = 'GENERAL NOTES',
    this.projectName = '',
    this.language = SheetLanguage.english,
    this.date,
  });

  /// The notes, in the order they print: the words, and the project field they
  /// were read from.
  final List<({String text, String source})> notes;

  final String title;
  final String projectName;
  final SheetLanguage language;
  final DateTime? date;

  static const String layerText = 'A-NOTES-TEXT';
  static const String layerRule = 'A-NOTES-RULE';

  DxfDocument build({bool sheet = true}) {
    final DxfDocument doc = DxfDocument(
      title: title,
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    doc.layer(layerText, 7, lineWeightMm: 0.18);
    doc.layer(layerRule, 7, lineWeightMm: 0.13);

    final double textH = 220;
    final double rowH = textH * 2.4;
    double y = 5600;
    doc.text(
      projectName.isEmpty ? title : '$title - $projectName',
      x: 0,
      y: y,
      heightMm: textH * 1.4,
      layer: layerText,
    );
    y -= rowH * 1.4;
    doc.line(0, y + textH, 7600, y + textH, layer: layerRule);
    y -= rowH * 0.4;

    for (int i = 0; i < notes.length; i++) {
      final ({String text, String source}) n = notes[i];
      doc.text(
        '${i + 1}.  ${n.text}',
        x: 0,
        y: y,
        heightMm: textH,
        layer: layerText,
      );
      // The source sits under the note and indented: the note is the fact, the
      // source is where to change it.
      doc.text(
        'from: ${n.source}',
        x: textH * 2,
        y: y - textH * 1.3,
        heightMm: math.max(90, textH * 0.6),
        layer: layerText,
      );
      y -= rowH * 1.7;
    }
    return doc;
  }
}
