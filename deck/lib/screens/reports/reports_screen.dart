// The reports page: what the project's document contains, and the button that
// makes it.
//
// The set is built by `ReportSet.build`, which reads the project and nothing
// else - not a screen's controllers, which hold what that screen happened to
// have in memory. This page therefore does not build a document of its own: it
// asks the set what the project can supply, prints every member the set will
// carry, names every module it will not, and hands the same call to the button.
//
// A module the set cannot carry is printed with the reason it cannot. The list
// of what is missing is the useful half of this page: a report that quietly
// leaves out the columns reads as a set that has no columns.
import 'package:flutter/material.dart';

import '../../engine/input/project/project.dart';
import '../../engine/input/text/language.dart';
import '../../l10n/l10n.dart';
import '../../report/report_inputs.dart';
import '../../report/report_set.dart';
import '../../report/slab_export_button.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, this.project});

  final Project? project;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Project? get _project => widget.project ?? context.app.project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = _project;
    final ReportInputs? read = p == null ? null : ReportInputs.of(p);
    final bool slabReady = read?.slab != null && read?.panel != null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('REPORTS'),
          subtitle: tr('the document this project makes'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (p == null)
                _line(
                  context,
                  t,
                  tr('no project is open, so there is nothing to report'),
                  tr('Step: open a project, or make one, and the document is '
                      'made from its own numbers'),
                )
              else ...<Widget>[
                _member(
                  context,
                  t,
                  title: tr('Cover and index'),
                  present: slabReady,
                  reason: slabReady
                      ? tr('the set opens with the project, the date and a '
                          'line for every member')
                      : tr('the project holds no saved design, so there is no '
                          'sheet for the cover to index'),
                  step: slabReady
                      ? null
                      : tr('Step: open Slabs, enter the five numbers and the '
                          'panel, and the report is built from them'),
                ),
                _member(
                  context,
                  t,
                  title: tr('Slab sheet'),
                  present: slabReady,
                  reason: slabReady
                      ? tr('the five numbers and the panel, from the project')
                      : _slabReason(context, read),
                  step: slabReady
                      ? null
                      : tr('Step: open Slabs, enter the five numbers and the '
                          'panel, and the report is built from them'),
                ),
                _member(
                  context,
                  t,
                  title: tr('Shop drawings'),
                  present: false,
                  reason: tr('no plate set has been laid out for this project, '
                      'and this build hands the set no pages from the composer'),
                  step: tr('No step here: the wiring is missing in this build, '
                      'not in the project'),
                ),
                _member(
                  context,
                  t,
                  title: tr('Column, beam and footing sheets'),
                  present: false,
                  reason: tr('the project holds no designs for them: each '
                      'screen designs from its own inputs and does not save the '
                      'result'),
                  step: tr('No step here: the set has no reader for those '
                      'designs in this build'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE FILE'),
          subtitle:
              tr('a PDF, written on the phone and handed to its share sheet'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (p != null)
                SlabExportButton(
                  member: 'Report',
                  projectName: p.name,
                  enabled: slabReady,
                  label: tr('Make the report'),
                  build: () => ReportSet.build(
                    project: p,
                    lang: currentLanguage,
                  ),
                )
              else
                Text(
                  tr('Nothing to make until a project is open.'),
                  style: ts(context, size: 12, color: t.muted),
                ),
              const SizedBox(height: 8),
              Text(
                tr('The button is off while the set would be a cover over no '
                    'sheets. A file written and not shared is still on the '
                    'phone: the path is printed under the button.'),
                style: ts(context, size: 11.5, color: t.faint),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Why the slab sheet is not in the set: the reader's sentence, then the
  /// engine's own answer.
  ///
  /// The engine names the keys the project does not hold - `fcu`, `spanM` - and
  /// those are the names on the Slabs page, so they are printed as they came
  /// rather than translated into a second vocabulary for the same field.
  String _slabReason(BuildContext context, ReportInputs? read) {
    final String why = read?.absent['slab'] ?? '';
    if (why.isEmpty) {
      return tr('the project holds no slab section yet');
    }
    return trf('the project does not hold these yet: {0}', <String>[why]);
  }

  Widget _member(
    BuildContext context,
    AppTokens t, {
    required String title,
    required bool present,
    required String reason,
    String? step,
  }) {
    final Color c = present ? t.ok : t.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.op(0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  present ? tr('in the set') : tr('not in the set'),
                  style:
                      ts(context, size: 9.5, weight: FontWeight.w700, color: c),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: ts(context,
                      size: 12.5, weight: FontWeight.w600, color: t.text),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child:
                Text(reason, style: ts(context, size: 11.5, color: t.muted)),
          ),
          // The line a reader can act on. A reason that says why the sheet is
          // missing and not what makes it appear is half an answer: the reader
          // knows the set is short and still does not know what to do. Where
          // there is no step - the wiring is missing in this build, not in the
          // project - the line says that instead of inventing one.
          if (step != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(step, style: ts(context, size: 11, color: t.faint)),
            ),
        ],
      ),
    );
  }

  /// One state line and one step line: the page says what it is waiting for and
  /// what to do about it.
  Widget _line(BuildContext context, AppTokens t, String reason, String step) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(reason, style: ts(context, size: 12.5, color: t.text)),
        const SizedBox(height: 4),
        Text(step, style: ts(context, size: 12, color: t.muted)),
      ],
    );
  }
}
