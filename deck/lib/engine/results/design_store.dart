// Where a design lives once it has been computed.
//
// The app computed every design and kept none of them. A beam was designed on
// the beams screen and dropped; the report designed it again to print it, the
// drawing designed it a third time to draw its bars, and the takeoff a fourth
// to count them. Four call sites, four answers the day one of them is fed a
// different number, and no way for any of them to tell whether the design it
// holds is the design the engineer saw.
//
// So a design gets a home in the project: one module per family, one key
// (`design`) inside it, and one record per element keyed by the element's own
// key from the plan. The walls screen had already done this for its own inputs
// (`modules['walls']['design'][wallId]`), and this is that shape with the
// element key named per family instead of one screen's idea of it.
//
// A record is not just the numbers. It carries the inputs it was computed from
// and the engine that computed it, because a number with no provenance cannot
// say it is out of date: it looks exactly like a current one. With both beside
// it, a record can answer with a reason - the inputs moved, the engine moved,
// or there is no record at all - and a reason is what a reader can act on.
//
// Nothing here computes. The engine writes; everyone else reads.
import '../input/project/project.dart';

/// The shape of one stored record. Bumped when a record's own layout changes,
/// so a file written by an older build is read as unreadable rather than as a
/// record with fields missing.
const int kDesignRecordVersion = 1;

/// The key inside a family's module that holds its designs.
const String kDesignKey = 'design';

/// The key the walls family's derived designs are stored under.
///
/// Every other family stores its designs under `design`, but the walls screen
/// already keeps the engineer's own wall design inputs at
/// `modules['walls']['design'][wallId]` (walls_screen.dart:120, read at
/// walls_inputs_of.dart:235). A derived record written to that key would
/// replace his inputs with the engine's answer, which is the one thing this
/// store must never do. Renaming the existing key would need a migration of
/// every saved project for no gain, so the walls family carries the one
/// documented exception instead.
const String kWallDesignKey = 'designResult';

/// The key a family's input snapshot is stored under, once per family.
///
/// The snapshot is what the family's records are compared against: it holds the
/// inputs the family was designed on, named `module.key`, and a record carries
/// only its hash. Storing the inputs once per family rather than once per
/// element is what keeps a grade change from rewriting forty records to say the
/// same thing.
const String kDesignInputsKey = 'designInputs';

/// The element families a design is stored for.
///
/// The module names are the project's own and are not free to change: `slab`,
/// `footings` and `pileCap` already hold their family's inputs, and `walls`
/// already holds `walls.design`. A family that took a new module name would
/// split one family across two places in the file.
///
/// `beams` and `columns` are new modules, and they are deliberately not
/// `beam` and `column`: those two hold the section inputs (`beam/clearSpacing`,
/// `column/alphaTop`), and `model/beams` is not a design home at all - it is
/// the list of spans that carry no beam, read as `beamGaps` in the model.
enum DesignFamily {
  slab('slab'),
  columns('columns'),
  beams('beams'),
  footings('footings'),
  pileCaps('pileCap'),
  stairs('stair'),
  tieBeams('tieBeam'),
  walls('walls');

  const DesignFamily(this.module);

  /// The project module this family's designs live in.
  final String module;

  /// The key inside that module this family's derived designs live under.
  String get designKey =>
      this == DesignFamily.walls ? kWallDesignKey : kDesignKey;

  /// Whether [key] in [module] is a derived design rather than an input.
  ///
  /// The project's fingerprint asks this: a design is computed from the
  /// engineer's inputs, so it is not part of the project's identity. Two files
  /// of one building computed by two engines are one project, and a fingerprint
  /// that changed when a design was recomputed would make every copy, sync and
  /// duplicate check see a difference that is not there.
  static bool isDerivedKey(String module, String key) {
    for (final DesignFamily f in DesignFamily.values) {
      if (f.module != module) continue;
      if (f.designKey == key || key == kDesignInputsKey) return true;
    }
    return false;
  }
}

/// One element's design, with the inputs it was computed from.
class DesignRecord {
  const DesignRecord({
    required this.shared,
    this.own = const <String, Object?>{},
    required this.design,
    this.engine = kEngineVersion,
    this.version = kDesignRecordVersion,
  });

  /// The hash of the family's input snapshot this design was computed under.
  ///
  /// The inputs themselves are stored once per family, not once per element:
  /// most of what a design reads is the building, and a copy in every record
  /// would be the same numbers forty times over. The hash is what a record
  /// needs to know whether it still belongs to the building in front of it.
  final String shared;

  /// This element's own inputs: only the numbers that change its design and
  /// differ from the element beside it. A key that is the same for every
  /// element of the family belongs in the snapshot, and a key that does not
  /// change the design belongs nowhere - either way, putting it here would mark
  /// every element stale on every edit.
  final Map<String, Object?> own;

  /// What the engine returned, in the shape the sheet, the drawing and the
  /// takeoff each read. JSON-able only: a record that cannot be written to the
  /// file is a record that does not survive the app closing.
  final Map<String, Object?> design;

  /// The engine that produced it. A design computed by an older engine is not
  /// this engine's answer, whatever its inputs say.
  final int engine;

  /// The record layout, so an older file reads as unreadable rather than as a
  /// record with fields missing.
  final int version;

  Map<String, Object?> toJson() => <String, Object?>{
    'v': version,
    'engine': engine,
    'shared': shared,
    'own': own,
    'design': design,
  };

  /// Null when the value is not a record this build can read. A record from a
  /// newer layout is unreadable here, not partly readable: half a design
  /// printed as a whole one is worse than no design and a sentence.
  static DesignRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? v = raw['v'];
    if (v is! int || v > kDesignRecordVersion) return null;
    final Object? shared = raw['shared'];
    final Object? own = raw['own'];
    final Object? design = raw['design'];
    if (shared is! String || own is! Map || design is! Map) return null;
    return DesignRecord(
      shared: shared,
      own: own.cast<String, Object?>(),
      design: design.cast<String, Object?>(),
      engine: (raw['engine'] as num?)?.toInt() ?? 0,
      version: v,
    );
  }
}

/// What a stored design is worth right now, and why.
///
/// Three states, and the stale one always carries its reason. "Out of date"
/// with nothing else reads the same as a failure; "the concrete grade moved"
/// tells the reader what to look at, and it is the sentence a sheet can print.
class DesignStatus {
  const DesignStatus._(this.state, this.key, this.args, this.movedInputs);

  /// No record. Not a design of zero: this element has not been designed, and
  /// the sheet says so instead of printing a number.
  const DesignStatus.absent()
    : this._(DesignState.absent, 'design.absent', const <String>[], const <String>[]);

  /// A record whose inputs and engine still match.
  const DesignStatus.current()
    : this._(DesignState.current, 'design.current', const <String>[], const <String>[]);

  /// A record computed from inputs that have since moved.
  DesignStatus.staleInputs(List<String> moved)
    : this._(
        DesignState.stale,
        'design.stale.inputs',
        <String>[moved.join(', ')],
        List<String>.unmodifiable(moved),
      );

  /// A record computed by another engine.
  DesignStatus.staleEngine(int stored, int current)
    : this._(DesignState.stale, 'design.stale.engine', <String>[
        '$stored',
        '$current',
      ], const <String>[]);

  final DesignState state;

  /// The engine's key for the sentence, resolved in the reader's language
  /// where it is printed. A sentence composed here would be English on an
  /// Arabic sheet.
  final String key;

  /// The slots that key's sentence takes.
  final List<String> args;

  /// The input names that moved, when the reason is an input change.
  final List<String> movedInputs;

  bool get isCurrent => state == DesignState.current;
  bool get isStale => state == DesignState.stale;
  bool get isAbsent => state == DesignState.absent;
}

/// The three states a stored design can be in.
enum DesignState { absent, current, stale }

/// A stored design and what it is worth.
class DesignRead {
  const DesignRead(this.record, this.status);

  /// The record as stored, or null when there is none.
  final DesignRecord? record;

  final DesignStatus status;

  /// The design to use, or null when there is nothing to use: absent, or stale
  /// and not yet recomputed. A stale record is never handed back as if it were
  /// current - that is the whole point of keeping its inputs beside it.
  Map<String, Object?>? get usable =>
      status.isCurrent ? record?.design : null;
}

/// The project's design store: one reader, one writer, no computation.
class DesignStore {
  DesignStore(this.project);

  final Project project;

  /// Every record this family holds, keyed by the element's own key.
  Map<String, DesignRecord> readFamily(DesignFamily family) {
    final Object? raw = project.modules[family.module]?[family.designKey];
    if (raw is! Map) return const <String, DesignRecord>{};
    final Map<String, DesignRecord> out = <String, DesignRecord>{};
    for (final MapEntry<Object?, Object?> e in raw.entries) {
      final DesignRecord? r = DesignRecord.fromJson(e.value);
      if (r != null && e.key is String) out[e.key! as String] = r;
    }
    return out;
  }

  /// The inputs this family was designed on, or null when nothing has stored
  /// them yet.
  Map<String, Object?>? readSnapshot(DesignFamily family) {
    final Object? raw = project.modules[family.module]?[kDesignInputsKey];
    return raw is Map ? raw.cast<String, Object?>() : null;
  }

  /// Stores the family's input snapshot, and returns whether it changed.
  ///
  /// Written only when it differs, like every other derived write: a snapshot
  /// re-asserted on every rebuild would rewrite the project on every read.
  bool writeSnapshot(DesignFamily family, Map<String, Object?> snapshot) {
    final Object? raw = project.modules[family.module]?[kDesignInputsKey];
    if (raw is Map && sameValue(raw, snapshot)) return false;
    project.setDerivedValue(family.module, kDesignInputsKey, snapshot);
    return true;
  }

  /// One element's record and its standing against the building in front of it.
  ///
  /// [snapshot] is the family's inputs now, and [own] is this element's own
  /// numbers now. Both are compared: the shared half names the building's field
  /// that moved (`slab.fcu`), the own half names this element's.
  DesignRead read(
    DesignFamily family,
    String key, {
    required Map<String, Object?> snapshot,
    Map<String, Object?> own = const <String, Object?>{},
  }) {
    final DesignRecord? r = DesignRecord.fromJson(
      (project.modules[family.module]?[family.designKey] as Map?)?[key],
    );
    if (r == null) return const DesignRead(null, DesignStatus.absent());
    // The engine first: every number an older engine produced is dead, however
    // unchanged the inputs are, and naming an input would send the reader to
    // the wrong field.
    if (r.engine != kEngineVersion) {
      return DesignRead(r, DesignStatus.staleEngine(r.engine, kEngineVersion));
    }
    final Map<String, Object?> stored =
        readSnapshot(family) ?? const <String, Object?>{};
    final List<String> sharedMoved = movedKeys(stored, snapshot);
    if (sharedMoved.isNotEmpty) {
      return DesignRead(r, DesignStatus.staleInputs(sharedMoved));
    }
    final List<String> ownMoved = <String>[
      for (final String k in movedKeys(r.own, own)) 'own.$k',
    ];
    if (ownMoved.isNotEmpty) {
      return DesignRead(r, DesignStatus.staleInputs(ownMoved));
    }
    return DesignRead(r, const DesignStatus.current());
  }

  /// The keys whose value differs between two maps of inputs, sorted.
  ///
  /// Named, not counted: "this design is out of date" tells a reader nothing he
  /// can act on, and "slab.fcu moved" tells him which field to look at.
  static List<String> movedKeys(
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) {
    final Set<String> keys = <String>{...before.keys, ...after.keys};
    final List<String> moved = <String>[
      for (final String k in keys)
        if (!sameValue(before[k], after[k])) k,
    ];
    moved.sort();
    return moved;
  }

  /// Stores one element's design, and returns whether the project changed.
  ///
  /// A write that changes nothing does not touch the project at all. A design
  /// is derived from the engineer's inputs, not entered by him, so it is
  /// written through [Project.setDerivedValue]: the file keeps it, and the
  /// project's `modified` stamp stays what it means - he changed something.
  bool write(DesignFamily family, String key, DesignRecord record) {
    final Object? raw = project.modules[family.module]?[family.designKey];
    final Map<String, Object?> design =
        raw is Map ? raw.cast<String, Object?>() : <String, Object?>{};
    final Object? existing = design[key];
    if (existing is Map && sameValue(existing, record.toJson())) return false;
    design[key] = record.toJson();
    project.setDerivedValue(family.module, family.designKey, design);
    return true;
  }

  /// Stores a whole family at once, so a run that designs twelve pads writes
  /// once instead of twelve times.
  ///
  /// Returns the keys that changed or went. A family already stored exactly as
  /// computed returns empty and does not touch the project.
  List<String> writeFamily(
    DesignFamily family,
    Map<String, DesignRecord> records,
  ) {
    final Map<String, DesignRecord> existing = readFamily(family);
    final List<String> changed = <String>[
      for (final MapEntry<String, DesignRecord> e in records.entries)
        if (!sameValue(existing[e.key]?.toJson(), e.value.toJson())) e.key,
    ];
    final List<String> gone = <String>[
      for (final String k in existing.keys)
        if (!records.containsKey(k)) k,
    ];
    if (changed.isEmpty && gone.isEmpty) return const <String>[];
    final Map<String, Object?> design = <String, Object?>{
      for (final MapEntry<String, DesignRecord> e in records.entries)
        e.key: e.value.toJson(),
    };
    project.setDerivedValue(family.module, family.designKey, design);
    return <String>[...changed, for (final String k in gone) k]..sort();
  }

  /// Takes one element's design out, so a later read answers absent.
  bool clear(DesignFamily family, String key) {
    final Object? raw = project.modules[family.module]?[family.designKey];
    if (raw is! Map || !raw.containsKey(key)) return false;
    final Map<String, Object?> design = raw.cast<String, Object?>();
    design.remove(key);
    project.setDerivedValue(family.module, family.designKey, design);
    return true;
  }
}

/// Structural equality for the JSON-able values a record holds.
///
/// `==` on two maps compares identity, so two identical records read from two
/// runs would compare unequal and every read would look like a change. A design
/// that re-asserts itself on every rebuild is exactly what this store exists to
/// stop.
bool sameValue(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final Object? k in a.keys) {
      if (!b.containsKey(k)) return false;
      if (!sameValue(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!sameValue(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is num && b is num) return a == b;
  return a == b;
}
