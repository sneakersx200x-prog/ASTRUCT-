import 'dart:io';

import 'package:flutter/material.dart';

import 'export_controller.dart';
import 'report_action.dart';

/// One button that makes the report and hands it to the phone.
///
/// The deck's report had a builder and no button: the sheet builders could make
/// a PDF in a test, and nothing in the running app called them. The document is
/// made by `ReportSet.build` - one entry point for the whole report - and a
/// screen that wants it adds one line:
///
/// ```dart
/// SlabExportButton(
///   member: 'Slab',
///   projectName: project.name,
///   build: () => ReportSet.build(project: project, lang: lang),
/// )
/// ```
///
/// The button owns the three states a man can see - idle, working, and what came
/// of it - and it prints the failure's own words rather than "something went
/// wrong": a report that did not come out is a thing he will try again, and the
/// second attempt is only better if the first said where it stopped.
class SlabExportButton extends StatefulWidget {
  const SlabExportButton({
    super.key,
    required this.member,
    required this.projectName,
    required this.build,
    this.enabled = true,
    this.label = 'Report',
    this.onSaved,
    this.directory,
    this.share = true,
  });

  /// The member the sheet is about - `Slab`, `Beam` - and the project it belongs
  /// to. Together they are the file's name, which is the name a man looks for
  /// later.
  final String member;
  final String projectName;

  /// The sheet builder: the bytes, from the engine's own numbers.
  final Future<List<int>> Function() build;

  /// False when there is nothing to report - no project, no computed result.
  /// The button is then disabled rather than hidden: a control that comes and
  /// goes is a control a man stops looking for.
  final bool enabled;

  final String label;

  /// Told the path when the file is written, so a screen can say where it went.
  final void Function(ReportSaved saved)? onSaved;

  /// Where to write. Null means the app's own documents folder, which is what a
  /// screen leaves it as; a test passes a folder it can look in.
  final Directory? directory;

  /// Whether the phone's share sheet opens after the file is written. True is
  /// what a screen wants - a file nothing opens is a file nobody has - and false
  /// is what a test wants, because the sheet is the platform's, not the app's.
  final bool share;

  @override
  State<SlabExportButton> createState() => _SlabExportButtonState();
}

class _SlabExportButtonState extends State<SlabExportButton> {
  late ExportController _c;

  @override
  void initState() {
    super.initState();
    _c = _controller();
    _c.addListener(_onChange);
  }

  ExportController _controller() => ExportController(
        member: widget.member,
        projectName: widget.projectName,
        enabled: widget.enabled,
        build: widget.build,
        // The write is the platform's, and the directory and the share sheet are
        // the two things a test cannot have: they are passed through here.
        save: ({
          required String fileName,
          required Future<List<int>> Function() build,
        }) async {
          final ReportSaved saved = await ReportAction.save(
            fileName: fileName,
            directory: widget.directory,
            share: widget.share,
            build: build,
          );
          widget.onSaved?.call(saved);
          return saved;
        },
      );

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FilledButton.tonalIcon(
          onPressed: _c.canRun ? _c.run : null,
          icon: _c.state == ExportState.working
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text(widget.label),
        ),
        if (_c.path != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _c.path!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (_c.message != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _c.message!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}
