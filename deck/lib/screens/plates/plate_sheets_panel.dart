// The plate button the drawing screens drop in.
//
// ADDITION, NOT AN EDIT: no existing screen is touched. A screen that holds the
// designed beams, columns or a slab hands the rows here and this panel draws
// the sheets.
//
// NOT COMPILED WHERE IT WAS WRITTEN: there is no Flutter SDK on the machine
// that wrote it. The app's own build is the verification, and until someone
// builds it this file is a proposal, not a working screen.
//
// The rows are built from the app's own numbers: the span from the model's
// BeamNode.spanM, the section from the design the beams screen already shows
// (design.design.widthMm / depthMm), the bars from that design's bar selection.
// Nothing here types a number of its own.
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../plate_kernel/plate_kernel.dart';

/// The sheets this panel can draw from what a screen holds.
enum PlateKind { beams, columns, slab }

/// One button: draws the plate set and hands the files back to the screen.
///
/// The screen keeps the files: this panel never writes to disk, because where a
/// drawing is saved is the app's decision, not a widget's.
class PlateSheetsButton extends StatefulWidget {
  const PlateSheetsButton({
    super.key,
    required this.kind,
    required this.sheetNo,
    this.beams = const <BeamRow>[],
    this.columns = const <ColumnRow>[],
    this.slab,
    this.revision = 'A',
    this.paper = PaperSize.a1,
    this.onExport,
  });

  final PlateKind kind;
  final String sheetNo;
  final List<BeamRow> beams;
  final List<ColumnRow> columns;
  final SlabRow? slab;
  final String revision;
  final PaperSize paper;

  /// Called with the PDF and DXF of every sheet, or with nothing when the
  /// model could not be drawn.
  final void Function(ExportResult result)? onExport;

  @override
  State<PlateSheetsButton> createState() => _PlateSheetsButtonState();
}

class _PlateSheetsButtonState extends State<PlateSheetsButton> {
  bool _busy = false;

  Future<void> _draw() async {
    setState(() => _busy = true);
    const bridge = PlateBridge();
    final BridgeResult built;
    switch (widget.kind) {
      case PlateKind.beams:
        built = bridge.beamSheet(
          rows: widget.beams,
          sheetNo: widget.sheetNo,
          revision: widget.revision,
        );
      case PlateKind.columns:
        built = bridge.columnSheet(
          rows: widget.columns,
          sheetNo: widget.sheetNo,
          revision: widget.revision,
        );
      case PlateKind.slab:
        final row = widget.slab;
        built = row == null
            ? const BridgeResult(
                refusals: <String>['No slab is open, so there is nothing to draw'],
              )
            : bridge.slabPlate(
                row: row,
                sheetNo: widget.sheetNo,
                revision: widget.revision,
              );
    }
    final ExportResult out = built.ok
        ? const PlateExporter().write(built.plates, size: widget.paper)
        : ExportResult(refusals: built.refusals);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onExport?.call(out);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(out.ok ? 'The sheets are drawn' : 'The sheets were not drawn'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final line in out.lines) Text(line),
              // A refusal names what the model is missing; it is never an
              // empty sheet.
              for (final r in out.refusals) Text(r),
              if (out.ok)
                Text('${out.pdfs.length} PDF, ${out.dxfs.length} DXF'),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: _busy ? null : _draw,
      icon: const Icon(Icons.architecture),
      label: Text(_busy ? 'Drawing...' : 'Draw the sheets'),
    );
  }
}

/// Writes one sheet's files beside the project, when the screen wants them on
/// disk. Kept out of the widget so the widget stays free of file system code.
class PlateFiles {
  const PlateFiles();

  static Uint8List pdf(ExportResult out, int sheet) => out.pdfs[sheet];

  static String dxf(ExportResult out, int sheet) => out.dxfs[sheet];
}
