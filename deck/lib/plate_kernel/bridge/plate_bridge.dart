/// The bridge between the app's model and the plate kernel.
///
/// The app hands over rows it already holds, the bridge returns sheets or
/// refuses and names the row that could not be drawn. A row with a number
/// missing draws a sheet that lies, so the refusal is the result.
///
/// Nothing here imports Flutter: the screens call it, it does not call them.
library;

import 'dart:typed_data';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/stair_quantities.dart' show stairSpaceInputFor;
import '../../engine/design/schedule/bar_schedules.dart'
    show landingSupportOf, slabCoverMmFor, wallElementSchedule;
import '../../engine/design/stair/stair_detailing.dart'
    show StairDetail, StairDetailer;
import '../../engine/design/stair/stair_engine.dart' show StairInput;
import '../../engine/design/stair/stair_space.dart'
    show StairSpaceInput, StairSpaceResult, StairSpaceSolver;
import '../../engine/design/walls/wall_engine.dart' show WallDesign;
import '../../engine/design/walls/walls_for_model.dart' show wallDesignsForModel;
import '../../engine/design/walls/walls_inputs_of.dart';
import '../../engine/input/project/project.dart';
import '../plate_kernel.dart';
import '../src/generators/stair_plate.dart' show StairPlate;
import '../src/generators/stair_plate_notes.dart' show stairViewsWithNotes;
import '../../engine/input/project/crack_section.dart';
import 'stair_notes.dart';
import '../src/geom.dart';

/// One beam as the app's model states it. Millimetres throughout.
class BeamRow {
  const BeamRow({
    required this.mark,
    required this.spanMm,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.stirrupDiameterMm,
    required this.stirrupSpacingMm,
    required this.stirrupLegs,
    required this.bottomBars,
    this.topBarsSupport = const <BeamBarSet>[],
    this.topBarsMidspan = const <BeamBarSet>[],
    this.topBarLengthMm = 0,
  });

  final String mark;
  final double spanMm, widthMm, depthMm, coverMm;
  final double stirrupDiameterMm, stirrupSpacingMm;
  final int stirrupLegs;
  final List<BeamBarSet> bottomBars, topBarsSupport, topBarsMidspan;
  final double topBarLengthMm;

  /// What this row cannot draw, named. Empty means it can be drawn.
  List<String> get missing => <String>[
        if (spanMm <= 0) 'span',
        if (widthMm <= 0) 'width',
        if (depthMm <= 0) 'depth',
        if (coverMm <= 0) 'cover',
        if (stirrupDiameterMm <= 0) 'stirrup diameter',
        if (stirrupSpacingMm <= 0) 'stirrup spacing',
        if (stirrupLegs <= 0) 'stirrup legs',
        if (bottomBars.isEmpty) 'bottom bars',
      ];
}

/// One column as the app's model states it.
class ColumnRow {
  const ColumnRow({
    required this.mark,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.bars,
    required this.tieDiameterMm,
    required this.tieSpacingMm,
    required this.tieLegs,
    this.storeyHeightMm = 0,
  });

  final String mark;
  final double widthMm, depthMm, coverMm;
  final List<ColumnBarSet> bars;
  final double tieDiameterMm, tieSpacingMm;
  final int tieLegs;
  final double storeyHeightMm;

  List<String> get missing => <String>[
        if (widthMm <= 0) 'width',
        if (depthMm <= 0) 'depth',
        if (coverMm <= 0) 'cover',
        if (bars.isEmpty) 'main bars',
        if (tieDiameterMm <= 0) 'tie diameter',
        if (tieSpacingMm <= 0) 'tie spacing',
        if (tieLegs <= 0) 'tie legs',
      ];
}

/// One slab panel as the app's model states it.
class SlabRow {
  const SlabRow({
    required this.mark,
    required this.shortSpanMm,
    required this.longSpanMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.bars,
    this.openings = const <SlabOpening>[],
    this.supports = const <SlabSupport>[],
  });

  final String mark;
  final double shortSpanMm, longSpanMm, thicknessMm, coverMm;
  final List<SlabBarLine> bars;
  final List<SlabOpening> openings;
  final List<SlabSupport> supports;

  List<String> get missing => <String>[
        if (shortSpanMm <= 0) 'short span',
        if (longSpanMm <= 0) 'long span',
        if (thicknessMm <= 0) 'thickness',
        if (coverMm <= 0) 'cover',
        if (bars.isEmpty) 'bar rows',
      ];
}

/// What the bridge gives back: the plates, or why it gave none.
class BridgeResult {
  const BridgeResult({
    this.plates = const <BridgePlate>[],
    this.refusals = const <String>[],
  });

  final List<BridgePlate> plates;

  /// One line per thing that could not be drawn, naming the element.
  final List<String> refusals;

  bool get ok => refusals.isEmpty && plates.isNotEmpty;

  /// Every refusal as the user reads it: one line, one element.
  String get message => refusals.join('\n');
}

/// The headings a beam schedule prints, in printed millimetres.
/// The beam schedule's columns.
///
/// TOP is two columns, not one: a beam carries support steel over its supports
/// and may carry none at mid-span, and a single TOP column printed the support
/// steel under a heading the section read as the span's.
const beamScheduleColumns = <ScheduleColumn>[
  ScheduleColumn('MARK', 18),
  ScheduleColumn('SIZE', 22),
  ScheduleColumn('TOP AT SUPPORT', 34),
  ScheduleColumn('TOP AT SPAN', 28),
  ScheduleColumn('BOTTOM', 30),
  ScheduleColumn('STIRRUPS', 26),
];

const columnScheduleColumns = <ScheduleColumn>[
  ScheduleColumn('MARK', 20),
  ScheduleColumn('SIZE', 24),
  ScheduleColumn('MAIN BARS', 40),
  ScheduleColumn('TIES', 34),
  ScheduleColumn('COVER', 20),
];

/// The headings a footing schedule prints.
const List<ScheduleColumn> footingScheduleColumns = <ScheduleColumn>[
  ScheduleColumn('MARK', 18),
  ScheduleColumn('SIZE mm', 26),
  ScheduleColumn('THICK', 16),
  ScheduleColumn('BARS X', 34),
  ScheduleColumn('BARS Y', 34),
];

/// Builds the plates the app asks for, refusing by name.
class PlateBridge {
  const PlateBridge();

  /// Beam schedule with one typical beam drawn. A sheet per set, not per beam.
  BridgeResult beamSheet({
    required List<BeamRow> rows,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    String? typicalMark,
    PlateLanguage language = PlateLanguage.english,
  }) {
    final refusals = <String>[
      for (final r in rows)
        if (r.missing.isNotEmpty)
          'Beam ${r.mark}: no ${r.missing.join(', no ')} in the model',
    ];
    if (refusals.isNotEmpty) return BridgeResult(refusals: refusals);

    // One sheet per section. A building's beams are not one beam: this
    // reference building designs at 250x450, 250x500 and 250x600, and a sheet
    // that draws one of them under a schedule listing all three is a sheet a
    // fixer reads the wrong depth off. A section is read on site on its own,
    // and nobody carries a second sheet to see a beam's depth.
    //
    // The numbers follow the register's convention for a plate with parts: the
    // first section keeps the plate's number, the rest take it with a letter
    // (S-08, S-08b, S-08c), the way S-03A and S-03B name two footings plates.
    // A number the register does not hold is refused here rather than printed
    // on an empty sheet.
    final Map<String, List<BeamRow>> bySection = <String, List<BeamRow>>{};
    for (final BeamRow r in rows) {
      final String key = '${r.widthMm.round()}x${r.depthMm.round()}';
      (bySection[key] ??= <BeamRow>[]).add(r);
    }
    final List<String> sections = bySection.keys.toList();
    if (sections.length > 26) {
      // The letters run out at z, and a plate numbered past the alphabet is a
      // plate whose number nobody can find in the register.
      return BridgeResult(refusals: <String>[
        'The beams come in ${sections.length} sections: the register numbers '
            'one sheet per section with a letter, and there are 26 of them',
      ]);
    }
    // Three plates, split by the kind of drawing and not by the section. A
    // building's four beam sections are four rows of one schedule, four
    // elevations on one sheet, and the details of a typical beam on one sheet.
    // A sheet per section is eight sheets for the same steel, and the man who
    // wants to compare two sections side by side cannot.
    //
    // The numbers follow the register's own convention: the plate keeps its
    // number and its parts take a letter (S-08, S-08A, S-08B). A number the
    // register does not hold is refused here rather than printed on an empty
    // sheet.
    final List<String> numbers = <String>[
      sheetNo,
      '${sheetNo}A',
      '${sheetNo}B',
    ];
    for (final String number in numbers) {
      final String? refusal = PlateRegister.refusalFor(number);
      if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    }

    // The schedule lists every span in the building, on every sheet: a sheet
    // whose table held only its own section would read as the whole schedule,
    // and the beam marks are what the two sheets share.
    final table = <List<String>>[
      for (final BeamRow r in rows)
        <String>[
          r.mark,
          '${r.widthMm.round()}x${r.depthMm.round()}',
          _calls(r.topBarsSupport).isEmpty ? 'NONE' : _calls(r.topBarsSupport),
          _calls(r.topBarsMidspan).isEmpty ? 'NONE' : _calls(r.topBarsMidspan),
          _calls(r.bottomBars),
          '${r.stirrupLegs}\u00D8${r.stirrupDiameterMm.round()}'
              '@${r.stirrupSpacingMm.round()}',
        ],
    ];

    final List<BeamPlateInput> inputs = <BeamPlateInput>[
      for (final String section in sections)
        _beamInput(bySection[section]!, typicalMark),
    ];

    // One sheet, not three: the schedule, the elevations and the typical
    // details are read in the same hand, and three plates came out as three A1
    // sheets at 9, 6 and 15 per cent fill.
    final BridgePlate schedulePlate = _beamSchedulePlate(
        project: project,
      number: sheetNo,
      table: table,
      revision: revision,
      language: language,
    );
    final BridgePlate elevationsPlate = _beamElevationsPlate(
      project: project,
      number: sheetNo,
      sections: sections,
      inputs: inputs,
      revision: revision,
      language: language,
    );
    final BridgePlate detailsPlate = _beamDetailsPlate(
      project: project,
      number: sheetNo,
      sections: sections,
      inputs: inputs,
      revision: revision,
      language: language,
    );
    // Two plates, not one, and not three.
    //
    // One plate carried the schedule, the elevations and the sections, and a
    // plate is built at one scale: `viewsAt(d)` hands every view the same
    // denominator. The elevations of a building whose beams run 41 stirrups
    // need 1:50 to fit a sheet at all - at 1:20 one elevation is 815 mm tall
    // and no paper up to A1 holds it - and the sections may not print coarser
    // than 1:20 without drawing their bars as lines 2 mm apart. One scale
    // cannot serve both, so the plate composed at no scale and the whole set
    // was refused.
    //
    // This is not the composer's split. A SHEET splits when the geometry is
    // wider than the paper: the same drawings, more paper, one scale. A PLATE
    // splits when the drawings themselves need different scales, because the
    // scale belongs to the plate and a sheet cannot change it.
    //
    // The schedule stays with the elevations: the table lists every beam on
    // every sheet, and a reader holding an elevation wants the marks beside it.
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (double d) => <PlateView>[
            ...schedulePlate.at(d).views,
            ...elevationsPlate.at(d).views,
          ],
          block: TitleBlock(
            project: project,
            title: 'BEAMS - ELEVATIONS',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            ...schedulePlate.notes,
            ...elevationsPlate.notes,
          ],
        ),
        BridgePlate(
          viewsAt: (double d) => detailsPlate.at(d).views,
          block: TitleBlock(
            project: project,
            title: 'BEAMS - SECTIONS',
            sheetNo: '${sheetNo}B',
            revision: revision,
            language: language,
          ),
          notes: detailsPlate.notes,
        ),
      ],
    );
  }

  /// The typical beam of one section, as the plate draws it.
  BeamPlateInput _beamInput(List<BeamRow> group, String? typicalMark) {
    final typical = typicalMark == null
        ? group.first
        : group.firstWhere((r) => r.mark == typicalMark,
            orElse: () => group.first);
    return BeamPlateInput(
      mark: typical.mark,
      spanMm: typical.spanMm,
      widthMm: typical.widthMm,
      depthMm: typical.depthMm,
      coverMm: typical.coverMm,
      stirrupDiameterMm: typical.stirrupDiameterMm,
      stirrupSpacingMm: typical.stirrupSpacingMm,
      stirrupLegs: typical.stirrupLegs,
      bottomBars: typical.bottomBars,
      topBarsSupport: <BeamBarSet>[
        for (final b in typical.topBarsSupport)
          BeamBarSet(
            mark: b.mark,
            diameterMm: b.diameterMm,
            count: b.count,
            role: b.role,
            lengthMm: typical.topBarLengthMm,
            minimum: b.minimum,
          ),
      ],
      topBarsMidspan: typical.topBarsMidspan,
    );
  }

  /// S-08: the building's beam schedule, every span on one table.
  BridgePlate _beamSchedulePlate({
    // The project whose name goes on every block. Required: a default is how
    // the blank got in.
    required String project,
    required String number,
    required List<List<String>> table,
    required String revision,
    required PlateLanguage language,
  }) =>
      BridgePlate(
        viewsAt: (d) {
          final PlateView t = ScheduleTable(
            title: 'BEAM SCHEDULE',
            columns: beamScheduleColumns,
            rows: table,
            scaleDenominator: d,
            // A starred call is the section's minimum, not its moment. The
            // sentence is the one the reader needs, in the table's own corner.
            note: table.any((List<String> row) =>
                    row.any((String cell) => cell.contains('*')))
                ? '* code minimum - not the moment requirement'
                : '',
          ).view();
          // A table is not to scale. Left as a scaled view it printed "1:5" in
          // the block of a sheet holding nothing but a page of bar marks, and a
          // scale under a table is the number a reader would measure a length
          // off. The footing schedule has always said NOT TO SCALE; the beam
          // schedule did not, and the merged beam plate printed the lie on a
          // sheet of its own.
          return <PlateView>[
            PlateView(
              label: t.label,
              view: t.view,
              notes: t.notes,
              notToScale: true,
            ),
          ];
        },
        block: TitleBlock(
          project: project,
          title: 'BEAMS - SCHEDULE',
          sheetNo: number,
          revision: revision,
          language: language,
        ),
        notes: <String>[_allDimensions(language)],
      );

  /// 'S-08A': one elevation per section, all four on one sheet, so two sections
  /// can be read against each other without turning a page.
  BridgePlate _beamElevationsPlate({
    required String project,
    required String number,
    required List<String> sections,
    required List<BeamPlateInput> inputs,
    required String revision,
    required PlateLanguage language,
  }) =>
      BridgePlate(
        viewsAt: (d) => <PlateView>[
          for (int i = 0; i < inputs.length; i++)
            BeamPlate(input: inputs[i], scaleDenominator: d).elevation(),
        ],
        block: TitleBlock(
          project: project,
          title: 'BEAMS - ELEVATIONS',
          sheetNo: number,
          revision: revision,
          language: language,
        ),
        notes: <String>[
          _allDimensions(language),
          'One elevation per section: ${sections.join(", ")}.',
        ],
      );

  /// 'S-08B': the typical beam of each section, its support and mid-span
  /// sections, at the scale a section is measured off.
  BridgePlate _beamDetailsPlate({
    required String project,
    required String number,
    required List<String> sections,
    required List<BeamPlateInput> inputs,
    required String revision,
    required PlateLanguage language,
  }) =>
      BridgePlate(
        viewsAt: (d) => <PlateView>[
          for (final BeamPlateInput input in inputs) ...<PlateView>[
            BeamPlate(input: input, sectionScale: 5)
                .sectionSupport(),
            BeamPlate(input: input, sectionScale: 5)
                .sectionMidspan(),
          ],
        ],
        block: TitleBlock(
          project: project,
          title: 'BEAMS - TYPICAL DETAILS',
          sheetNo: number,
          revision: revision,
          language: language,
        ),
        notes: <String>[
          _allDimensions(language),
          'Two sections of the typical beam in each section: '
          '${sections.join(", ")}.',
        ],
      );

  /// Column schedule with the sections the app asks to see drawn.
  BridgeResult columnSheet({
    required List<ColumnRow> rows,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    List<String> drawMarks = const <String>[],
    PlateLanguage language = PlateLanguage.english,
  }) {
    final refusals = <String>[
      if (PlateRegister.refusalFor(sheetNo) != null)
        PlateRegister.refusalFor(sheetNo)!,
      for (final r in rows)
        if (r.missing.isNotEmpty)
          'Column ${r.mark}: no ${r.missing.join(', no ')} in the model',
    ];
    if (refusals.isNotEmpty) return BridgeResult(refusals: refusals);

    final draw = drawMarks.isEmpty
        ? <ColumnRow>[rows.first]
        : rows.where((r) => drawMarks.contains(r.mark)).toList();
    if (draw.isEmpty) {
      return BridgeResult(
        refusals: <String>[
          'None of the columns asked for (${drawMarks.join(", ")}) is in the '
              'schedule',
        ],
      );
    }

    final table = <List<String>>[
      for (final r in rows)
        <String>[
          r.mark,
          '${r.widthMm.round()}x${r.depthMm.round()}',
          _calls(<BeamBarSet>[
            for (final b in r.bars)
              BeamBarSet(
                mark: b.mark,
                diameterMm: b.diameterMm,
                count: b.count,
                role: 'main',
              ),
          ]),
          '${r.tieLegs}\u00D8${r.tieDiameterMm.round()}'
              '@${r.tieSpacingMm.round()}',
          r.coverMm.round().toString(),
        ],
    ];

    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => <PlateView>[
            ScheduleTable(
              title: 'COLUMN SCHEDULE',
              columns: columnScheduleColumns,
              rows: table,
              scaleDenominator: d,
            ).view(),
            for (final c in draw)
              ...ColumnPlate(
                input: ColumnPlateInput(
                  mark: c.mark,
                  widthMm: c.widthMm,
                  depthMm: c.depthMm,
                  coverMm: c.coverMm,
                  bars: c.bars,
                  tieDiameterMm: c.tieDiameterMm,
                  tieSpacingMm: c.tieSpacingMm,
                  tieLegs: c.tieLegs,
                  storeyHeightMm: c.storeyHeightMm,
                ),
                scaleDenominator: d,
              ).views(),
          ],
          block: TitleBlock(
            project: project,
            title: 'COLUMNS - SCHEDULE AND TYPICAL SECTIONS',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            language == PlateLanguage.arabic
                ? 'القطاعات المرسومة ${draw.map((c) => c.mark).join(", ")}؛ '
                    'وكل صف تاني بيتقري من الجدول.'
                : 'The sections drawn are ${draw.map((c) => c.mark).join(", ")}; '
                    'every other row is read from the table.',
          ],
        ),
      ],
    );
  }

  /// One slab plate, from the panel the app is showing.
  BridgeResult slabPlate({
    // The project whose name goes on every block. Required: a default is how
    // the blank got in.
    required String project,
    required SlabRow row,
    required String sheetNo,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final String? number = PlateRegister.refusalFor(sheetNo);
    if (number != null) {
      return BridgeResult(refusals: <String>[number]);
    }
    if (row.missing.isNotEmpty) {
      return BridgeResult(
        refusals: <String>[
          'Slab ${row.mark}: no ${row.missing.join(', no ')} in the model',
        ],
      );
    }
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => SlabPlate(
            input: SlabPlateInput(
              mark: row.mark,
              shortSpanMm: row.shortSpanMm,
              longSpanMm: row.longSpanMm,
              thicknessMm: row.thicknessMm,
              coverMm: row.coverMm,
              bars: row.bars,
              openings: row.openings,
              supports: row.supports,
            ),
            scaleDenominator: d,
          ).views(),
          block: TitleBlock(
            project: project,
            title: 'SLAB ${row.mark} - SHOP DRAWING',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            if (row.supports.isEmpty)
              language == PlateLanguage.arabic
                  ? 'الرتكازات مش في الموديل: البلاطة مرسومة من غيرها.'
                  : 'Supports are not in the model: the slab is drawn '
                      'without them.',
          ],
        ),
      ],
    );
  }

  /// The column plan: the building's grid and columns, and the schedule of
  /// what each column was designed at.
  ///
  /// The plan's marks are the model's column ids and the table's marks are the
  /// design's rows ('C8-G1' is column C8, group 1), so a reader can find the
  /// column on the plan and its section in the table. A column the design did
  /// not reach is a row that is not there; the plan still draws it, because a
  /// column that exists on site and is missing from the drawing is worse than a
  /// column with no section written beside it.
  BridgeResult columnPlanSheet({
    required GeneralPlanInput plan,
    required List<ColumnRow> rows,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (plan.columns.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'المسقط مافيهوش عمود، فمفيش مخطط'
            : 'The plan carries no column, so there is no column plan',
      ]);
    }
    if (rows.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش عمود متصمم، فمفيش جدول'
            : 'No column was designed, so there is no schedule',
      ]);
    }
    final List<String> missing = <String>[
      for (final ColumnRow r in rows)
        if (r.missing.isNotEmpty)
          'Column ${r.mark}: no ${r.missing.join(', no ')} in the design',
    ];
    if (missing.isNotEmpty) return BridgeResult(refusals: missing);

    final table = <List<String>>[
      for (final ColumnRow r in rows)
        <String>[
          r.mark,
          '${r.widthMm.round()}x${r.depthMm.round()}',
          r.bars
              .map((ColumnBarSet b) => '${b.count}${b.mark}\u00D8'
                  '${b.diameterMm.round()}')
              .join(' + '),
          '${r.tieLegs}\u00D8${r.tieDiameterMm.round()}'
              '@${r.tieSpacingMm.round()}',
          r.coverMm.round().toString(),
        ],
    ];

    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => ColumnPlanPlate(
            plan: plan,
            rows: table,
            scaleDenominator: d,
          ).viewsAt(d),
          block: TitleBlock(
            project: project,
            title: 'COLUMN PLAN AND SCHEDULE',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            language == PlateLanguage.arabic
                ? 'علامة العمود على المسقط هي رقمه في الموديل، والصفوف في '
                    'الجدول لكل مجموعة أدوار.'
                : 'The mark on the plan is the model\'s column id; the rows are '
                    'one per column per storey group.',
          ],
        ),
      ],
    );
  }

  /// The slab plan: every panel on one plan, and the schedule of them.
  ///
  /// The plate draws one panel, and a building is not one panel: the plan of
  /// six panels read on site is one drawing with six marks and a table saying
  /// what each mark is. The table is built from the rows, so a panel the design
  /// refused is a row that is not there rather than a line drawn at a thickness
  /// nobody chose.
  BridgeResult slabPlanSheet({
    required GeneralPlanInput plan,
    required List<SlabRow> rows,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (rows.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش بلاطة مصممة، فمفيش مخطط'
            : 'No panel was designed, so there is no slab plan',
      ]);
    }
    final List<String> missing = <String>[
      for (final SlabRow r in rows)
        if (r.missing.isNotEmpty) 'Slab ${r.mark}: no ${r.missing.join(', no ')}',
    ];
    if (missing.isNotEmpty) return BridgeResult(refusals: missing);

    final table = <List<String>>[
      for (final SlabRow r in rows)
        <String>[
          r.mark,
          '${(r.shortSpanMm / 1000).toStringAsFixed(1)}x'
              '${(r.longSpanMm / 1000).toStringAsFixed(1)}',
          r.thicknessMm.round().toString(),
          _slabBars(r, 'bottom'),
          _slabBars(r, 'top'),
        ],
    ];

    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => SlabPlanPlate(
            plan: plan,
            rows: table,
            scaleDenominator: d,
          ).viewsAt(d),
          block: TitleBlock(
            project: project,
            title: 'SLAB PLAN AND SCHEDULE',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            language == PlateLanguage.arabic
                ? 'كل بلاطة في المبنى على المسقط، وكل صف في الجدول بلاطة.'
                : 'Every panel of the building is on the plan, and every row '
                    'of the table is one panel.',
          ],
        ),
      ],
    );
  }

  /// The bars of one face, as the schedule prints them: 'B1 12@150'.
  String _slabBars(SlabRow row, String face) {
    final List<String> out = <String>[
      for (final SlabBarLine b in row.bars)
        if (b.role.contains(face))
          '${b.mark} ${b.diameterMm.round()}\u00D8${b.spacingMm.round()}',
    ];
    return out.isEmpty ? '-' : out.join(' + ');
  }

  /// Footing details: one sheet per pad size, with the schedule of every pad.
  ///
  /// A building's pads are not one pad: this reference building designs at
  /// 2.00 x 2.00, 2.45 x 2.40 and 2.50 x 2.50, and a sheet that draws one of
  /// them under a schedule listing all three is a sheet a fixer sets out the
  /// wrong pad from. So the pads are grouped by the size the design gave them
  /// and each group is drawn on its own sheet, numbered the way a plate in parts
  /// is numbered (S-03A, S-03A-b, S-03A-c).
  BridgeResult footingSheet({
    required List<FootingPlateInput> footings,
    required String sheetNo,
    // The project the plates belong to. It used to be passed as an empty
    // string, so every footing sheet went out with a ruled blank where its
    // project name belongs - a sheet that gets printed, filed and handed over
    // without saying which building it is.
    required String project,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    if (footings.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش قاعدة متصممة، فمفيش لوحة'
            : 'No footing was designed, so there is no plate',
      ]);
    }
    final Map<String, List<FootingPlateInput>> bySize =
        <String, List<FootingPlateInput>>{};
    for (final FootingPlateInput f in footings) {
      final String key = '${f.lengthMm.round()}x${f.widthMm.round()}';
      (bySize[key] ??= <FootingPlateInput>[]).add(f);
    }
    final List<String> sizes = bySize.keys.toList();
    if (sizes.length > 26) {
      return BridgeResult(refusals: <String>[
        'The pads come in ${sizes.length} sizes: the register numbers one sheet '
            'per size with a letter, and there are 26 of them',
      ]);
    }
    for (final String number in <String>[sheetNo]) {
      final String? refusal = PlateRegister.refusalFor(number);
      if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    }

    final List<List<String>> table = <List<String>>[
      for (final FootingPlateInput f in footings)
        <String>[
          f.mark,
          '${f.lengthMm.round()}x${f.widthMm.round()}',
          f.thicknessMm.round().toString(),
          f.bars
              .where((FootingBarLine b) => b.direction == 'x')
              .map((FootingBarLine b) =>
                  '${b.diameterMm.round()}\u00D8@${b.spacingMm.round()}')
              .join(' '),
          f.bars
              .where((FootingBarLine b) => b.direction == 'y')
              .map((FootingBarLine b) =>
                  '${b.diameterMm.round()}\u00D8@${b.spacingMm.round()}')
              .join(' '),
        ],
    ];

    // The detail and the schedule are two sheets, not one. A pad is drawn at
    // 1:20; the schedule beside it is a twelve-row table readable at 1:5 and
    // enormous on the same sheet as a 2 m pad, and the composer places one
    // scale per sheet. A footing detail at 1:5 would take 400 mm of an 800 mm
    // sheet, and a plate that cannot be read is not a plate.
    //
    // The schedule takes the letter after the sizes, and its title says which
    // plate it belongs to, so a reader opening the set finds the two together.
    final String scheduleNumber = '$sheetNo-C';
    final String? scheduleRefusal = PlateRegister.refusalFor(scheduleNumber);
    if (scheduleRefusal != null) {
      return BridgeResult(refusals: <String>[scheduleRefusal]);
    }

    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => <PlateView>[
            for (final String size in sizes)
              for (final PlateView v
                  in FootingPlate(input: bySize[size]!.first, scaleDenominator: d)
                      .views())
                v.withScaleLimits(min: 20, max: 20),
          ],
          block: TitleBlock(
            project: project,
            title: 'FOOTING DETAILS - ${sizes.join(", ")}',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            language == PlateLanguage.arabic
                ? 'الجدول على \u2066$scheduleNumber\u2069.'
                : 'The schedule is on $scheduleNumber.',
          ],
        ),
        BridgePlate(
          viewsAt: (d) {
            final PlateView t = ScheduleTable(
              title: 'FOOTING SCHEDULE',
              columns: footingScheduleColumns,
              rows: table,
              scaleDenominator: 1,
            ).view();
            return <PlateView>[
              PlateView(
                label: t.label,
                view: t.view,
                notes: t.notes,
                notToScale: true,
              ),
            ];
          },
          block: TitleBlock(
            project: project,
            title: 'FOOTING SCHEDULE - follows $sheetNo',
            sheetNo: scheduleNumber,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            language == PlateLanguage.arabic
                ? 'الجدول مش على مقياس، وتفاصيل القواعد على \u2066$sheetNo\u2069.'
                : 'Not to scale. The footing details are on $sheetNo.',
          ],
        ),
      ],
    );
  }

  /// The stair, as one plate: the plan, the two sections, the step and the
  /// bar schedule, all from the engine that designs the stair.
  ///
  /// The plate had no caller. The stair's geometry lived in `stair_space.dart`,
  /// its detail in `stair_detailing.dart` and its views in `stair_plate.dart`,
  /// and nothing in the set ever asked for it - so the one member of the
  /// building with a shop drawing of its own was the one member the set never
  /// carried.
  ///
  /// The bay the model marks is the room the stair has, the same call the bill
  /// makes ([stairSpaceInputFor]), so the bars counted and the stair drawn are
  /// one stair. A project with no bay marked, a bay the stair does not fit, or
  /// a design that refused gets a reason and no plate: an invented bay is a
  /// stair he never placed.
  BridgeResult stairSheet({
    required BuildingModel model,
    required Project project,
    required double fcu,
    required double fy,
    // S-10 is the register's own number for the stair ("Stair plan and
    // section"). The plate was drawn as S-01, which the register gives to the
    // general notes, so the pack carried two sheets with one number and the
    // index sent a reader to the wrong one.
    String sheetNo = 'S-10',
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
    // The paper the set will print on, carried to the notes plate: S-01 is
    // built in the same call as the stair sheet, and its column is the drawing
    // box of the paper it lands on.
    Paper paper = const Paper(size: PaperSize.a1, landscape: true),
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    final StairSpaceInput? spaceInput = stairSpaceInputFor(model);
    if (spaceInput == null) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش بيضة سلم محددة على المسقط، فمفيش سلم يترسم'
            : 'No stair bay is marked on the plan, so there is no stair to draw',
      ]);
    }
    // The same four lines the bill and the schedule use, in the same order and
    // with the same sources: the grade the caller handed the beams, the cover
    // the cover module governs, the support the project states, and the space
    // the bay allows.
    final double? cover = slabCoverMmFor(project);
    if (cover == null) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش غطا مسجل للبلاطة، والسلم بيتفصل على الغطا'
            : 'The project has not typed a slab cover, and the stair is detailed to it',
      ]);
    }
    final StairInput base = StairInput(
      fcu: fcu,
      fy: fy,
      coverMm: cover,
      exposureSection: projectExposureSection(project),
      landingSupport: landingSupportOf(project),
    );
    // The floor-to-floor is the building's, and the building is the model: the
    // bill solves the same space the same way, and a plate that read the height
    // from somewhere else would draw a stair the bars were not counted for.
    if (model.storeyHeightM <= 0) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'ارتفاع الدور مش مدخل، فمفيش سلم يتصمم'
            : 'The storey height is not entered, so there is no stair to design',
      ]);
    }
    final Project forSpace = Project(
      name: project.name,
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{'storeyHeightM': model.storeyHeightM},
      },
    );
    final StairSpaceResult space =
        StairSpaceSolver.solve(spaceInput, project: forSpace);
    if (!space.fits) {
      return BridgeResult(refusals: <String>[space.verdict]);
    }
    final StairDetail detail = StairDetailer.detail(
      spaceInput: spaceInput,
      base: base,
      space: space,
    );
    if (detail.refused) {
      return BridgeResult(refusals: <String>[
        detail.refusal ?? 'The stair was refused and the engine did not say why',
      ]);
    }
    final StairPlate plate = StairPlate(
      mark: 'ST1',
      input: base,
      detail: detail,
      space: space,
      projectName: project.name,
      revision: revision,
    );
    final List<PlateView> views = stairViewsWithNotes(plate);
    // S-01, from the same detail the stair sheet is drawn from. The note sheet
    // had a builder and no caller, so the register counted a plate the pack did
    // not carry. Its lines are the checks, each with the rule behind it, and a
    // check whose rule was never recorded is dropped and counted at the foot.
    final StairNotes stairNotes = stairNotesOf(detail.checks);
    final BridgeResult notesPlate = notesSheet(
      sheetNo: PlateRegister.generalNotes,
      notes: stairNotes.lines,
      project: project.name,
      revision: revision,
      language: language,
      paper: paper,
      // One entry per note, and one more for the count at the foot: the footer
      // is a row of its own and it is not a rule, so its status and reference
      // are empty. Without that entry the three lists are one apart and the
      // last row reads past the end of two of them.
      statuses: <String>[
        for (final StairNote n in stairNotes.rows) n.tag,
        '',
      ],
      references: <String>[
        for (final StairNote n in stairNotes.rows) n.source,
        '',
      ],
    );
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          // The views are built once at the plate's own scale and the composer
          // scales the sheet: a stair view re-built at every denominator would
          // be a second drawing of the same stair.
          viewsAt: (double d) => views,
          block: TitleBlock(
            project: project.name,
            title: 'STAIR ST1 - SHOP DRAWING',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            if (language == PlateLanguage.arabic)
              'المقاسات بالمليمتر، والمنسوب بالمللي.'
            else
              'All dimensions in millimetres.',
          ],
        ),
        ...notesPlate.plates,
      ],
      refusals: <String>[...notesPlate.refusals],
    );
  }

  /// How a bar schedule's rows are spread over sheets and blocks.
  ///
  /// Pure, and separate from the plate so the distribution can be held to its
  /// own rules without a sheet: every block holds at least one row, and no page
  /// is thinner than floor(rows / pages). A page holding a single row is the
  /// defect this replaced - the set ran to seven sheets for 241 bars, the last
  /// of them carrying one bar, and nothing in the exporter said so because the
  /// sheet was not empty, it was thin.
  static List<List<List<int>>> barScheduleLayout({
    required int rowCount,
    required int blocksPerSheet,
    required int rowsPerBlock,
  }) {
    if (rowCount <= 0) return const <List<List<int>>>[];
    final int perSheet = blocksPerSheet * rowsPerBlock;
    final int pages = (rowCount + perSheet - 1) ~/ perSheet;
    // The pages are balanced too, not packed to the top: 289 rows make two
    // pages of 145, and two pages of 288 and 1 are the same defect one level up
    // - a sheet that carries one row and looks like a sheet.
    final int perPage = (rowCount / pages).ceil();
    final List<List<List<int>>> out = <List<List<int>>>[];
    for (var p = 0; p < pages; p++) {
      final int first = p * perPage;
      final int last = (p + 1) * perPage > rowCount ? rowCount : (p + 1) * perPage;
      final int count = last - first;
      final int per = (count / blocksPerSheet).ceil();
      final List<List<int>> blocks = <List<int>>[];
      for (var b = 0; b < blocksPerSheet && b * per < count; b++) {
        final int a = first + b * per;
        final int z = a + per > last ? last : a + per;
        blocks.add(<int>[for (var i = a; i < z; i++) i]);
      }
      out.add(blocks);
    }
    return out;
  }

  /// The tables a bar schedule fits across each paper, measured by composing
  /// one block at a time: six on A1 (the seventh refuses), four on A2 (the
  /// fifth moves the set to A1). A size absent from this table is one nobody
  /// measured, and it takes one block.
  static const Map<PaperSize, int> _barScheduleBlocks = <PaperSize, int>{
    PaperSize.a1: 6,
    PaperSize.a2: 4,
    // A3 takes one block and refuses the second: the table is 116 mm wide and
    // an A3 field is not two of them. A0 takes twelve and was not measured past
    // twelve, so twelve is the number here - the sheet it leaves empty at the
    // edge is cheaper than a set that refuses on the one paper that holds it.
    PaperSize.a3: 1,
    PaperSize.a0: 12,
  };

  /// The general bar schedule: every bar in the building, one plate.
  ///
  /// Not to scale, and the block says so. The rows are the engine's own, from
  /// [barRowsForModel], so a bar here and a bar on its element plate carry the
  /// same mark.
  BridgeResult generalScheduleSheet({
    required List<BarRow> rows,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
    PaperSize paper = PaperSize.a1,
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (rows.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش سيخ محسوب في المبنى، فمفيش جدول'
            : 'No bar in the building has a count, so there is no schedule',
      ]);
    }
    // One plate per page, not one plate holding six pages.
    //
    // The table is 1.4 m tall and the sheet is A1: handed over as one plate
    // whose viewsAt returns six tables, the composer tries to stand all six on
    // one sheet and refuses the whole set - "No single sheet size holds every
    // plate of the set". That refusal is why this method had no caller and the
    // general schedule was never in the set. Split into plates, the set runs to
    // as many sheets as the building needs, which is what a schedule does.
    // Six tables across the sheet, and 48 rows down each. Both are measured on
    // A1, not chosen: six blocks compose on the paper and seven refuse ("the set
    // does not fit"), and a block of 40 rows prints 286 mm tall against the
    // ~360 mm of field an A1 gives it, so 48 is the height it holds.
    //
    // The blocks are what turn the width the table never used into something a
    // reader can scan. One 116 mm table on a 594 mm sheet used a fifth of the
    // paper and filled 12 per cent of it; the same rows as six blocks fill 35
    // per cent of one sheet, and the building's 241 bars stop running to seven
    // sheets - the last of them holding a single row - and fit on one.
    //
    // The pagination is here and nowhere else. GeneralSchedulePlate used to
    // page its own rows at 40 as well, so the two numbers multiplied and the
    // page length was whatever the smaller one said.
    // How many tables the paper takes across, measured block by block: A1
    // holds six and refuses the seventh, A2 holds four and moves the fifth to
    // A1. A paper nobody measured gets one block, which every paper holds - the
    // schedule then runs to more sheets, which is a cost, not a wrong drawing.
    // The number travels with the paper instead of sitting in this line, so a
    // set printed on another size does not need the code opened.
    // How many rows a block holds, measured on the paper instead of written
    // here. One row's block is the block's fixed height - header, band, rules -
    // and every row after it adds exactly one row height, so the number a
    // drawing box holds is (field - fixed) / row. On A1 that is 79 rows: a
    // block of 79 prints 531 mm against the 534 mm the drawing box gives, and
    // 80 prints 537 and does not fit. The 48 this line used to carry was a
    // guess that left a third of the sheet empty, and 40 before it was another.
    final double oneRowMm =
        GeneralSchedulePlate.blockMm(rows.take(1).toList()).heightMm;
    final double rowMm = rows.length < 2
        ? 0
        : GeneralSchedulePlate.blockMm(rows.take(2).toList()).heightMm - oneRowMm;
    final double fieldH0 = Paper(size: paper).drawingBox.h;
    final int rowsPerBlock = rowMm <= 0
        ? rows.length
        : ((fieldH0 - (oneRowMm - rowMm)) / rowMm).floor().clamp(1, rows.length);
    // How many blocks the paper takes, computed from the block's own printed
    // size and the paper's field rather than read off a table of numbers
    // somebody measured one paper at a time. A table of numbers is the thing
    // this round is closing: it said six on A1, four on A2, one on A3 and
    // twelve on A0, and the twelve was where the measuring stopped, not what
    // the paper holds.
    final ({double widthMm, double heightMm}) block =
        GeneralSchedulePlate.blockMm(rows.take(rowsPerBlock).toList());
    final double fieldW = Paper(size: paper).drawingBox.w;
    final double fieldH = Paper(size: paper).drawingBox.h;
    final int across = (fieldW / block.widthMm).floor();
    final int down = (fieldH / block.heightMm).floor();
    // A paper that takes no block still takes one: zero blocks is an empty
    // sheet, and an empty sheet is the defect this whole round started from.
    // A3 is the case - floor(237 / 297) is zero - and it prints one block, at
    // the cost of the paper's margin rather than at the cost of a blank page.
    final int blocksPerSheet = across * down < 1 ? 1 : across * down;
    final List<List<List<int>>> layout = barScheduleLayout(
      rowCount: rows.length,
      blocksPerSheet: blocksPerSheet,
      rowsPerBlock: rowsPerBlock,
    );
    final int pages = layout.length;
    List<BarRow> pageRows(int i) => <BarRow>[
          for (final List<int> block in layout[i])
            for (final int r in block) rows[r],
        ];
    List<List<BarRow>> blocksOf(int i) => <List<BarRow>>[
          for (final List<int> block in layout[i])
            <BarRow>[for (final int r in block) rows[r]],
        ];

    return BridgeResult(
      plates: <BridgePlate>[
        for (var i = 0; i < pages; i++)
          BridgePlate(
            viewsAt: (d) => <PlateView>[
              for (final List<BarRow> block in blocksOf(i))
                ...GeneralSchedulePlate(
                  rows: block,
                  rowsPerPage: rowsPerBlock,
                  title: pages == 1
                      ? 'GENERAL BAR SCHEDULE'
                      : 'GENERAL BAR SCHEDULE (${i + 1}/$pages)',
                ).viewsAt(d),
            ],
            block: TitleBlock(
              project: project,
              title: 'GENERAL BAR SCHEDULE',
              sheetNo: sheetNo,
              revision: revision,
              language: language,
            ),
            notes: <String>[
              ..._scheduleNotes(pageRows(i), language),
              language == PlateLanguage.arabic
                  ? 'الجدول مش على مقياس. العلامات هي علامات المحرك.'
                  : 'Not to scale. The marks are the engine\'s own.',
            ],
          ),
      ],
    );
  }

  /// The lines under one page of the schedule: a row the design could not count
  /// prints a dash in the count column, and its reason is printed here by its
  /// mark. A dash with no sentence anywhere on the sheet reads as a bar nobody
  /// needs.
  static List<String> _scheduleNotes(List<BarRow> page, PlateLanguage language) =>
      <String>[
        for (final BarRow r in page)
          if (!r.isCounted)
            language == PlateLanguage.arabic
                ? '\u2066${r.mark}\u2069: العدد غير محسوب — \u2066${r.uncounted}\u2069'
                : '${r.mark}: not counted - ${r.uncounted}',
      ];

  /// The wall details: every wall the design computed, its face and its
  /// section.
  ///
  /// The walls arrive designed - the caller hands over [WallPlateInput]s built
  /// from the design's own bars - so this method has nothing to decide about
  /// reinforcement. A wall the design could not compute is not here, and the
  /// bridge says so by name rather than drawing a wall with no steel.
  /// S-11 from the project the user is working on, not from a sample.
  ///
  /// The walls are the model's own, and the coefficients are the project's own
  /// module. Whatever is missing comes back as a refusal that names the field,
  /// so the set can print 'REFUSED: ka is not entered' on the cover instead of
  /// quietly shipping a plate that is not there.
  BridgeResult wallSheetFromProject({
    required Project project,
    required BuildingModel model,
    required String sheetNo,
    List<GridLine> xLines = const <GridLine>[],
    List<GridLine> yLines = const <GridLine>[],
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final List<String> refusals = <String>[];
    final List<WallPlateInput> walls = wallPlateInputsFor(
      walls: model.walls ?? const <WallNode>[],
      inputs: wallsInputsOf(project, model),
      refusals: refusals,
      xLines: xLines,
      yLines: yLines,
      project: project,
    );
    if (walls.isEmpty) {
      return BridgeResult(refusals: <String>[
        if (refusals.isEmpty)
          'No wall was computed, so there is no wall plate'
        else
          refusals.join('; '),
      ]);
    }
    // The wall's own bar rows, from the same schedule the general schedule
    // reads: `wallElementSchedule` per design, converted by the bridge's one
    // reading of an element's rows. The wall sheet prints them beside the wall,
    // so the drawn mesh and the cut list are one set of numbers.
    final List<String> barRefusals = <String>[];
    final List<BarRow> bars = <BarRow>[
      for (final WallDesign d in wallDesignsForModel(
        walls: model.walls ?? const <WallNode>[],
        inputs: wallsInputsOf(project, model),
        refusals: barRefusals,
        project: project,
      ))
        ...barRowsOfElement(
          wallElementSchedule(
            d,
            fcu: project.value<num>('slab', 'fcu')?.toDouble(),
            fy: project.value<num>('slab', 'fy')?.toDouble(),
          ),
          refusals: barRefusals,
        ),
    ];
    return wallSheet(
      project: project.name,
      walls: walls,
      schedule: bars,
      sheetNo: sheetNo,
      revision: revision,
      language: language,
    );
  }

  BridgeResult wallSheet({
    required List<WallPlateInput> walls,
    required String sheetNo,
    // The cut list the sheet carries beside the wall. S-11 used to be the
    // drawing and nothing else: a mesh drawn to scale with no table of marks,
    // diameters, lengths and weights, which is the half of the sheet a bender
    // reads. The rows come from the same `wallElementSchedule` the general
    // schedule prints, so a row here and a row there are one row.
    List<BarRow> schedule = const <BarRow>[],
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (walls.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش حيطة محسوبة، فمفيش لوحة حوائط'
            : 'No wall was computed, so there is no wall plate',
      ]);
    }
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) => <PlateView>[
            for (final WallPlateInput w in walls)
              for (final PlateView v
                  in WallPlate(input: w, scaleDenominator: d).views())
                PlateView(
                  label: v.label,
                  view: v.view,
                  elementRef: v.elementRef,
                  notes: v.notes,
                  // 1:20 and nothing else: the smallest word in the wall's own
                  // view is 50 mm in the model, which prints at exactly 2.50 mm
                  // at 1:20 - the composer's readable floor, to the hundredth.
                  //
                  // The plate sits ON the limit, and that is recorded here
                  // because it is not visible anywhere else: the composer
                  // refuses a word below 2.5 mm, and 2.50 passes only because
                  // the test is `below`, not `at or below`. Any change to the
                  // wall's text size - one size up - makes the plate refuse on
                  // every paper, and the next person to touch a font will find
                  // a refusal with no cause printed on it. Measured 31 Dec 2026
                  // on the sample wall: the elevation's ink at 1:20 is
                  // 506.3 x 276.3 mm with a 31.6 mm band under it, against a
                  // drawing box of 811 x 534 on A1 (fits), 574 x 360 on A2 (the
                  // elevation alone fits, the pair splits), 400 x 237 on A3 and
                  // 277 x 150 on A4 (neither fits).
                  minScaleDenominator: 20,
                  maxScaleDenominator: 20,
                  groupKey: w.mark,
                ),
            // The cut list: the schedule generator's own view, which is the
            // table S-12 prints, so a row on the wall sheet and the same row
            // on the general schedule are one row with one rule.
            if (schedule.isNotEmpty)
              GeneralSchedulePlate(
                rows: schedule,
                title: language == PlateLanguage.arabic
                    ? 'جدول تسليح الحوائط'
                    : 'WALL BAR SCHEDULE',
                rowsPerPage: schedule.length,
              ).view(1),
          ],
          block: TitleBlock(
            project: project,
            title: language == PlateLanguage.arabic
                ? 'تفاصيل الحوائط'
                : 'WALL DETAILS',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[
            _allDimensions(language),
            language == PlateLanguage.arabic
                ? 'التسليح من تصميم الحوائط، مش من الرسمة.'
                : 'The steel is the wall design\'s, not the drawing\'s.',
          ],
        ),
      ],
    );
  }

  /// The cover: the set's own index, built from the register.
  ///
  /// The index lists the plates the set actually carries - the ones the kernel
  /// draws - with the paper and scale each was measured at. A cover that lists
  /// a sheet the set does not contain is the same lie as an empty sheet with a
  /// number on it, so a plate still to come is not on the index.
  BridgeResult coverSheet({
    required String sheetNo,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
    // The plates this issue could not draw, and why, keyed by number. A plate
    // that is in the register and not in the pack is a hole, and a hole a
    // reader cannot name is one he fills by asking somebody. The reason is the
    // bridge's own words, so the cover never says more than the drawing does.
    Map<String, String> refused = const <String, String>{},
    // The sheets this issue actually carries. The index used to count the
    // register's own state, which says every plate is built, so a pack holding
    // nine sheets printed eighteen - a cover vouching for plates it has never
    // seen. A cover cannot count what it is not given, and says so when it is
    // given nothing.
    Set<String> drawn = const <String>{},
    // The project the set is drawn for. Required, not nullable: the cover's
    // title block used to carry an empty project name, and a cover with no name
    // is the one sheet a reader files by project. A cover that cannot name the
    // building refuses instead of printing an empty block.
    required Project project,
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (project.name.trim().isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'المشروع مفتوح بلا اسم، فمفيش غلاف: ورقة غلاف بلا اسم مشروع '
                  'مابتتسلّمش'
            : 'The open project has no name, so there is no cover: a cover '
                  'sheet with no project name is not handed over',
      ]);
    }
    // The index is the set's list, not the list of what is finished: a reader
    // who counts fourteen sheets on the cover and finds twelve in the pack
    // cannot tell which two are missing. Every plate of the register is on it,
    // and the state says whether it is in this issue, still to come, or not
    // applicable to this building.
    final List<PlateEntry> all = PlateRegister.plates;
    final String toCome =
        language == PlateLanguage.arabic ? 'لسه' : 'TO COME';
    final String notApplicable = language == PlateLanguage.arabic ? 'لا ينطبق' : 'N/A';
    final String refusedWord = language == PlateLanguage.arabic ? 'مرفوضة' : 'REFUSED';
    final List<List<String>> rows = <List<String>>[
      for (final PlateEntry p in all)
        <String>[
          p.number,
          language == PlateLanguage.arabic ? p.titleAr : p.title,
          // The register's own words, whatever the state is. A not-applicable
          // plate says N/A in its paper and its scale because the register says
          // N/A there; a blank cell is what a reader reads as 'somebody forgot'
          // - and it is a second rule for the same field, which is how the two
          // drifted apart in the first place.
          p.measuredPaper,
          p.measuredScale,
          // A plate the issue could not draw says so in the cell, and the
          // reason goes on the notes under the table: a sentence in a 24 mm
          // cell makes the index wider than the sheet it is printed on, and a
          // cover that has to grow a size to say one word is a cover the set
          // cannot afford.
          if (refused[p.number] != null)
            refusedWord
          else
            switch (p.state) {
              PlateState.built || PlateState.partial => '',
              PlateState.todo => toCome,
              PlateState.notApplicable => notApplicable,
            },
        ],
    ];
    // The table is rebuilt at every scale the composer offers, so its words
    // are sized in printed millimetres and the composer's division cancels the
    // generator's multiplication. Built once at 1:1 it would be measured at
    // 1:5 and refused for words a fifth of their size.
    PlateView tableAt(double d) => ScheduleTable(
          title:
              language == PlateLanguage.arabic ? 'فهرس اللوحات' : 'SHEET INDEX',
          columns: <ScheduleColumn>[
            ScheduleColumn(
                language == PlateLanguage.arabic ? 'اللوحة' : 'SHEET', 22),
            ScheduleColumn(
                language == PlateLanguage.arabic ? 'العنوان' : 'TITLE', 96),
            ScheduleColumn(
                language == PlateLanguage.arabic ? 'المقاس' : 'SIZE', 18),
            ScheduleColumn(
                language == PlateLanguage.arabic ? 'المقياس' : 'SCALE', 26),
            ScheduleColumn(
                language == PlateLanguage.arabic ? 'الحالة' : 'STATE', 24),
          ],
          rows: rows,
          scaleDenominator: d,
          // Eighteen plates and their states on one cover: the rows are set
          // tighter than a schedule's so the index holds its sheet, and the
          // words are still 2.5 mm.
          // Five millimetres a row, not six: the refusal note takes a line at
          // the foot of the sheet, and the index has to hold its A4 with it.
          // The words are 2.5 mm either way - the row is the space around
          // them, and this is the space the sheet has.
          rowHeightMm: 5,
        ).view();
    // The one number on a cover that can hurt is "every plate is here" when one
    // is not, so the count is taken from the rows and from the set the caller
    // handed in - never written down.
    final int plateCount = rows.length;
    final int drawnCount = <String>[
      for (final String no in drawn)
        if (rows.any((List<String> r) => r.first == no)) no,
    ].length;
    final int refusedCount = <String>[
      for (final String no in refused.keys)
        if (rows.any((List<String> r) => r.first == no)) no,
    ].length;
    final String tally = drawn.isEmpty
        ? (language == PlateLanguage.arabic
              ? '\u2066$plateCount\u2069 لوحة في الريجستر. عدد لوحات هذه النسخة مش موصل '
                  'للفهرس، فالفهرس مايعدّهاش.'
              : '$plateCount plates in the register. The sheets this issue '
                  'carries were not handed to the index, so it does not count '
                  'them.')
        : (language == PlateLanguage.arabic
              ? '\u2066$plateCount\u2069 لوحة في الريجستر: \u2066$drawnCount\u2069 في هذه النسخة، '
                  '${plateCount - drawnCount} مش مرسومة'
                  '${refusedCount > 0 ? ' (منها $refusedCount مرفوضة)' : ''}.'
              : '$plateCount plates in the register: $drawnCount in this '
                  'issue, ${plateCount - drawnCount} not drawn'
                  '${refusedCount > 0 ? ' ($refusedCount refused)' : ''}.');
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          viewsAt: (d) {
            // Built at 1, not at the scale the composer is trying. The view
            // says it is not to scale, and a not-to-scale view is placed at
            // printed size - so a table built at the sheet's 1:20 arrives
            // twenty times the paper, and the whole set refuses at every scale
            // with "no single sheet size holds every plate of the set". The
            // cover alone composed because it was built at 1 by its caller; in
            // the set it was handed the set's scale and took the set with it.
            final PlateView table = tableAt(1);
            return <PlateView>[
              PlateView(
                label: table.label,
                view: table.view,
                notes: table.notes,
                notToScale: true,
              ),
            ];
          },
          block: TitleBlock(
            project: project.name,
            // The client is the project's own field, printed only when the
            // project states one - never a placeholder.
            client: project.value<String>('project', 'client'),
            title: language == PlateLanguage.arabic
                ? 'الغلاف وفهرس اللوحات'
                : 'COVER AND SHEET INDEX',
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          // One line, not two: the composer reserves four millimetres a note,
          // and a second sentence pushed the index off the A4 it is measured
          // on. The refusal rides at the end of the same line, in the bridge's
          // own words, because the missing input is the part a reader acts on.
          notes: <String>[
            <String>[
              language == PlateLanguage.arabic
                  ? 'الفهرس مش على مقياس. كل لوحة مذكورة بمقاسها اللي اتقاس.'
                  : 'Not to scale. Each plate is listed at the paper it was '
                      'measured on.',
              for (final MapEntry<String, String> e in refused.entries)
                '${e.key} $refusedWord: ${e.value}',
            ].join(' '),
            tally,
          ],
        ),
      ],
    );
  }

  /// The general notes: the rules a reader needs before reading any sheet.
  ///
  /// Every line here is a fact the plates already hold - the units, the cover,
  /// the grade the design used, the scale rule - and none of them is invented
  /// for the page. A note that states a number the drawings do not carry is a
  /// second source for it, and the two drift apart.
  /// A note split at word boundaries to fit [widthMm] at [textMm].
  ///
  /// Never cuts inside a word and never drops a word: the clause is the point of
  /// the sheet, so a note that does not fit is wrapped, not truncated. A single
  /// word longer than the column is left whole and the table widens for it -
  /// which the set's own fit check will then refuse by name.
  static List<String> _wrapNote(String note, double widthMm, double textMm) {
    final List<String> out = <String>[];
    for (final String paragraph in note.split('\n')) {
      String line = '';
      for (final String word in paragraph.split(' ')) {
        if (word.isEmpty) continue;
        final String next = line.isEmpty ? word : '$line $word';
        if (line.isEmpty || TextMetrics.widthMm(next, textMm) <= widthMm) {
          line = next;
        } else {
          out.add(line);
          line = word;
        }
      }
      if (line.isNotEmpty) out.add(line);
    }
    return out.isEmpty ? <String>[''] : out;
  }

  BridgeResult notesSheet({
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    required List<String> notes,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
    // The paper this plate will print on. The note column is the sheet's own
    // drawing box, so it has to be the sheet that is asked for: read from A1
    // whatever the request, a notes plate was 783 mm wide and could be nothing
    // but an A1 - A2, A3 and A4 were refused on width, not on height. A1 is the
    // default because it is what the register asks for, so the plate that
    // printed before this parameter prints the same millimetres after it.
    Paper paper = const Paper(size: PaperSize.a1, landscape: true),
    // The status and the reference of each note, when the caller keeps them
    // apart from the rule. A note that carries its citation inside its own
    // sentence prints a bracket inside a sentence, and 25 of 25 notes on the
    // stair sheet did. Empty means the note is all there is.
    List<String> statuses = const <String>[],
    List<String> references = const <String>[],
  }) {
    final String? refusal = PlateRegister.refusalFor(sheetNo);
    if (refusal != null) return BridgeResult(refusals: <String>[refusal]);
    if (notes.isEmpty) {
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'مفيش ملاحظات، فمفيش لوحة'
            : 'There is no note to print, so there is no sheet',
      ]);
    }
    // A note is a rule, not a citation. A bracket, an "Eq." or a "pp." inside
    // the sentence means the rule and the reference were joined back together,
    // and the plate then prints a bracket inside a sentence - 25 of 25 stair
    // notes did, one of them a bracket inside a bracket. The plate says so by
    // name rather than printing it: a citation that is not clean is a defect in
    // the caller, and printing it hides it on paper.
    final List<String> citing = <String>[];
    for (var i = 0; i < notes.length; i++) {
      final String n = notes[i];
      // A parenthesis is not a citation by itself: a rule may say "centres at
      // least 1.3 lap lengths" in brackets and still be a rule. What is refused
      // is a bracket that holds a citation - a clause number, ECP, art., a PDF
      // page - and the two markers a citation leaves behind.
      final bool cites = RegExp(r'\bEq\.|\bpp\.|\[CODE-VERIFIED\]|'
              r'\[ARITHMETIC ONLY\]')
          .hasMatch(n) ||
          RegExp(r'\([^)]*(?:\d+-\d|ECP|\bart\.|PDF|p\.\d)[^)]*\)')
              .hasMatch(n);
      if (cites) {
        citing.add('${i + 1}: ${n.length > 60 ? '${n.substring(0, 60)}...' : n}');
      }
    }
    if (citing.isNotEmpty) {
      // Every one of them, not the first: a sheet refused one note at a time
      // takes as many runs to clean as it has notes.
      return BridgeResult(refusals: <String>[
        language == PlateLanguage.arabic
            ? 'الملاحظات دي فيها استشهاد جوه الجملة، والملاحظة قاعدة والاستشهاد '
                'عمود لوحده: ${citing.join(' | ')}'
            : 'these notes carry their citation inside the sentence, and a note '
                'is the rule with the reference in its own column: '
                '${citing.join(' | ')}',
      ]);
    }
    // A note is a sentence, and the column is 150 mm wide. The table widens a
    // column to hold its widest word, so an unwrapped clause - the riser note is
    // over 600 characters - printed 1320 mm wide and the set refused to export.
    // The note is wrapped at the column width and never shortened: a clause cut
    // mid-sentence on a construction document is worse than no note at all.
    const double itemColMm = 16;
    // The note column is the sheet's own drawing box, read from the paper. At
    // 150 mm the table covered 182 mm of an 811 mm sheet: a receipt in the
    // middle of a white field, and every extra millimetre of width is a row
    // that does not have to move to the next sheet.
    // The rule column is what is left of the sheet after the item, the status
    // and the reference: a column that takes width without giving it back is
    // how a table grows past its own paper.
    final double noteColMm = paper.drawingBox.w -
        itemColMm -
        44 -
        (statuses.isNotEmpty ? 34 : 0) -
        (references.isNotEmpty ? 150 : 0);
    const double textMm = 2.5;
    final double wrapMm = noteColMm - textMm * (0.8 + 0.33);
    final List<List<String>> noteRows = <List<String>>[];
    for (var i = 0; i < notes.length; i++) {
      final List<String> lines = _wrapNote(notes[i], wrapMm, textMm);
      for (var k = 0; k < lines.length; k++) {
        // The item number sits on the note's first line: the continuation lines
        // belong to it and a number against each would read as several notes.
        noteRows.add(<String>[
          k == 0 ? '${i + 1}' : '',
          lines[k],
          // The status and the reference sit on the note's first line, like its
          // item number: a row continued from the line above carries them once.
          if (statuses.isNotEmpty) k == 0 ? statuses[i] : '',
          if (references.isNotEmpty) k == 0 ? references[i] : '',
        ]);
      }
    }
    // The sheet holds 58 note rows at 9 mm and these notes need 82. A plate that
    // needs more than one sheet takes a letter - the register's own rule, S-08A
    // and S-03A-C, where a lettered number inherits its base plate's entry - so
    // the overflow continues on S-01A rather than the rows shrinking or a clause
    // being cut. A 9 mm row is the smallest a note stays readable at on a
    // printed and folded A1, and the clause sentences are the sheet.
    const double rowMm = 9;
    final String tableTitle = language == PlateLanguage.arabic
        ? 'ملاحظات عامة'
        : 'GENERAL NOTES';
    final List<ScheduleColumn> cols = <ScheduleColumn>[
      ScheduleColumn(language == PlateLanguage.arabic ? 'بند' : 'ITEM', itemColMm),
      ScheduleColumn(
          language == PlateLanguage.arabic ? 'الملاحظة' : 'NOTE', noteColMm),
      if (statuses.isNotEmpty)
        ScheduleColumn(
            language == PlateLanguage.arabic ? 'الحالة' : 'STATUS', 34),
      if (references.isNotEmpty)
        ScheduleColumn(
            language == PlateLanguage.arabic ? 'المرجع' : 'REFERENCE', 150),
    ];
    PlateView tableAt(double d, List<List<String>> pageRows) => ScheduleTable(
          title: tableTitle,
          columns: cols,
          rows: pageRows,
          scaleDenominator: d,
          // A notes page read at arm's length: the rows are set wider apart
          // than a schedule's, because a note is a sentence read once and not a
          // number looked up in a column.
          rowHeightMm: rowMm,
        ).view();
    final BBox area = paper.drawingBox;
    final double areaH = area.maxY - area.minY;
    // A sheet's height is not rows x row height: the composer adds a gap to the
    // title and a band under the view, and neither is in the division. The
    // split and the fit check have to divide by one number, so the number comes
    // from the composer's own gate on the view that will print: one row, asked
    // what it needs on the paper, less the row itself is the per-sheet
    // overhead. The constant this replaces (37 mm, solved by hand from one
    // measurement) left the gate 3.4 mm of band it did not know about, and 55
    // notes were refused on an 811 x 534 sheet that the formula said held 55.
    final double sheetOverheadMm =
        const LayoutEngine().placedHeightMm(
              tableAt(1, <List<String>>[<String>['1', 'note']]),
              1,
            ) -
            rowMm;
    final int rowsPerSheet = ((areaH - sheetOverheadMm) / rowMm).floor();
    final List<List<List<String>>> pages = <List<List<String>>>[];
    var i = 0;
    while (i < noteRows.length) {
      // The continuation line is a row on the sheet, and it was not counted:
      // 110 notes split 55 and 55, the second page then carried 56 rows, and
      // the plate was refused 7 mm over a box it had measured itself. A page
      // that starts with "Continued from" holds one note fewer.
      final int capacity = pages.isEmpty ? rowsPerSheet : rowsPerSheet - 1;
      final int end = (i + capacity) > noteRows.length
          ? noteRows.length
          : i + capacity;
      final List<List<String>> page = <List<String>>[];
      if (i > 0) {
        // The continuation says where it came from: a reader who opens the
        // second sheet first has to know it is not the beginning.
        page.add(<String>[
          '',
          'Continued from $sheetNo',
          if (statuses.isNotEmpty) '',
          if (references.isNotEmpty) '',
        ]);
      }
      page.addAll(noteRows.sublist(i, end));
      pages.add(page);
      i = end;
    }
    return BridgeResult(
      plates: <BridgePlate>[
        for (var i = 0; i < pages.length; i++)
          BridgePlate(
            viewsAt: (d) {
              final PlateView table = tableAt(d, pages[i]);
              return <PlateView>[
                PlateView(
                  label: table.label,
                  view: table.view,
                  notes: table.notes,
                  notToScale: true,
                ),
              ];
            },
            block: TitleBlock(
              project: project,
              title: language == PlateLanguage.arabic
                  ? 'ملاحظات عامة'
                  : 'GENERAL NOTES',
              // The first sheet keeps the plate's own number and the rest take
              // letters from it: S-01, S-01A, S-01B. The register resolves a
              // lettered number to its base plate's entry, so the cover counts
              // the plate once and the pack carries every sheet of it.
              sheetNo: i == 0
                  ? sheetNo
                  : '$sheetNo${String.fromCharCode(64 + i)}',
              revision: revision,
              language: language,
            ),
          // No note here: the view's own title already carries NOT TO SCALE
          // under it and the title block prints the same words in its scale
          // cell. Three copies of one fact, and at 55 rows the note and the
          // caption landed on each other - a sheet refused for a collision the
          // plate caused by saying the same thing twice. Main's call: the block
          // is where a drawing says its scale, the caption under the view is
          // where a table says it has none, and the note goes.
          notes: const <String>[],
        ),
      ],
    );
  }

  /// The general arrangement, from the model's own grid and members.
  BridgeResult generalPlanSheet({
    required GeneralPlanInput plan,
    required String sheetNo,
    // The project whose name goes on every block. Required, not defaulted: a
    // default is how the blank got in, and a sheet that does not say which
    // building it belongs to is a sheet nobody can file.
    required String project,
    required String title,
    String revision = 'A',
    PlateLanguage language = PlateLanguage.english,
  }) {
    final String? number = PlateRegister.refusalFor(sheetNo);
    if (number != null) {
      return BridgeResult(refusals: <String>[number]);
    }
    if (plan.columns.isEmpty) {
      return BridgeResult(
        refusals: <String>[
          language == PlateLanguage.arabic
              ? 'المسقط مافيهوش عمود، فمفيش لوحة'
              : 'The plan carries no column, so there is no plate',
        ],
      );
    }
    return BridgeResult(
      plates: <BridgePlate>[
        BridgePlate(
          block: TitleBlock(
            project: project,
            title: title,
            sheetNo: sheetNo,
            revision: revision,
            language: language,
          ),
          notes: <String>[_allDimensions(language)],
          viewsAt: (d) => GeneralPlan(input: plan, scaleDenominator: d).views(),
        ),
      ],
    );
  }

  String _calls(List<BeamBarSet> bars) => bars.map((b) => b.call).join(' + ');

  String _allDimensions(PlateLanguage language) =>
      language == PlateLanguage.arabic
          ? 'كل الأبعاد بالملليمتر.'
          : 'All dimensions in millimetres.';
}

/// One plate the bridge can build at any scale the layout tries.
class BridgePlate {
  const BridgePlate({
    required this.viewsAt,
    required this.block,
    this.notes = const <String>[],
  });

  /// The views built at a scale denominator, so a generator can size its text
  /// in printed millimetres instead of guessing the scale it will be drawn at.
  final List<PlateView> Function(double denominator) viewsAt;
  final TitleBlock block;
  final List<String> notes;

  PlateRequest at(double denominator) => PlateRequest(
        views: viewsAt(denominator),
        viewsAt: viewsAt,
        block: block,
        notes: notes,
      );
}

/// What a composed set hands back to the screen: files, or refusals.
class ExportResult {
  const ExportResult({
    this.pdfs = const <Uint8List>[],
    this.dxfs = const <String>[],
    this.refusals = const <String>[],
    this.lines = const <String>[],
    this.sheets = const <SheetLayout>[],
  });

  final List<Uint8List> pdfs;
  final List<String> dxfs;
  final List<String> refusals;

  /// One line per sheet: paper, scale, fill, smallest printed text.
  final List<String> lines;

  /// The composed sheets the files were written from, in the same order as
  /// [pdfs]. A page that shows the set can paint the sheet the file holds
  /// instead of a summary of it: one emitter draws both, so the picture and
  /// the PDF cannot disagree.
  final List<SheetLayout> sheets;

  bool get ok => refusals.isEmpty && pdfs.isNotEmpty;
}

/// Lays the plates out on one paper size and writes PDF and DXF for each sheet.
class PlateExporter {
  const PlateExporter();

  ExportResult write(
    List<BridgePlate> plates, {
    PaperSize size = PaperSize.a1,
    Uint8List? fontTtf,
    String fontName = 'PlateFace',
  }) {
    if (plates.isEmpty) {
      return const ExportResult(refusals: <String>['There is no plate to draw']);
    }
    // The scale is not chosen for looks: the sheet must print its smallest word
    // at 2.5 mm, so the layout is tried at each scale until the words are big
    // enough to read, and refused when no scale gets there.
    final refusals = <String>[];
    for (final d in const <double>[20, 25, 30, 40, 50]) {
      final result = const LayoutEngine().composeSet(
        plates: <PlateRequest>[for (final p in plates) p.at(d)],
        paper: Paper(size: size),
      );
      if (result.sheets.isEmpty) {
        refusals
          ..clear()
          ..addAll(<String>[
            for (final r in result.refusals) 'The set does not fit: $r',
          ]);
        continue;
      }
      final smallest = result.sheets
          .map((s) => s.smallestPrintedTextMm)
          .reduce((a, b) => a < b ? a : b);
      if (smallest < 2.5) {
        refusals
          ..clear()
          ..add('At 1:$d the smallest word prints at '
              '${smallest.toStringAsFixed(2)} mm, under the 2.5 mm a plate '
              'must print');
        continue;
      }
      final pdfs = <Uint8List>[];
      final dxfs = <String>[];
      final lines = <String>[];
      final unprintable = <String>[];
      var bad = <String>[];
      for (final sheet in result.sheets) {
        final tally = <String, int>{};
        final prims = const Emitter().sheet(sheet, tally: tally);
        final check = const SelfCheck().run(sheet, prims, tally: tally);
        bad = <String>[
          for (final f in check)
            if (!f.pass) 'Sheet ${sheet.sheetNumber} failed: ${f.check} - ${f.detail}',
        ];
        if (bad.isNotEmpty) break;
        final Uint8List pdf;
        try {
          pdf = const PdfWriter().write(
            prims,
            sheet.paper,
            title: sheet.block.title,
            fontTtf: fontTtf,
            fontName: fontName,
          );
        } on UnsupportedError catch (e) {
          // The sheet is drawn but cannot be printed: the writer has no glyph
          // for one of its words. Say which sheet and why, and leave that sheet
          // out - the other sheets are drawn and printable, and one unprintable
          // plate must not take the set with it.
          unprintable
              .add('Sheet ${sheet.sheetNumber} is not drawn: ${e.message}');
          continue;
        }
        pdfs.add(pdf);
        dxfs.add(const DxfWriter().write(prims));
        lines.add('${sheet.block.title}: ${sheet.paper.size.code} '
            '${sheet.scaleLabel}, fill '
            '${(sheet.fillRatio * 100).toStringAsFixed(0)}%, smallest '
            '${sheet.smallestPrintedTextMm.toStringAsFixed(2)} mm');
      }
      if (bad.isNotEmpty) {
        refusals
          ..clear()
          ..addAll(bad);
        continue;
      }
      if (unprintable.isNotEmpty && pdfs.isEmpty) {
        return ExportResult(refusals: unprintable);
      }
      return ExportResult(
        pdfs: pdfs,
        dxfs: dxfs,
        lines: lines,
        // What the layout refused travels with the sheets it did produce. A
        // set that is short - a plate whose sections did not fit this paper -
        // used to come back clean because only the print failures were
        // collected here, so the file looked complete and one sheet was
        // missing.
        refusals: <String>[...result.refusals, ...unprintable],
        sheets: result.sheets,
      );
    }
    return ExportResult(refusals: refusals);
  }
}
