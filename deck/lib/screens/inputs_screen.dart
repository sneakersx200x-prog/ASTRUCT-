import 'package:flutter/material.dart';

import '../engine/design/aggregate/aggregate_engine.dart';
import '../engine/input/covers/cover_inputs.dart';
import '../engine/input/covers/cover_table.dart' show CoverColumn, CoverGoverns, DesignCover, designCoverOrNull;
import 'package:astruct/l10n/l10n.dart';
import '../engine/input/project/project.dart';
import '../engine/input/project/project_inputs.dart';
import '../engine/input/covers/durability_table.dart';
import '../engine/input/project/crack_section.dart';
import '../engine/input/tools/crack_width.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../design/sheet_field.dart';
import '../engine/input/tools/number_input.dart';
import '../widgets/model_size_field.dart';
import '../widgets/section_card.dart';
import '../widgets/status_chip.dart';
import '../widgets/tag.dart';
import 'inputs/floors_section.dart';
import 'inputs/materials_section.dart';
import 'inputs/soil_section.dart';
import 'inputs/walls_section.dart';
import '../data/models.dart';

/// The inputs, and the two numbers the code derives from them before any design
/// starts: the largest nominal aggregate the beam's own formwork and spacing
/// allow, and which requirement governs the cover.
///
/// Both are clauses with a page, so both carry their source beside the number: a
/// number he cannot trace is a number he has to check himself, and that is the
/// one thing this screen exists to save him.
class InputsScreen extends StatefulWidget {
  const InputsScreen({Key? key, this.inputs}) : super(key: key);

  /// Given in a test, loaded from the phone otherwise.
  final ProjectInputs? inputs;

  @override
  State<InputsScreen> createState() => _InputsScreenState();
}

class _InputsScreenState extends State<InputsScreen> {
  ProjectInputs? _inputs;

  /// The project the page was filled from, and whether it has been filled at
  /// all. The page used to load the first project in the store, which is a
  /// different building as soon as there are two: every number on it then came
  /// from a project the reader was not looking at, and looked right.
  Project? _openProject;
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    if (widget.inputs != null) _inputs = widget.inputs;
  }

  @override
  void didUpdateWidget(InputsScreen old) {
    super.didUpdateWidget(old);
    if (widget.inputs != null && widget.inputs != old.inputs) {
      setState(() => _inputs = widget.inputs);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.inputs != null) return;
    final Project? p = context.app.project;
    if (_filled && identical(p, _openProject)) return;
    _filled = true;
    _openProject = p;
    // No project open is the page's own answer, not a reason to read someone
    // else's: the empty inputs say so, and every card under them says which
    // value it is missing.
    _inputs = p == null
        ? const ProjectInputs.empty()
        : ProjectInputs(
            project: p,
            // The building's own sizes, from the keys the members card writes.
            // `beam/width` and `column/least` were read here and no screen in
            // the app wrote either one: the cover check then ran on 250 and
            // 300, and a column 200 mm wide passed a check that had been asked
            // about a 300 mm one. Zero when the project holds no size, so the
            // card names it as missing instead of checking a placeholder.
            beamWidthMm: (p.maybeNumber('model', 'beamWidthM') ?? 0) * 1000,
            columnLeastDimensionMm:
                (p.maybeNumber('model', 'columnSideM') ?? 0) * 1000,
          );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final ProjectInputs? inputs = _inputs;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double padH = w >= 1100 ? 28 : (w >= 640 ? 20 : 16);
        final double inner = w - padH * 2;

        if (inputs == null) {
          return Center(
            child: Text(
              '...',
              style: ts(context, size: 13, color: t.muted),
            ),
          );
        }

        final AggregateResult beam = computeAggregate(
          AggregateInputs(
            // No call-site default: a size the project does not hold reaches
            // the engine as "not entered", and the checks on it are REVIEW.
            nominalMaxMm: inputs.maybeNumber('cover', 'aggregateSize') ?? 0,
            sizeEntered: inputs.maybeNumber('cover', 'aggregateSize') != null,
            kind: _aggregateTypeOf(inputs.text('cover', 'aggregate', 'carbonate')),
            member: AggregateMember.beam,
            smallestFormworkMm: inputs.beamWidthOf,
            largestBarMm: beamBottomBarMm(inputs),
            // The engine takes a number, so a missing input still reaches it as
            // 0; the screen keeps the null so the row can print an empty field
            // as an empty field. The 0 here is a call argument, not a value.
            clearSpacingMm: inputs.maybeNumber('beam', 'clearSpacing') ?? 0,
          ),
        );
        // The same four checks for the slab member, so the card can print the
        // row that belongs to a slab: one third of the slab thickness. The
        // member is the only difference; every other input is the project's.
        final AggregateResult slab = computeAggregate(
          AggregateInputs(
            nominalMaxMm: inputs.maybeNumber('cover', 'aggregateSize') ?? 0,
            sizeEntered: inputs.maybeNumber('cover', 'aggregateSize') != null,
            kind: _aggregateTypeOf(inputs.text('cover', 'aggregate', 'carbonate')),
            member: AggregateMember.slab,
            slabThicknessMm: inputs.slabThicknessOf,
            smallestFormworkMm: inputs.beamWidthOf,
            largestBarMm: beamBottomBarMm(inputs),
            clearSpacingMm: inputs.maybeNumber('beam', 'clearSpacing') ?? 0,
          ),
        );
        final CoverReadiness covers = coverReadiness(inputs);
        // The fire period the project carries, and the members whose fire row
        // is not transcribed at it. A member whose table row is not read is
        // not a member with no fire requirement: it is a member the app cannot
        // answer for, and the card says so instead of printing a cover that
        // might sit under the code's.
        final num? fireHours =
            (widget.inputs?.project ?? context.app.project)
                ?.value<num>('cover', 'fireHours');
        final bool fireEntered = fireHours != null && fireHours > 0;
        final List<String> unsetChoices = covers.covers.unsetChoices;
        // The cover card's own sentence, built here rather than inside the
        // literal: a call inside a string puts its parentheses and its quote
        // into the sentence the reader never sees.
        final String missingCovers = covers.unset.map(tr).join(' · ');
        final List<String> fireUnread = <String>[
          for (final CoverField f in covers.covers.fields)
            if (fireEntered &&
                f.key != 'footing' &&
                !f.fireValueTranscribed &&
                !f.fireNotPermitted)
              f.key,
        ];
        final GoverningCover governing = coverGoverns(
          fireMm: _fireCoverMm(covers.covers),
          durabilityMm: covers.covers.durabilityCoverMm,
          largestBarMm: inputs.beamWidthOf > 0 ? beamBottomBarMm(inputs) : 0,
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(padH, inner < 640 ? 16 : 22, padH, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _title(context, t, inputs),
              const SizedBox(height: 18),
              _numbers(context, t, inner, beam, governing,
                  fireRefused: covers.covers.anyFireNotPermitted,
                  fireUnread: fireUnread.isNotEmpty,
                  fireHours: fireHours,
                  unsetChoices: unsetChoices),
              const SizedBox(height: 18),
              SectionCard(
                title: 'فحوص الركام',
                subtitle: inputs.maybeNumber('cover', 'aggregateSize') == null
                    ? 'المقاس الاسمي للركام مش مدخل — الفحوص مش محسوبة'
                    : 'الركام الاسمي ${_num(inputs.maybeNumber('cover', 'aggregateSize')!)} مم',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // The size the four checks compare against, typed where its
                    // verdicts are read. `cover/aggregateSize` was read by this
                    // card and by the cover engine, and no screen in the app
                    // wrote it: `sizeEntered` was always false, the engine
                    // turned every check to REVIEW, and the card could never
                    // print a verdict on any project.
                    ModelSizeField(
                      key: const ValueKey<String>('inputs-aggregate-size'),
                      label: tr('Nominal maximum aggregate'),
                      module: 'cover',
                      keyName: 'aggregateSize',
                      factor: 1,
                      project: inputs.project,
                      save: (Project p) => context.app.saveProject(p),
                      onSaved: () => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    _checksTable(context, t, <AggregateCheck>[
                      ...beam.checks,
                      // The slab's own row, third of the slab thickness, which
                      // the engine adds for a slab member and for nothing else.
                      // The card asked for a beam only, so the row was computed
                      // by the engine and reached no screen: the one check that
                      // belongs to the slab was the one check the card could
                      // never print, and the reader had no row saying the slab
                      // thickness was not entered.
                      ...slab.checks.where(
                          (AggregateCheck c) => c.id == 'slab'),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: 'الغطاء',
                subtitle: covers.complete
                    ? 'كل قيم الغطاء موجودة في المشروع'
                    // The names come from the engine in English, as keys; the
                    // card prints them in the reader's language, the same way
                    // every other label on the screen arrives.
                    : 'ناقص: $missingCovers',
                child: _coverTable(context, t, covers.covers, governing,
                    complete: covers.complete, unsetChoices: unsetChoices),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: 'المحارة',
                subtitle: 'الغطا المكافئ: ٠٫٦ من سمك المحارة، والعازل الخفيف بحد أقصى ٢٥ مم — ملاحظة ص ٢-٤١',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (String member, String label) in const <
                        (String, String)>[
                      ('slab', 'Slab'),
                      ('beam', 'Beam'),
                      ('column', 'Column'),
                      ('footing', 'Footing'),
                    ])
                      _plasterRow(context, t, member, label),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SoilSection(
                project: inputs.project,
                onChanged: () {
                  context.app.noteValueWritten();
                  setState(() {});
                },
              ),
              const SizedBox(height: 18),
              FloorsSection(
                project: inputs.project,
                onChanged: () {
                  context.app.noteValueWritten();
                  setState(() {});
                },
              ),
              const SizedBox(height: 18),
              WallsSection(
                project: inputs.project,
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: 18),
              MaterialsSection(
                project: inputs.project,
                onChanged: () {
                  context.app.noteValueWritten();
                  setState(() {});
                },
              ),
              const SizedBox(height: 18),
              Text(
                'الأرقام من محرك الركام على مدخلات المشروع، وكل صف بيقول بنده وصفحته.',
                style: ts(context, size: 12, color: t.muted),
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------- sections

  Widget _title(BuildContext context, AppTokens t, ProjectInputs inputs) {
    final String name = inputs.project?.name ?? 'مفيش مشروع مفتوح';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('المدخلات', style: ts(context, size: 22, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            // The project's name comes from the project now, so it is as long
            // as the reader made it: it takes the room it needs and gives the
            // rest back, instead of pushing the tag off the row at 360.
            Flexible(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: ts(context, size: 13, color: t.muted),
              ),
            ),
            const SizedBox(width: 8),
            Tag(inputs.supplied ? 'من المشروع' : 'مفيش مدخلات'),
          ],
        ),
      ],
    );
  }

  Widget _numbers(
    BuildContext context,
    AppTokens t,
    double inner,
    AggregateResult beam,
    GoverningCover governing, {
    bool fireRefused = false,
    bool fireUnread = false,
    num? fireHours,
    List<String> unsetChoices = const <String>[],
  }) {
    final double? limit = beam.governingLimitMm;
    // The row whose limit *is* the number on the card, not the one with least
    // room left: a card should cite the clause that decided it.
    AggregateCheck? governs;
    if (limit != null) {
      for (final AggregateCheck c in beam.checks) {
        if (c.limitMm != null && (c.limitMm! - limit).abs() < 0.001) {
          governs = c;
          break;
        }
      }
    }
    final Widget a = _figure(
      context,
      t,
      // The number under this label is the code's ceiling, not the size the
      // engineer typed: the checks table below prints the entry. Two quantities
      // under one name read as one value with two answers.
      label: 'أقصى مقاس مسموح للركام',
      value: limit == null ? '—' : _num(limit),
      unit: 'مم',
      source: governs == null
          ? ''
          : '${governs.title} · ${governs.clause} · ${governs.page}',
      state: beam.state,
    );
    // A dash in the fire table is a refusal of the section, not a missing
    // number: a larger cover from another member must not stand in for it.
    final bool refused = fireRefused;
    // A governing cover is only governing over the members it could be read
    // for. While one member's fire row is not transcribed at this period the
    // card prints no number: a full number beside an unread member is the card
    // claiming more than it knows.
    final Widget b = _figure(
      context,
      t,
      label: 'الغطاء الحاكم',
      value: refused
          ? arOf('not permitted')
          : (unsetChoices.isNotEmpty
                ? '—'
                : fireUnread
                ? '—'
                : (governing.requiredMm <= 0
                      ? '—'
                      : _num(governing.requiredMm))),
      unit: refused || fireUnread || unsetChoices.isNotEmpty ? '' : 'مم',
      source: refused
          ? arOf('the fire table prints a dash: this section is not permitted at this rating')
          : unsetChoices.isNotEmpty
          ? trf(
              'the governing cover is not computed: {0} is not set',
              <String>[unsetChoices.map(tr).join(' · ')],
            )
          : fireUnread
          ? trf(
              "the fire table prints no row at {0} h: half an hour takes 100 mm, the one-hour band's cover, as this app's decision",
              <String>[ltrIsolate(_num((fireHours ?? 0).toDouble()))],
            )
          : _governingSource(governing),
      state: refused
          ? CheckState.fail
          : (fireUnread ||
                  unsetChoices.isNotEmpty ||
                  governing.requiredMm <= 0
                ? CheckState.review
                : CheckState.pass),
      chipLabel: refused || governing.requiredMm > 0 ? null : 'مش مطلوب',
    );
    if (inner >= 720) {
      // IntrinsicHeight so the two cards share a height without the Row asking
      // for an infinite one inside a scroll view.
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[Expanded(child: a), const SizedBox(width: 18), Expanded(child: b)],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[a, const SizedBox(height: 12), b],
    );
  }

  Widget _figure(
    BuildContext context,
    AppTokens t, {
    required String label,
    required String value,
    required String unit,
    required String source,
    required CheckState state,
    // A figure whose answer is "nothing is required" is not under review: the
    // number is right and the badge said «مراجعة», which reads as a warning on
    // a correct value. The caller that knows says so here.
    String? chipLabel,
  }) {
    return SectionCard(
      title: label,
      trailing: _chip(state, label: chipLabel),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The number and its unit on one line, and the number shrinking when
          // the pair does not fit. At 360 - the width of his phone - a long
          // value with its unit ran 26 px past the card and the row painted the
          // overflow stripe over the number the reader came to read. The unit
          // keeps its size; the number is the part that gives.
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    style: ts(context, size: 34, weight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(unit, style: ts(context, size: 13, color: t.muted)),
            ],
          ),
          if (source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(source, style: ts(context, size: 11.5, color: t.faint)),
          ],
        ],
      ),
    );
  }

  Widget _checksTable(
      BuildContext context, AppTokens t, List<AggregateCheck> checks) {
    final List<Widget> rows = <Widget>[];
    for (final AggregateCheck c in checks) {
      // The reason is the sentence the reader came for, so it gets the card's
      // whole width on its own line. Beside the title and the pair it was
      // squeezed into a column two words wide: «المقاس الاسمي للركام مش مدخل،
      // فمفيش مقاس يتقارن بالحد 38 مم» came out as seven lines.
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _chip(c.state),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.title, style: ts(context, size: 13)),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    c.missingInput || c.limitMm == null ? '—' : _pair(c),
                    style: ts(context, size: 12.5),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${c.clause} · ${c.page}',
                    style: ts(context, size: 10.5, color: t.faint),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                // The engine says which concrete the row is about; the word
                // for it is the reader's language and lives here.
                c.prestressed == null
                    ? c.reason
                    : '${c.reason} '
                          '${tr(c.prestressed! ? 'prestressed' : 'reinforced')}',
                style: ts(context, size: 11.5, color: t.muted, height: 1.45),
              ),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }

  Widget _coverTable(
    BuildContext context,
    AppTokens t,
    CoverInputs c,
    GoverningCover g, {
    bool complete = true,
    List<String> unsetChoices = const <String>[],
  }) {
    Widget row(
      String what,
      String value, {
      bool governs = false,
      bool belowFloor = false,
    }) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(what, style: ts(context, size: 12.5))),
              // A cover under the environment's own floor is not a cover the
              // code allows, whatever the fire clause says. The row carries the
              // word beside the number: the check existed and nothing printed
              // it, so a slab at 15 under a condition that asks 20 read as a
              // finished row.
              if (belowFloor) ...<Widget>[
                Tag('المدخل أقل من أرضية البيئة', color: t.rose),
                const SizedBox(width: 8),
              ],
              if (governs) ...<Widget>[const Tag('حاكم'), const SizedBox(width: 8)],
              Text(value, style: ts(context, size: 12.5, color: t.muted)),
            ],
          ),
        );
    // The section list is the control that answers this card, and the message
    // below points at it rather than at a page the reader has to find.
    final FocusNode sectionFocus = FocusNode();
    // The rows print the cover each member is designed with, not the number
    // typed beside it: the design cover is the greater of the typed value,
    // table 4-13 for the project's section, the largest bar and the fire clause
    // at the project's fire period. A card that printed the typed 25 while the
    // beam was designed at the fire clause's 30 showed a correct field above a
    // number that never moved with it.
    final Project? project = widget.inputs?.project ?? context.app.project;
    final ProjectInputs pi = ProjectInputs(project: project);
    final ExposureSection? section = projectExposureSection(project);
    final double fcu = project?.value<num>('slab', 'fcu')?.toDouble() ?? 0;
    // The environment tables (2-21) to (2-23) ask for a cover of their own, and
    // it is a floor beside the fire clause's, not a second check: a member
    // designed at 25 under a condition that asks 60 is a member designed short.
    // The condition is one choice for the building, so every member reads the
    // same row; what differs per member is the prestressed column, which the
    // table prints separately.
    final DurabilityCondition? condition = projectDurabilityCondition(project);
    final bool prestressed =
        project?.value<String>('cover', 'prestressed') == 'yes';
    final double durabilityMm =
        condition?.coverMm(prestressed: prestressed) ?? 0;
    // No exposure section: no cover. The card used to print the typed number
    // raised to nothing - a cover table 4-13 allows for section 1 at f_cu > 25
    // and for nothing else - so a section-3 building read a number 5 mm short
    // of its own and nothing said so. The read is the one that answers null,
    // and the card says what to do about it.
    DesignCover? designOf(String key, CoverColumn column, double typed, double bar) =>
        designCoverOrNull(
          typedMm: typed,
          section: section,
          column: column,
          fcu: fcu,
          largestBarMm: bar,
          fireMm: designFireMm(pi, key),
          durabilityMm: durabilityMm,
        );
    final DesignCover? slab = designOf(
      'slab',
      CoverColumn.wallsAndSolidSlabs,
      c.slabMm,
      project?.value<num>('slab', 'barDia')?.toDouble() ?? 0,
    );
    final DesignCover? beam = designOf(
      'beam',
      CoverColumn.general,
      c.beamMm,
      project == null ? 0 : beamBottomBarMm(pi),
    );
    final DesignCover? column = designOf('column', CoverColumn.general, c.columnMm, 16);
    final DesignCover? footing = designOf('footing', CoverColumn.general, c.footingMm, 16);
    // The fire period the project carries, and the members whose fire row is
    // not transcribed at it.
    final num? fireHours = project?.value<num>('cover', 'fireHours');
    final bool fireEntered = fireHours != null && fireHours > 0;
    bool unread(String key) {
      if (!fireEntered) return false;
      for (final CoverField f in c.fields) {
        if (f.key == key) {
          // The footing has no fire row in these tables at any period, so a
          // missing row there is not a row the app failed to read.
          return key != 'footing' &&
              !f.fireValueTranscribed &&
              !f.fireNotPermitted;
        }
      }
      return false;
    }
    // The environment's own floor, per member, from `belowAbsoluteMinimum`.
    // The floor is the durability cover the tables (2-21) to (2-23) print for
    // the project's condition, and zero when the project has stated none.
    bool belowFloor(String key) {
      for (final CoverField f in c.fields) {
        if (f.key == key) return f.belowAbsoluteMinimum;
      }
      return false;
    }

    final List<String> unreadLabels = <String>[
      if (unread('slab')) 'بلاطة',
      if (unread('beam')) 'كمرة',
      if (unread('column')) 'عمود',
      if (unread('footing')) 'قاعدة',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // A cover the project has not set is not a cover. The card's subtitle
        // names what is missing; the rows print a dash, not the app's opening
        // numbers dressed as the engineer's.
        // The fire row of a member at this period, or nothing when the table
        // is not transcribed there. A member with no row is a dash: printing
        // its typed cover would be a number the code does not back.
        row('بلاطة',
            complete && !unread('slab') && slab != null
                ? '${_num(slab.mm)} مم'
                : '—',
            belowFloor: complete && !unread('slab') && belowFloor('slab'),
            governs: complete &&
                !unread('slab') &&
                slab != null &&
                (slab.governs == CoverGoverns.fire ||
                    slab.governs == CoverGoverns.durability)),
        row(
          'كمرة',
          complete && !unread('beam') && beam != null
              ? '${_num(beam.mm)} مم'
              : '—',
          belowFloor: complete && !unread('beam') && belowFloor('beam'),
          governs: complete &&
              !unread('beam') &&
              beam != null &&
              (beam.governs == CoverGoverns.fire ||
                  beam.governs == CoverGoverns.durability),
        ),
        row('عمود',
            complete && !unread('column') && column != null
                ? '${_num(column.mm)} مم'
                : '—',
            belowFloor: complete && !unread('column') && belowFloor('column'),
            governs: complete &&
                !unread('column') &&
                column != null &&
                (column.governs == CoverGoverns.fire ||
                    column.governs == CoverGoverns.durability)),
        row('قاعدة',
            complete && !unread('footing') && footing != null
                ? '${_num(footing.mm)} مم'
                : '—',
            belowFloor: complete && !unread('footing') && belowFloor('footing'),
            governs: complete &&
                !unread('footing') &&
                footing != null &&
                (footing.governs == CoverGoverns.fire ||
                    footing.governs == CoverGoverns.durability)),
        if (section == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    tr('no exposure section is defined: the cover is read from '
                        'table 4-13 through it, and the app does not choose one'),
                    style: ts(context, size: 11.5, color: t.muted),
                  ),
                ),
                TextButton(
                  onPressed: sectionFocus.requestFocus,
                  child: Text(tr('Choose the section')),
                ),
              ],
            ),
          )
        else if (unsetChoices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              trf(
                'the rows these choices move claim no cover: {0} is not set',
                <String>[unsetChoices.map(tr).join(' · ')],
              ),
              style: ts(context, size: 11.5, color: t.muted),
            ),
          )
        else if (unreadLabels.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              trf(
                "the fire table prints no row at {0} h for {1}: half an hour takes 100 mm, the one-hour band's cover, as this app's decision",
                <String>[
                  ltrIsolate(_num((fireHours ?? 0).toDouble())),
                  unreadLabels.join(' · '),
                ],
              ),
              style: ts(context, size: 11.5, color: t.muted),
            ),
          ),
        // The fire period is not shown until the project can hold it: a row
        // that prints the code's fallback reads as a number the engineer
        // entered, and he cannot change it. It comes back with the field that
        // writes `cover/fireHours`.
        const SizedBox(height: 12),
        // The exposure section of Table 4-11: the classification the crack
        // width is held to. It is a property of the environment, so it lives
        // here once and every beam reads it - not a dropdown on each beam.
        // It is not the carbonation class above, and it is not derived from a
        // cover: the two are different tables of the code.
        // The cover itself, per member: the tables say what the environment
        // asks for, and the design reads `cover/<member>`. No screen wrote
        // those four keys, so a project with the section chosen was still
        // refused for a cover nobody could enter - the columns first of all.
        // The table's number is the hint and the project's is the field.
        CoverMemberFields(onChooseSection: sectionFocus.requestFocus),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          // The door the card's cover row opens: table 4-13 reads the cover
          // through the exposure section, and this is the control that sets it.
          key: const ValueKey<String>('cover-section'),
          focusNode: sectionFocus,
          initialValue: projectExposureSection(context.app.project)?.name ?? '',
          isDense: true,
          decoration: InputDecoration(
            labelText: tr('Exposure condition, Table 4-11'),
            isDense: true,
          ),
          items: <DropdownMenuItem<String>>[
            DropdownMenuItem<String>(
              value: '',
              // Through the dictionary: a literal here is Arabic on an English
              // page, and it never moves with the language.
              child: Text(tr('not set')),
            ),
            for (final ExposureSection s in ExposureSection.values)
              DropdownMenuItem<String>(
                value: s.name,
                // The section is a section and the limit is a width. One
                // line holding both read as «2 · 0.20 mm» - two values in one
                // slot, the first of them not a measurement at all.
                child: Text(
                  tr('Section {0}').replaceAll('{0}', ltrIsolate('${s.number}')),
                ),
              ),
          ],
          // The section is what the four covers are read through, so choosing
          // it is the moment they exist: one write, through the one place that
          // writes them, and a project that never had a cover has one from the
          // table the moment he answers. Without this a project made before the
          // question was asked stayed refused after he answered it.
          onChanged: (String? v) async {
            await context.app.writeValue(
                'cover', kCrackSectionKey, (v ?? '').isEmpty ? null : v);
            final Project? p = context.app.project;
            if (p != null && ensureProjectCover(p)) {
              await context.app.saveProject(p);
            }
            if (mounted) setState(() {});
          },
        ),
        // The limit the section sets, on its own line and labelled as a limit:
        // it is a width, not part of the section's name.
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 4),
          child: Text(
            projectExposureSection(context.app.project) == null
                ? ''
                : tr('the limit {0}').replaceAll(
                    '{0}',
                    ltrIsolate(
                      '${projectExposureSection(context.app.project)!.wMaxMm.toStringAsFixed(2)} mm',
                    ),
                  ),
            style: ts(context, size: 11.5, color: t.muted),
          ),
        ),
        const SizedBox(height: 12),
        // The durability condition of tables (2-21) to (2-23). A third table
        // and a third question: table 4-11 above is the crack width a member
        // may show, the fire table is the fire, and this one is the
        // environment the concrete has to survive - carbonation, chlorides,
        // sea water. The engine reads `cover/durabilityCondition` and takes
        // the greatest of the three covers; until this row existed nothing on
        // any screen wrote the key, so the engine read a condition no project
        // had chosen and the third cover was silently absent.
        _choice(
          context,
          t,
          label: 'Durability condition, tables 2-21 to 2-23',
          key: kDurabilityConditionKey,
          options: <String, String>{
            for (final DurabilityCondition c in kDurabilityConditions)
              c.id: c.id,
          },
        ),
        const SizedBox(height: 12),
        // The three choices the fire rows read, each with a "not set" state.
        // Before them the app answered with its own defaults - carbonate,
        // continuous, reinforced - and the card printed the number those
        // defaults give as though the building had chosen them. A siliceous
        // slab asks five millimetres more at two hours, so the default was
        // the light direction, and it was silent.
        _choice(
          context,
          t,
          label: 'Aggregate',
          key: 'aggregate',
          options: const <String, String>{
            'siliceous': 'siliceous',
            'carbonate': 'carbonate or medium weight',
          },
        ),
        const SizedBox(height: 10),
        _choice(
          context,
          t,
          label: 'Beam support',
          key: 'beamSupport',
          options: const <String, String>{
            'continuous': 'continuous',
            'simply': 'simply supported',
          },
        ),
        const SizedBox(height: 10),
        _choice(
          context,
          t,
          label: 'Prestressing',
          key: 'prestressed',
          options: const <String, String>{
            'no': 'reinforced',
            'yes': 'prestressed',
          },
        ),
        const SizedBox(height: 12),
        // The fire period: the second requirement the cover has to satisfy
        // beside the table's cell. It is a property of the building - the
        // period its members are rated for - so it lives here once with the
        // clause and the three tables it selects between, and every member
        // reads it. Before this field the design took the cover module's
        // fallback of two hours, a number nobody entered, and printed it as
        // though it were the project's.
        DropdownButtonFormField<double>(
          // The project the card was handed, when a caller hands it one: a
          // page shown for a project must print that project's period, not the
          // one the app happens to have open.
          initialValue: (widget.inputs?.project ?? context.app.project)
              ?.value<num>('cover', 'fireHours')
              ?.toDouble(),
          isDense: true,
          decoration: InputDecoration(
            labelText: tr('Fire period (hours)'),
            helperText: tr('clause 2-4-4-3-2, tables 2-25, 2-26 and 2-28'),
            isDense: true,
          ),
          items: <DropdownMenuItem<double>>[
            const DropdownMenuItem<double>(
              value: null,
              child: Text('مش محدد'),
            ),
            for (final double h in _firePeriods)
              DropdownMenuItem<double>(
                value: h,
                child: Text(ltrIsolate('${h}')),
              ),
            // A project that holds a period outside the tables' columns keeps
            // its own value in the field. Without this item the dropdown finds
            // no match for the stored value and the page throws before it
            // draws: the screen would rather show a period it has no row for
            // than fall over on one.
            if (_storedFireHours(widget.inputs?.project ?? context.app.project) !=
                    null &&
                !_firePeriods.contains(
                  _storedFireHours(widget.inputs?.project ?? context.app.project),
                ))
              DropdownMenuItem<double>(
                value: _storedFireHours(
                  widget.inputs?.project ?? context.app.project,
                ),
                child: Text(
                  trf(
                    '{0} — the tables print no row for it',
                    <String>[
                      ltrIsolate(
                        _num(
                          _storedFireHours(
                                widget.inputs?.project ?? context.app.project,
                              ) ??
                              0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          // Written where every member reads it. A cleared field is cleared,
          // not two: the design then takes no fire floor and says so.
          onChanged: (double? v) =>
              context.app.writeValue('cover', 'fireHours', v),
        ),
      ],
    );
  }

  /// One of the three choices a fire row reads, with "not set" first: the
  /// project holds no value until the engineer picks one, and the card says
  /// which member's row is silent because of it.
  Widget _choice(
    BuildContext context,
    AppTokens t, {
    required String label,
    required String key,
    required Map<String, String> options,
  }) {
    final Project? p = widget.inputs?.project ?? context.app.project;
    final String? stored = p?.value<String>('cover', key);
    return DropdownButtonFormField<String>(
      initialValue: stored,
      isDense: true,
      // The closed field is 360 minus the card's padding wide, and the cover's
      // labels are sentences: without this the chosen one keeps its intrinsic
      // width and the row throws 110 px over the edge. Expanded, the label gets
      // the field's width and says the whole name on the line it has.
      isExpanded: true,
      decoration: InputDecoration(
        labelText: tr(label),
        helperText: stored == null ? tr('not set') : null,
        isDense: true,
      ),
      items: <DropdownMenuItem<String>>[
        DropdownMenuItem<String>(
          value: null,
          child: Text(tr('not set')),
        ),
        for (final MapEntry<String, String> o in options.entries)
          DropdownMenuItem<String>(
            value: o.key,
            child: Text(tr(o.value), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (String? v) {
        context.app.writeValue('cover', key, v);
        setState(() {});
      },
    );
  }


  /// One member's plaster: the type the note reads and the thickness it
  /// multiplies into the equivalent cover. Both lived in the engine and
  /// neither was on a screen, so `plasterEquivalentMm` was zero on every
  /// project and the cover comparison counted a plaster the workbook counts.
  Widget _plasterRow(
      BuildContext context, AppTokens t, String member, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _choice(
            context,
            t,
            label: '${tr('Plaster')} · ${tr(label)}',
            key: '${member}PlasterType',
            options: const <String, String>{
              'none': 'no plaster',
              'cementMortar': 'cement mortar',
              'lightweightInsulating': 'lightweight insulating',
            },
          ),
          const SizedBox(height: 6),
          ModelSizeField(
            key: ValueKey<String>('inputs-$member-plaster'),
            // No hint: the list above says "not chosen", and this box beside
            // its مم already reads as empty. The word here would vanish on the
            // first keystroke.
            showHint: false,
            label: tr('the plaster thickness'),
            module: 'cover',
            keyName: '${member}Plaster',
            factor: 1,
            project: widget.inputs?.project ?? context.app.project,
            save: (Project p) => context.app.saveProject(p),
            onSaved: () => setState(() {}),
          ),
        ],
      ),
    );
  }

  /// The periods جداول ٢-٢٥ و٢-٢٦ و٢-٢٨ print: one, one and a half, two, three
  /// and four hours. Half an hour is a column of the column table only, so it
  /// is not offered here; the card reads it when a project holds it.
  static const List<double> _firePeriods = <double>[1, 1.5, 2, 3, 4];

  static double? _storedFireHours(Project? p) =>
      p?.value<num>('cover', 'fireHours')?.toDouble();

  Widget _chip(CheckState s, {String? label}) {
    if (label != null) {
      return StatusChip(status: CheckStatus.ok, label: label, compact: true);
    }
    if (s == CheckState.pass) {
      return StatusChip(status: CheckStatus.ok, label: 'مطابق', compact: true);
    }
    if (s == CheckState.fail) {
      return StatusChip(status: CheckStatus.fail, label: 'مش مطابق', compact: true);
    }
    return StatusChip(status: CheckStatus.review, label: 'مراجعة', compact: true);
  }
}

/// The table the governing cover came from, beside the requirement it met.
String _governingSource(GoverningCover g) {
  if (g.governing.isEmpty) return '';
  for (final CoverContributor c in g.contributors) {
    if (c.what == g.governing) return '${c.what} · ${c.source}';
  }
  return g.governing;
}

String _num(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// The pair on a check row, in the reader's order: what is asked for, then what
/// is available.
///
/// The order is one rule, but it does not put the same field first on the two
/// kinds of row. A ceiling asks the value to stay under its limit, so the value
/// is what is asked for and it comes first. A floor asks for a minimum, so the
/// minimum comes first and the value he has is what is available. Printing the
/// same fields in the same order on both prints a failing floor as a passing
/// row: «25 / 30» on a row whose sentence says 25 is less than the 30 required.
///
/// The isolate is the other half. The page is Arabic, and a plain "20 / 38" in a
/// right-to-left paragraph is laid out right to left - the slash between two
/// numbers takes the paragraph's direction - so the pair prints backwards. One
/// first-strong isolate pins it to a single left-to-right run, the same way
/// CheckRow pins its value.
String _pair(AggregateCheck c) {
  final String asked = _num(c.atMost ? c.actualMm : c.limitMm!);
  final String available = _num(c.atMost ? c.limitMm! : c.actualMm);
  return '\u2066$asked / $available\u2069';
}

AggregateType _aggregateTypeOf(String name) => AggregateType.values.firstWhere(
  (AggregateType a) => a.name == name,
  orElse: () => AggregateType.carbonate,
);

double _fireCoverMm(CoverInputs c) {
  // The fire table's cover, from the tables themselves. This used to return the
  // beam cover the engineer typed, which is the input, not the requirement: the
  // fire rows never reached the card, so a project could show a governing cover
  // below what جدول ٢-٢٥ / ٢-٢٦ / ٢-٢٨ asks and still read as satisfied.
  return c.governingFireMinimumMm;
}

/// The cover each member is designed at, as four fields.
///
/// The card above prints what the tables ask for; these are what the project
/// holds, and they are what every design reads (`cover/column`, `cover/beam`,
/// `cover/slab`, `cover/footing`). Until this existed no screen in the app wrote
/// any of the four: the tables' number was printed, the design asked for the
/// project's, and the columns were refused for a cover the engineer had no way
/// to enter.
class CoverMemberFields extends StatefulWidget {
  const CoverMemberFields({super.key, this.onChooseSection});

  /// The door to the exposure section, which is the control below the four
  /// fields on this card. A project that was made before the section was a
  /// question has no cover and cannot have one - the table has no entry
  /// without it - so the card says that here and hands the reader the door
  /// instead of a number.
  final VoidCallback? onChooseSection;

  /// The four members the designs read, with the sentence each field is
  /// labelled by. One list, so a member added to the design is added here once.
  static const List<(String, String)> members = <(String, String)>[
    ('column', 'the cover the column is designed at'),
    ('beam', 'the cover the beam is designed at'),
    ('slab', 'the cover the slab is designed at'),
    ('footing', 'the cover the footing is designed at'),
  ];

  @override
  State<CoverMemberFields> createState() => _CoverMemberFieldsState();
}

class _CoverMemberFieldsState extends State<CoverMemberFields> {
  final Map<String, TextEditingController> _c = <String, TextEditingController>{};
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p = context.app.project;
    if (identical(_loadedFor, p)) return;
    _loadedFor = p;
    for (final (String key, String _) in CoverMemberFields.members) {
      final double? v = p?.maybeNumber('cover', key);
      _c[key] = TextEditingController(text: v == null ? '' : _plain(v));
    }
  }

  /// A number with no trailing zeros: 25, not 25.0. The field is a number the
  /// engineer typed, and it reads back the way he typed it.
  static String _plain(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toString();

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _write(String key, String raw) async {
    final Project? p = context.app.project;
    if (p == null) return;
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear('cover', key);
    } else {
      p.setValue('cover', key, v);
    }
    context.app.noteValueWritten();
    await context.app.saveProject(p);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Project? project = context.app.project;
    // The state the app can no longer produce and the files on his phone still
    // hold: a project made before the exposure section was asked. Nothing is
    // written on open - a cover the app chooses is a cover nobody entered - so
    // the card says what is missing, where it is set, and that the design
    // refuses until it is.
    final bool neverAsked = project != null &&
        projectExposureSection(project) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (neverAsked)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    tr('This project was made before the exposure section was '
                        'asked: the cover is read from Table 4-13 through it, '
                        'so it is set here once. Choose the section and the '
                        'four covers are written from the table - the app does '
                        'not choose a number for you'),
                    style: ts(context, size: 11.5, color: context.tokens.amber),
                  ),
                ),
                if (widget.onChooseSection != null)
                  TextButton(
                    key: const ValueKey<String>('cover-choose-section'),
                    onPressed: widget.onChooseSection,
                    child: Text(tr('Choose the section')),
                  ),
              ],
            ),
          ),
        for (final (String key, String label) in CoverMemberFields.members)
          SheetField(
            // The id the required-inputs card carries: `cover.column` opens
            // this field and not the card's first box.
            key: ValueKey<String>('cover-$key'),
            label: tr(label),
            unit: 'mm',
            hint: tr('not stated'),
            controller: _c[key] ?? TextEditingController(),
            onChanged: (String raw) => _write(key, raw),
          ),
      ],
    );
  }
}
