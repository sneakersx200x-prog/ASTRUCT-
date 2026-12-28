import 'package:flutter/material.dart';

import '../engine/input/project/project.dart';
import '../engine/input/project/project_export.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../state/export_file.dart';
import '../state/project_import.dart';
import '../state/project_store.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// Getting his projects out of the phone, and back in.
///
/// This is the one thing that survives losing the signing key: an app replaced
/// by a file signed with a different key has to be removed first, and removing
/// it takes every project with it. So the file leaves before that can happen.
///
/// The export carries every project whole - the same maps the app writes to
/// disk - and the import asks before it replaces anything already on the phone.
class ProjectTransfer extends StatefulWidget {
  const ProjectTransfer({
    super.key,
    this.store,
    this.save = exportOut,
    this.pick = pickExport,
    this.now,
  });

  /// The phone's projects. Left out, it is the app's own store.
  final ProjectStore? store;

  /// Where the file goes. A test passes its own so the flow can be read without
  /// a phone.
  final Future<ExportResult> Function(String name, String text) save;
  final Future<PickedText> Function() pick;

  /// The clock the file name is made from, so a test can name the file.
  final DateTime? now;

  @override
  State<ProjectTransfer> createState() => ProjectTransferState();
}

class ProjectTransferState extends State<ProjectTransfer> {
  bool _busy = false;
  String _message = '';
  bool _failed = false;

  ProjectStore get _store => widget.store ?? context.app.store;

  String get _stamp {
    final DateTime at = widget.now ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)}-${two(at.hour)}${two(at.minute)}';
  }

  /// What the last attempt came to, for a test that reads the state.
  String get message => _message;

  Future<void> _exportAll() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
      _failed = false;
    });
    final bool ar = context.isAr;
    final List<Project> projects = await _store.list();
    if (!mounted) return;
    if (projects.isEmpty) {
      setState(() {
        _busy = false;
        _failed = true;
        _message = uiText('There is no project to export.', ar: ar);
      });
      return;
    }
    final String text = encodeAll(projects, at: widget.now);
    final ExportResult result =
        await widget.save('astruct-projects-$_stamp.json', text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !result.ok;
      _message = switch (result.place) {
        ExportPlace.downloads => uiTextf(
            '{0} projects saved in Downloads/ASTRUCT.', <String>['${projects.length}'],
            ar: ar,
          ),
        ExportPlace.shared => uiTextf(
            '{0} projects handed to the share sheet.', <String>['${projects.length}'],
            ar: ar,
          ),
        ExportPlace.failed => uiText(
            'The file could not be written. Nothing was exported.',
            ar: ar,
          ),
      };
    });
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
      _failed = false;
    });
    final bool ar = context.isAr;
    final PickedText picked = await widget.pick();
    if (!mounted) return;
    if (picked.cancelled) {
      setState(() => _busy = false);
      return;
    }
    if (picked.text == null) {
      setState(() {
        _busy = false;
        _failed = true;
        _message = uiText('The file could not be read.', ar: ar);
      });
      return;
    }
    final ExportRead read = decodeExport(picked.text!);
    if (!read.ok) {
      setState(() {
        _busy = false;
        _failed = true;
        // The reason is printed, not swallowed: "the import failed" is not
        // something anyone can act on.
        _message = uiTextf('This is not a project file: {0}',
            <String>[read.failure!.sentence], ar: ar);
      });
      return;
    }
    final List<Project> existing = await _store.list();
    if (!mounted) return;
    final ImportPlan plan = planImport(read.projects!, existing);
    if (plan.needsConfirmation) {
      final bool go = await _ask(plan, ar);
      if (!mounted || !go) {
        setState(() => _busy = false);
        return;
      }
    }
    final ImportOutcome out = await applyImport(_store, plan);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !out.ok;
      _message = out.ok
          ? uiTextf(
              '{0} added, {1} replaced, {2} came in under a new name.',
              <String>['${out.added}', '${out.replaced}', '${out.renamed}'],
              ar: ar,
            )
          : out.failures.join(' · ');
    });
  }

  /// The question, before a byte is written.
  ///
  /// It says how many projects already on the phone would be replaced, and how
  /// many of those files are older than what is here - because an older file
  /// that replaces a newer one is how a night's work disappears.
  Future<bool> _ask(ImportPlan plan, bool ar) async {
    final int replaced =
        plan.steps.where((ImportStep s) => s.action == ImportAction.replaced).length;
    final int named =
        plan.steps.where((ImportStep s) => s.action == ImportAction.named).length;
    final int older = plan.clashes
        .where((ImportStep s) => !s.incomingIsNewer)
        .length;
    final bool? answer = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(uiText('Replace projects on this phone?', ar: ar),
            style: ts(c, size: 15, weight: FontWeight.w700)),
        content: Text(
          <String>[
            if (replaced > 0)
              uiTextf('{0} projects on this phone have the same id and would be replaced.',
                  <String>['$replaced'], ar: ar),
            if (older > 0)
              uiTextf('{0} of those files are older than the copy on the phone.',
                  <String>['$older'], ar: ar),
            if (named > 0)
              uiTextf('{0} have the same name as another project and would come in as a second copy.',
                  <String>['$named'], ar: ar),
          ].join('\n'),
          style: ts(c, size: 12.5),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(uiText('Cancel', ar: ar)),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(uiText('Replace', ar: ar)),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // One under the other, each the width of the sheet: side by side they
        // broke the two labels into three lines each on a phone, and a button
        // that reads "صدّر / كل ال / مشاريع" is a button nobody reads.
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _busy ? null : _exportAll,
            child: Text(uiText('Export all projects', ar: ar),
                style: ts(context, size: 12.5)),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _busy ? null : _import,
            child: Text(uiText('Import projects', ar: ar),
                style: ts(context, size: 12.5)),
          ),
        ),
        if (_message.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _message,
            style: ts(context, size: 11.5, color: _failed ? t.rose : t.green),
          ),
        ],
      ],
    );
  }
}
