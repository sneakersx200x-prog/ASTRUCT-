// The index the assistant answers from.
//
// It holds no number of its own. Everything it answers with is the app's own:
// the check rows `checksForModel` collected from the project's designs, the bar
// schedule those designs produced, and the clause each row states. If the app
// did not compute something, the index carries the row that says so and what it
// waits on, instead of a number from anywhere else.

import '../engine/design/schedule/schedule_engine.dart';
import '../engine/input/project/project.dart';
import '../engine/design/slab/slab_schedule.dart';
import '../engine/results/checks_for_model.dart';
import '../engine/results/project_reading.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../widgets/gap_name.dart';

/// One line of a bar schedule, as the assistant reports it.
class SteelRow {
  const SteelRow({
    required this.element,
    required this.member,
    required this.bars,
    this.status = '',
    this.note = '',
  });

  /// The element the row belongs to: a beam line's mark, or a panel's id.
  final String element;

  /// What the row is, in the schedule's own words.
  final String member;

  /// The bars, in the schedule's own words: bottom, top, stirrups.
  final String bars;

  /// The row's own state, as the schedule states it.
  final String status;

  final String note;

  String get searchText => '$element $member $bars $status $note'.toLowerCase();
}

/// Something the app did not compute, with the reason it gives.
class MissingRow {
  const MissingRow({
    required this.element,
    required this.what,
    required this.why,
    this.needsInput = '',
  });

  final String element;

  /// The check that was not computed, in the app's words.
  final String what;

  /// What it waits on, in the app's words.
  final String why;

  /// The input id the required-inputs card can open, when the row names one.
  final String needsInput;

  String get searchText => '$element $what $why $needsInput'.toLowerCase();
}

/// A clause the app cites, with the rows that cite it.
class ClauseEntry {
  const ClauseEntry({
    required this.reference,
    required this.page,
    required this.sample,
    required this.count,
  });

  final String reference;
  final String page;

  /// One check name that carries this clause, so the entry says what it governs.
  final String sample;

  /// How many rows cite it.
  final int count;

  String get searchText => '$reference $page $sample'.toLowerCase();
}

class AssistantIndex {
  AssistantIndex({
    required this.hasProject,
    required this.checks,
    required this.steel,
    required this.missing,
    required this.clauses,
    required this.labels,
    required this.gaps,
    this.project,
    this.computing = false,
  });

  /// False when no project is open at all.
  final bool hasProject;

  /// True when the design is still being computed: the index is empty because
  /// the answer is not in yet, not because the answer is nothing. A page that
  /// printed "0 checks" for that would be printing a design result it does not
  /// have, and the reader would take the zero for the answer.
  final bool computing;

  /// The app's own check rows.
  final List<ElementCheck> checks;

  final List<SteelRow> steel;
  final List<MissingRow> missing;
  final List<ClauseEntry> clauses;

  /// Element id to the name a reader knows it by.
  final Map<String, String> labels;

  /// What stands between the project and a design: the model's own missing
  /// inputs, or the slab's, in the app's words.
  final List<String> gaps;

  /// The open project, so a correction can read the value it is about to
  /// replace. The assistant reads a number; it never carries one, and the
  /// "from" in a proposal is read here at the moment the proposal is made.
  final Project? project;

  bool get empty => checks.isEmpty && steel.isEmpty && missing.isEmpty;

  /// Read the open project. Null-safe by construction: a project that is not
  /// open, or that does not hold what the model needs, produces gaps rather
  /// than a design.
  /// The index built for this exact state of the project, kept for the session.
  ///
  /// Building it is the page's whole open cost - 1.3 s against 95 ms for fifty
  /// replayed questions - so a second open of the same conversation on the same
  /// values should not pay it again. The key is the project itself and how many
  /// times its values have been written (`Project.writeCount`, a session stamp):
  /// a write bumps the count and the next open builds again, and a different
  /// project - or the same one reloaded from disk, which is a new object - is a
  /// different key. Nothing else invalidates it, because nothing else can change
  /// what the index reads.
  static final Map<String, AssistantIndex> _cache = <String, AssistantIndex>{};

  static String _cacheKey(AppState app) {
    final Project? p = app.project;
    if (p == null) return 'none';
    return '${identityHashCode(p)}|${p.writeCount}';
  }

  /// The index for this project state, built once per state.
  static AssistantIndex of(AppState app) {
    final String key = _cacheKey(app);
    final AssistantIndex? hit = _cache[key];
    if (hit != null) return hit;
    final AssistantIndex built = build(app);
    // A computing index is not an answer: caching it would keep the page
    // empty for the rest of the session once the design landed.
    if (built.computing) return built;
    // One entry is enough for the conversation in front of him; the map is
    // cleared rather than grown, so a long session does not hold every design
    // it ever built.
    _cache
      ..clear()
      ..[key] = built;
    return built;
  }

  static AssistantIndex build(AppState app) {
    final p = app.project;
    if (p == null) {
      return AssistantIndex(
        hasProject: false,
        checks: const <ElementCheck>[],
        steel: const <SteelRow>[],
        missing: const <MissingRow>[],
        clauses: const <ClauseEntry>[],
        labels: const <String, String>{},
        gaps: <String>[tr('no project is open')],
      );
    }
    final m = app.model;
    if (m == null) {
      return AssistantIndex(
        hasProject: true,
        checks: const <ElementCheck>[],
        steel: const <SteelRow>[],
        missing: const <MissingRow>[],
        clauses: const <ClauseEntry>[],
        labels: const <String, String>{},
        // The gaps are storage keys. `gapName` is the one place that turns
        // them into words, and the assistant prints them to the reader: a raw
        // `slabThicknessM` on the page is the identifier the raw-key guard
        // exists to keep off a screen.
        gaps: <String>[for (final String g in app.modelGaps) gapName(g)],
      );
    }

    // The reading the app already runs off the UI thread, not a second one on
    // it: this call was the assistant page's whole open cost, 6.9 s of a
    // blocked frame. A reading that has not landed yet says so - the index is
    // computing, not empty - and the page draws the dash until it does.
    final ProjectReading? reading = app.reading();
    if (reading == null) {
      return AssistantIndex(
        hasProject: true,
        computing: true,
        checks: const <ElementCheck>[],
        steel: const <SteelRow>[],
        missing: const <MissingRow>[],
        clauses: const <ClauseEntry>[],
        labels: const <String, String>{},
        gaps: const <String>[],
        project: p,
      );
    }
    final List<ElementCheck> checks = checksForModel(reading);

    final Map<String, String> labels = <String, String>{};
    for (final ElementCheck c in checks) {
      labels.putIfAbsent(c.elementId, () => c.elementLabel(trf));
    }

    final List<SteelRow> steel = <SteelRow>[];
    final BarSchedule? schedule = reading.schedule;
    if (schedule != null) {
      for (final ScheduleRow r in schedule.rows) {
        steel.add(SteelRow(
          element: r.mark,
          member: r.member,
          bars: '${r.bottomBars} · ${r.topBars} · ${r.stirrups}',
          status: r.status,
          note: r.section,
        ));
      }
      for (final SlabMark k in schedule.slabMarks) {
        final SlabScheduleRow r = k.row;
        steel.add(SteelRow(
          element: k.panel,
          member: '${r.mark} · ${tr('Slab')}',
          bars: r is SlabBarRow
              ? '${r.role}: ${r.number} × ${r.bar.call}'
              : tr('no bar was chosen for this panel'),
        ));
      }
    }

    final List<MissingRow> missing = <MissingRow>[];
    for (final ElementCheck c in checks) {
      if (!c.notComputed) continue;
      missing.add(MissingRow(
        element: c.elementId,
        what: c.check.name(),
        why: c.check.hasFillIn ? c.check.fillIn() : c.check.note(),
        needsInput: c.check.needsInput,
      ));
    }

    final Map<String, List<ElementCheck>> byClause = <String, List<ElementCheck>>{};
    for (final ElementCheck c in checks) {
      final String ref = c.check.source.reference.trim();
      if (ref.isEmpty) continue;
      byClause.putIfAbsent(ref, () => <ElementCheck>[]).add(c);
    }
    final List<ClauseEntry> clauses = <ClauseEntry>[
      for (final MapEntry<String, List<ElementCheck>> e in byClause.entries)
        ClauseEntry(
          reference: e.key,
          page: e.value.first.check.source.page,
          sample: e.value.first.check.name(),
          count: e.value.length,
        ),
    ];

    final List<String> gaps = <String>[
      ...?reading.slabs?.missing,
      ...?reading.slabs?.refused,
    ];

    return AssistantIndex(
      hasProject: true,
      project: p,
      checks: checks,
      steel: steel,
      missing: missing,
      clauses: clauses,
      labels: labels,
      gaps: gaps,
    );
  }

  List<ElementCheck> checksFor(String id) =>
      checks.where((c) => c.elementId.toLowerCase() == id.toLowerCase()).toList();

  List<SteelRow> steelFor(String id) =>
      steel.where((s) => s.element.toLowerCase() == id.toLowerCase()).toList();

  List<MissingRow> missingFor(String id) =>
      missing.where((m) => m.element.toLowerCase() == id.toLowerCase()).toList();

  /// The ids a question can name.
  List<String> get elementIds => labels.keys.toList();
}
