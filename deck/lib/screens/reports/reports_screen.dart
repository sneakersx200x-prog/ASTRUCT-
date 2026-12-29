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

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/results/project_reading.dart';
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

  ProjectReading? _cachedReading;
  int? _cachedStamp;

  /// The project's designs, solved once per change of its values.
  ///
  /// `ProjectReading.read` solves every beam line and the whole footing chain,
  /// so it is not run per rebuild: the stamp is the project's own write
  /// revision, the same one the pages that cache a design key on.
  ProjectReading? _reading(Project? p) {
    final BuildingModel? model = context.app.model;
    if (p == null || model == null) return null;
    final int stamp = context.app.valueRevision.value * 31 +
        context.app.revision.value;
    if (_cachedStamp == stamp && _cachedReading != null) return _cachedReading;
    final ProjectReading reading = ProjectReading.read(project: p, model: model);
    _cachedStamp = stamp;
    _cachedReading = reading;
    return reading;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = _project;
    // The building is handed in as well as the stored keys: a panel whose
    // design load lives in the model was read as absent, and the whole set -
    // the cover, the index and the slab sheet - said the project held no
    // design while the slab page was showing one.
    final ReportInputs? read =
        p == null ? null : ReportInputs.of(p, model: context.app.model);
    final bool slabReady = read?.slab != null && read?.panel != null;
    // The designs the project already computed. The set reads them from here
    // rather than claiming the project has none: the column design had every
    // number in it while this page said "the project holds no designs".
    final ProjectReading? reading = _reading(p);
    // The building, for the plate set: a project with a model has shop
    // drawings whether or not a slab design was saved.
    final BuildingModel? model = context.app.model;
    final bool platesReady = model != null && model.beamLines.isNotEmpty;
    final bool columnsReady =
        reading?.columns?.groups.any((ColumnGroupResult g) => g.active) ??
            false;
    final bool footingsReady =
        reading?.footings?.results.isNotEmpty ?? false;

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
                  present: platesReady,
                  reason: platesReady
                      ? tr('the beams plate set, from the same model the plates '
                          'page draws: the schedule and the elevation on one '
                          'sheet, the sections on the next')
                      : tr('the project holds no building model yet, so there '
                          'is no plate set to draw'),
                  step: platesReady
                      ? null
                      : tr('Step: open the building and add a beam line'),
                ),
                // One member per family. "Columns and footings" in one row
                // answered for the columns and said nothing about the
                // footings: a member that is half present is a claim the set
                // cannot keep.
                _member(
                  context,
                  t,
                  title: tr('Column sheets'),
                  present: columnsReady,
                  reason: columnsReady
                      ? tr('the column design the project computed, one sheet '
                          'per group')
                      : tr('the project holds no column design yet: open '
                          'Columns, state the end case, and the sheets follow'),
                  step: columnsReady
                      ? null
                      : tr('Step: open Columns and choose the end case'),
                ),
                _member(
                  context,
                  t,
                  title: tr('Footing sheets'),
                  present: footingsReady,
                  reason: footingsReady
                      ? tr('the footing design the project computed, one sheet '
                          'per footing')
                      : tr('the project holds no footing design yet: open '
                          'Footings and enter the bearing pressure'),
                  step: footingsReady
                      ? null
                      : tr('Step: open Footings and enter the bearing pressure'),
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
                  enabled: slabReady || platesReady,
                  label: tr('Make the report'),
                  build: () => ReportSet.build(
                    project: p,
                    lang: currentLanguage,
                    reading: reading,
                    // The same building the reading was taken from, so the
                    // panel's load and the sheets that print it come from one
                    // run and not from a stored copy.
                    model: context.app.model,
                    plates: platesReady
                        ? (fonts) => ReportSet.platePages(
                              model: model!,
                              project: p,
                              fonts: fonts,
                            )
                        : null,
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
