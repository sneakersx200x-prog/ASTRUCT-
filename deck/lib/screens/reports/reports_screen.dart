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

import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/results/project_reading.dart';
import '../../engine/input/text/language.dart';
import '../../l10n/l10n.dart';
import '../../report/element_summary.dart';
import '../../report/report_inputs.dart';
import '../../report/report_set.dart';
import '../../report/slab_export_button.dart';
import '../../state/app_state.dart';
import '../../widgets/no_project_door.dart';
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

  /// The project's designs, solved once per change of its values.
  ///
  /// `ProjectReading.read` solves every beam line and the whole footing chain,
  /// so it is not run per rebuild: the stamp is the project's own write
  /// revision, the same one the pages that cache a design key on.
  ProjectReading? _reading(Project? p) {
    if (p == null) return null;
    return context.app.reading();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = _project;
    // The building is handed in as well as the stored keys: a panel whose
    // design load lives in the model was read as absent, and the whole set -
    // the cover, the index and the slab sheet - said the project held no
    // design while the slab page was showing one.
    // The designs the project already computed. The set reads them from here
    // rather than claiming the project has none: the column design had every
    // number in it while this page said "the project holds no designs".
    final ProjectReading? reading = _reading(p);
    // The building, for the plate set: a project with a model has shop
    // drawings whether or not a slab design was saved.
    final BuildingModel? model = context.app.model;
    final bool platesReady = model != null && model.beamLines.isNotEmpty;
    // The families the set will carry, from the one list the set itself walks:
    // the page cannot promise a member the file does not have, because both ask
    // ElementFamily the same question.
    //
    // The slab is asked of its own reader, which answers in this frame; the
    // other families are asked of the design chain, which lands a frame later
    // when it runs off the main isolate. Reading only the chain left the page
    // saying "not in the set" over a slab the project holds, and a button that
    // was off for a project it would print.
    final ReportInputs? read = p == null
        ? null
        : ReportInputs.of(p, model: context.app.model);
    final bool slabReady = read?.slab != null && read?.panel != null;
    bool has(ElementFamily f) => f == ElementFamily.slab
        ? slabReady
        : (reading != null && f.presentIn(reading!));
    // A designed family makes the report. The shop drawings do not: a file that
    // carries a cover, an index, a page of not-entered inputs and drawings of a
    // building with no design in it is worse than an empty set, because an
    // empty set is obviously empty and that one looks like work.
    final bool anyMember = ElementFamily.values.any(has);
    // A project with a building and no reading yet: the designs are on their
    // way, off the UI thread. The button waits for them rather than solving
    // them where it stands - the solve is 4,487 ms of a blocked frame, and a
    // press that froze the phone was the hang the reader reported. The slab is
    // read in this frame, so a slab-only project has a member and would
    // otherwise light the button with no design behind it.
    final bool designPending = model != null && reading == null;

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
                NoProjectDoor(
                  reason: tr(
                    'no project is open, so there is nothing to report',
                  ),
                  next: tr(
                    'Step: open a project, or make one, and the document '
                    'is made from its own numbers',
                  ),
                )
              else ...<Widget>[
                // One row per member, from the list the set builds from. The
                // page used to name five members by hand - and printed
                // "Footing sheets: in the set" for a member ReportSet.build
                // never added, while the beams, the caps, the stair and the
                // ties had no row at all. A page that describes a file that was
                // not built is worse than a missing sheet: it is trusted.
                _member(
                  context,
                  t,
                  title: tr('Cover and index'),
                  present: anyMember,
                  reason: anyMember
                      ? tr(
                          'the set opens with the project, the date and a '
                          'line for every member',
                        )
                      : tr(
                          'the project holds no design yet, so there is no '
                          'sheet for the cover to index',
                        ),
                  step: anyMember
                      ? null
                      : tr('Step: open a design page and enter its inputs'),
                ),
                for (final ElementFamily family in ElementFamily.values)
                  _member(
                    context,
                    t,
                    title: tr(_familyName(family)),
                    present: has(family),
                    // A refused family is in the set - it prints a page - but
                    // the row said the family's usual sentence over it, so the
                    // page read as a green row while the file had no stair in
                    // it. The reason is the engine's own, from the same builder
                    // the sheet uses, so the screen and the paper cannot say
                    // two different things.
                    reason: has(family)
                        ? (_familyRefusal(reading, p, family) ??
                              tr(_familyReason(family)))
                        : tr(_familyMissing(family)),
                    step: has(family) ? null : tr(_familyStep(family)),
                  ),
                _member(
                  context,
                  t,
                  title: tr('Shop drawings'),
                  present: platesReady,
                  reason: platesReady
                      ? tr(
                          'the beams plate set, from the same model the plates '
                          'page draws: the schedule and the elevation on one '
                          'sheet, the sections on the next',
                        )
                      : tr(
                          'the project holds no building model yet, so there '
                          'is no plate set to draw',
                        ),
                  step: platesReady
                      ? null
                      : tr('Step: open the building and add a beam line'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE FILE'),
          subtitle: tr(
            'a PDF, written on the phone and handed to its share sheet',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (p != null)
                SlabExportButton(
                  member: 'Report',
                  projectName: p.name,
                  enabled: anyMember && !designPending,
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
              // The reason a button is off belongs on the screen, not in a
              // tooltip a phone cannot hover and not in a toast that leaves. A
              // grey button with no sentence beside it is the silent screen
              // wearing a colour.
              Text(
                designPending
                    ? context.app.designFailed
                        ? tr(
                            'the design stopped - the reason is in the log; '
                            'open the project again',
                          )
                        : tr(
                            'computing the design - the answers arrive when it '
                            'lands',
                          )
                    : anyMember
                    ? tr(
                        'A file written and not shared is still on the phone: '
                        'the path is printed under the button.',
                      )
                    : tr(
                        'The shop drawings are not a report on their own, and '
                        'the button is off until something has been designed.',
                      ),
                style: ts(context, size: 11.5, color: t.faint),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The member's name on the page, in English for the translator to render.
  /// Why a family that is in the set has nothing to print, in the engine's own
  /// words, or null when it designed what the project holds.
  ///
  /// The stair the space refused is the case this exists for: the family is in
  /// the set because it has a sheet, and the sheet is the refusal, so a row
  /// that says "in the set" and nothing else leaves the engineer with a file
  /// that has no stair in it and no reason on the page he is looking at.
  static String? _familyRefusal(
    ProjectReading? reading,
    Project? p,
    ElementFamily family,
  ) {
    if (reading == null || p == null) return null;
    final FamilySheet sheet = family.sheetOf(reading, p, currentLanguage);
    return sheet.refusal;
  }

  static String _familyName(ElementFamily f) => switch (f) {
    ElementFamily.slab => 'Slab sheet',
    ElementFamily.columns => 'Columns',
    ElementFamily.beams => 'Beams',
    ElementFamily.footings => 'Footings',
    ElementFamily.pileCaps => 'Pile caps',
    ElementFamily.stairs => 'Stair',
    ElementFamily.tieBeams => 'Tie beams',
    ElementFamily.walls => 'Walls',
  };

  /// What the sheet carries when it is in the set.
  static String _familyReason(ElementFamily f) => switch (f) {
    ElementFamily.slab => 'the five numbers and the panel, from the project',
    ElementFamily.columns =>
      'one row per column group the frame gave a moment to',
    ElementFamily.beams => 'one row per beam line the model draws',
    ElementFamily.footings => 'one row per pad, sized on the bearing pressure',
    ElementFamily.pileCaps => 'one row per column on a cap',
    ElementFamily.stairs => 'the stair the plan marks, detailed once',
    ElementFamily.tieBeams => 'one row per tie run between the pads',
    ElementFamily.walls => 'one row per wall the plan draws, with its concrete '
        'and its bars',
  };

  /// What is missing, in the words of the input and not of the fix. A family
  /// needs two sentences - what is missing, and what to do about it - and one
  /// sentence doing both tells a reader the fix without telling him the problem.
  static String _familyMissing(ElementFamily f) => switch (f) {
    ElementFamily.slab => 'the project holds no slab section yet',
    ElementFamily.columns => 'the project holds no column design yet',
    ElementFamily.beams => 'the project holds no beam line yet',
    ElementFamily.footings => 'the project holds no footing design yet',
    ElementFamily.pileCaps => 'the project holds no pile cap yet',
    ElementFamily.stairs => 'the plan marks no stair yet',
    ElementFamily.tieBeams => 'the project holds no footing for a tie to join',
    ElementFamily.walls => 'the plan holds no wall yet',
  };

  /// What makes the sheet appear.
  static String _familyStep(ElementFamily f) => switch (f) {
    ElementFamily.slab =>
      'Step: open Slabs, enter the five numbers and the panel',
    ElementFamily.columns => 'Step: open Columns and choose the end case',
    ElementFamily.beams => 'Step: open the building and add a beam line',
    ElementFamily.footings =>
      'Step: open Footings and enter the bearing pressure',
    ElementFamily.pileCaps => 'Step: open Pile caps and state the pile count',
    ElementFamily.stairs => 'Step: open the plan and mark the stair bay',
    ElementFamily.walls => 'Step: open the plan and draw the walls',
    ElementFamily.tieBeams =>
      'Step: open Footings and enter the bearing pressure: the ties are '
          'designed from the pads',
  };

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
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.op(0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  present ? tr('in the set') : tr('not in the set'),
                  style: ts(
                    context,
                    size: 9.5,
                    weight: FontWeight.w700,
                    color: c,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: ts(
                    context,
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: t.text,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(reason, style: ts(context, size: 11.5, color: t.muted)),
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
}
