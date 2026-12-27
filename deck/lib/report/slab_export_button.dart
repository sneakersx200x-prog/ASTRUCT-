import 'dart:io';

import 'package:flutter/material.dart';

import 'report_action.dart';

/// One button that makes the report and hands it to the phone.
///
/// The deck's report had a builder and no button: `ReportBuild.slabSheet` could
/// make a PDF in a test, and nothing in the running app called it. A screen that
/// wants its report adds one line:
///
/// ```dart
/// SlabExportButton(
///   member: 'Slab',
///   projectName: project.name,
///   build: () => ReportBuild.slabSheet(...),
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
  bool _working = false;
  String? _error;
  String? _saved;

  Future<void> _run() async {
    setState(() {
      _working = true;
      _error = null;
      _saved = null;
    });
    try {
      final ReportSaved saved = await ReportAction.save(
        fileName: ReportAction.fileName(widget.member, widget.projectName),
        directory: widget.directory,
        share: widget.share,
        build: widget.build,
      );
      if (!mounted) return;
      setState(() => _saved = saved.path);
      widget.onSaved?.call(saved);
    } on ReportFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FilledButton.tonalIcon(
          onPressed: widget.enabled && !_working ? _run : null,
          icon: _working
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text(widget.label),
        ),
        if (_saved != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _saved!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}
