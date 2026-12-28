// The reports this project can make, as one set.
//
// A report is a set: a cover, an index and the member sheets together. A button
// per member would take the reader back to one file per element, which is the
// state the set exists to end - so there is one export button, and the members
// are listed under it with what each of them is waiting for.
//
// Readiness is the engine's answer and not this page's: ReportSet.readiness
// returns every member the set knows about, ready or not, with the reason. It is
// built from the same ReportInputs the set is built from, so the list this page
// draws and the document it makes cannot disagree.
//
// The DXF plates and the 3D image have no export path in this build: their
// buttons are disabled with that said, because a button that is pressed and then
// fails teaches the reader nothing.
//
// Nothing on this page shows a file path or a system exception. A reader needs
// to know that the file was not written and why, in words; where the app keeps
// its own files is not his question.
import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../report/export_controller.dart';
import '../../report/report_action.dart';
import '../../report/report_set.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, this.project, this.save});

  final Project? project;

  /// Where the file goes. Null is the app's own writer; a test passes one that
  /// answers at once, because the real write is the platform's.
  final Future<ReportSaved> Function({
    required String fileName,
    required Future<List<int>> Function() build,
  })? save;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = widget.project ?? context.app.project;
    final String lang = context.isAr ? 'ar' : 'en';

    if (p == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('REPORTS'),
            child: Text(tr('no project open'), style: ts(context, size: 12, color: t.amber)),
          ),
        ],
      );
    }

    // One call answers "what can this project export", and the set is built
    // from the same reading, so the list and the document cannot disagree.
    final List<MemberReadiness> members =
        ReportSet.readiness(p, lang: lang);
    final bool canMakeSet = members.any((MemberReadiness m) => m.ready);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('REPORTS'),
          subtitle: tr('the sheets this project can make'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ExportButton(
                member: 'Project',
                title: 'The whole project',
                projectName: p.name,
                enabled: canMakeSet,
                reason: canMakeSet ? null : _firstReason(members),
                build: () => ReportSet.build(project: p, lang: lang),
                save: widget.save,
              ),
              const SizedBox(height: 8),
              // The two exports that have no path in this build. Disabled, with
              // the reason, rather than offered and failed.
              _ExportButton(
                member: 'Plates',
                title: 'Plates (DXF)',
                projectName: p.name,
                enabled: false,
                reason: tr('the export path is not built yet'),
              ),
              _ExportButton(
                member: 'Model',
                title: 'A 3D image',
                projectName: p.name,
                enabled: false,
                reason: tr('the export path is not built yet'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE MEMBERS'),
          subtitle: tr('what the set is made of, and what is not ready'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final MemberReadiness m in members)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(m.title, style: ts(context, size: 12.5)),
                          ),
                          Text(
                            m.ready ? tr('ready') : tr('not ready'),
                            style: ts(
                              context,
                              size: 11.5,
                              color: m.ready ? t.muted : t.amber,
                            ),
                          ),
                        ],
                      ),
                      if (!m.ready)
                        Text(
                          m.reason.isEmpty
                              ? tr('readiness is not known to this page')
                              : m.reason,
                          style: ts(context, size: 11.5, color: t.amber),
                        ),
                    ],
                  ),
                ),
              if (members.isEmpty)
                Text(tr('nothing is computed for this project yet'),
                    style: ts(context, size: 12, color: t.amber)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tr('The set is written from the numbers the project holds. A member '
              'that cannot be written says what it is waiting for, and no sheet '
              'is offered for a module the project has not filled in.'),
          style: ts(context, size: 11.5, color: t.faint),
        ),
      ],
    );
  }

  /// The engine's own words for why the set cannot be written, or the plain
  /// sentence when it gave none.
  static String _firstReason(List<MemberReadiness> members) {
    for (final MemberReadiness m in members) {
      if (m.reason.isNotEmpty) return m.reason;
    }
    return tr('nothing is computed for this project yet');
  }
}

/// One export: the button, and what came of pressing it.
///
/// The controller carries the decision; this widget carries the fourth state the
/// controller does not - a file that was written and never handed to the phone -
/// and turns both failures into words instead of a path or an exception.
class _ExportButton extends StatefulWidget {
  const _ExportButton({
    required this.member,
    required this.title,
    required this.projectName,
    required this.enabled,
    this.build,
    this.reason,
    this.save,
  });

  final String member;
  final String title;
  final String projectName;
  final bool enabled;
  final String? reason;
  final Future<List<int>> Function()? build;
  final Future<ReportSaved> Function({
    required String fileName,
    required Future<List<int>> Function() build,
  })? save;

  @override
  State<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<_ExportButton> {
  late ExportController _c;
  bool _shared = true;
  String? _failure;

  @override
  void initState() {
    super.initState();
    _c = _controller();
  }

  ExportController _controller() {
    final ExportController c = ExportController(
      member: widget.member,
      projectName: widget.projectName,
      enabled: widget.enabled,
      build: widget.build ?? () async => <int>[],
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async {
        final Future<ReportSaved> Function({
          required String fileName,
          required Future<List<int>> Function() build,
        }) writer = widget.save ?? ReportAction.save;
        try {
          final ReportSaved saved =
              await writer(fileName: fileName, build: build);
          _shared = saved.shareError == null;
          return saved;
        } catch (e) {
          // The step the writer stopped at is a word the reader can act on; the
          // exception and the path it carries are not shown to him.
          _failure = e is ReportFailure ? e.step : null;
          rethrow;
        }
      },
    );
    c.addListener(_onChange);
    return c;
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(_ExportButton old) {
    super.didUpdateWidget(old);
    // Readiness changes with the project: a controller kept across that change
    // would offer a button for a set that can no longer be written.
    if (old.enabled != widget.enabled || old.projectName != widget.projectName) {
      _c.removeListener(_onChange);
      _c.dispose();
      _c = _controller();
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.dispose();
    super.dispose();
  }

  /// The step the writer stopped at, in words. A step the writer translated is
  /// already the reader's language; anything else is a failure this page has no
  /// sentence for, and it says so rather than showing an exception.
  String _why() {
    final String? step = _failure;
    if (step == null) return tr('an unexpected failure');
    return tr(step);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(tr(widget.title), style: ts(context, size: 12.5)),
              ),
              TextButton(
                onPressed: _c.canRun ? _c.run : null,
                child: Text(tr('Report')),
              ),
            ],
          ),
          if (!widget.enabled)
            Text(
              tr(widget.reason ?? 'readiness is not known to this page'),
              style: ts(context, size: 11.5, color: t.amber),
            )
          else if (_c.state == ExportState.working)
            Text(tr('writing the file'), style: ts(context, size: 11.5, color: t.muted))
          else if (_c.state == ExportState.failed)
            Text(
              '${tr('the file was not written')}: ${_why()}',
              style: ts(context, size: 11.5, color: t.amber),
            )
          else if (_c.state == ExportState.done) ...<Widget>[
            Text(tr('the report is written'), style: ts(context, size: 11.5, color: t.muted)),
            if (!_shared)
              Text(tr('saved, but the phone did not open it'),
                  style: ts(context, size: 11, color: t.amber)),
          ],
        ],
      ),
    );
  }
}
