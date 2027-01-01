// One project: the numbers he typed, the workbook it was edited against, and
// the timestamps.
//
// It lived in the store, next to the code that writes it to disk, so a model
// that only wanted to read a value had to import the file layer with it. The
// model is an input; the file layer is the app's business. They are apart now.
import 'dart:convert';
import '../tools/number_input.dart';


const int kSchemaVersion = 3;

/// The model the numbers in a project were computed with. Bumped whenever a
/// change moves a computed number, so a project saved by an older model can say
/// so instead of quietly showing numbers from an engine that no longer exists.
const int kEngineVersion = 2;

/// One project: the numbers the user typed, the workbook it was edited against,
/// and the timestamps. Modules are keyed by name so a new screen adds a key
/// without a schema change.
/// The two model numbers the required-inputs card asks for, named once.
///
/// A screen, a test and the card all have to write or read the same key, and a
/// literal in three places is three homes for one name: the day the key moves,
/// two of them keep writing the old one and nothing says so. `storeyHeights`
/// holds one height per storey; `slabThicknessM` holds the slab's thickness in
/// metres, and absent is "nobody entered it", not zero.
const String kModelStoreyHeightsKey = 'storeyHeights';
const String kModelSlabThicknessKey = 'slabThicknessM';

/// The three numbers the deflection needs and the print leaves to the designer,
/// and the mark that says the value in the project is the app's own default
/// rather than one the engineer entered.
///
/// They are here because of what their absence cost: the beam reads the
/// sustained share out of the project, so a project that never opened the slab
/// page had no share, and every beam and every panel came out NOT COMPUTED -
/// thirteen rows on the reference building with the three keys cleared. A check
/// that never runs is not a check that passes, and the reader was told the
/// number was missing without being told it had a default.
///
/// The defaults are the app's judgement and they say so: cl. 4-3-1-2 prints
/// Eq [4-80] and gives the sustained share no value (pp.4-63 and 4-64), and the
/// two duration factors are read off figure (4-31) p.4-62 at ages the designer
/// chooses. Every write of these keys by anyone but this constructor takes the
/// mark off, so the row stops calling the number the app's.
const String kSustainedLiveStoreKey = 'sustainedLiveFraction';
const String kZetaLongTermStoreKey = 'zeta1';
const String kZetaFinishesStoreKey = 'zeta2';

/// The key that carries "the app chose this number" for a store key.
String defaultMarkKey(String storeKey) => '${storeKey}IsDefault';

/// 0.30 of the live load sustained: an ordinary residential floor. A share
/// higher than the building's own would under-report the deflection, which is
/// why the row that uses it says it is the app's and not the engineer's.
const double kSustainedLiveDefault = 0.30;

/// The two duration factors of Eq 4-73 at five years and at three months, the
/// two ages the slab page opens on (figure 4-31, p.4-62).
const double kZetaLongTermDefault = 2.00;
const double kZetaFinishesDefault = 1.20;

class Project {
  Project({
    required this.name,
    String? id,
    this.engineVersion = kEngineVersion,
    Map<String, Map<String, dynamic>>? modules,
    this.sourceBuild,
    this.sourceSha,
    DateTime? created,
    DateTime? modified,
  }) : modules = modules ?? <String, Map<String, dynamic>>{},
       id = id ?? newProjectId(),
       created = created ?? DateTime.now(),
       modified = modified ?? DateTime.now() {
    // A project that has just been made carries the three, marked. A project
    // loaded from disk keeps whatever it holds: a number it never had is not a
    // number this constructor can put in it.
    if (modules == null) {
      final Map<String, dynamic> slab =
          this.modules.putIfAbsent('slab', () => <String, dynamic>{});
      for (final (String key, double value) in <(String, double)>[
        (kSustainedLiveStoreKey, kSustainedLiveDefault),
        (kZetaLongTermStoreKey, kZetaLongTermDefault),
        (kZetaFinishesStoreKey, kZetaFinishesDefault),
      ]) {
        slab[key] = value;
        slab[defaultMarkKey(key)] = 1;
      }
    }
  }

  /// The project's own identity, and the name of its file.
  ///
  /// It used to be the name the engineer typed, which made the identity of a
  /// project a thing he could change: a rename moved the file, a rename that
  /// failed to remove the old one left two files carrying one project, and a
  /// delete had to work out which file a project was from the name it happened
  /// to be showing. The id is made once and never changes; the name is a label
  /// on it.
  final String id;

  String name;

  /// The other projects on this phone that carry this one's numbers, when the
  /// old rename left two files for one project. Empty for a project that is
  /// alone. The list shows it and the engineer chooses; nothing is removed for
  /// him, because the copy that looks older may be the one he kept editing.
  List<Project> duplicates = <Project>[];

  bool get hasDuplicate => duplicates.isNotEmpty;

  final Map<String, Map<String, dynamic>> modules;
  String? sourceBuild;
  String? sourceSha;

  /// The model this project's numbers were computed with.
  int engineVersion;

  /// True when the project was saved by an older model: it still opens, and it
  /// says so, because its numbers came from an engine that has changed.
  bool get fromOlderEngine => engineVersion < kEngineVersion;
  DateTime created;
  DateTime modified;

  /// The file this project lives in. It does not move when the name changes.
  String get fileName => '$id.json';

  T? value<T>(String module, String key) {
    final v = modules[module]?[key];
    return v is T ? v : null;
  }

  /// Whether this project holds a value at all.
  ///
  /// The difference between "he entered 12.500" and "the app opened on 12.500"
  /// is the difference between a datum and a default, and a level computed on a
  /// default is a level nobody set. A screen that needs the distinction asks
  /// this instead of comparing the number to the default.
  bool has(String module, String key) {
    final m = modules[module];
    if (m == null || !m.containsKey(key)) return false;
    final v = m[key];
    return v != null;
  }

  /// The value the project holds, or null when it holds none.
  ///
  /// The difference between "not entered" and zero is the difference between an
  /// empty field and a number he typed. A read that falls back to 0 makes the
  /// two the same number, and the screen then shows 0 for a field nobody filled
  /// in. A caller that needs a number can still write `?? 0`; what it cannot do
  /// is get one without knowing it made that choice.
  double? maybeNumber(String module, String key) {
    final v = modules[module]?[key];
    // A project saved before the screens gated their parse can hold a NaN or an
    // Infinity: `double.tryParse` returns both as numbers. Read as "not
    // entered", the way every screen and engine reads a missing number, so a
    // file written by an older build cannot design on one.
    if (v is num) {
      final double d = v.toDouble();
      return d.isFinite ? d : null;
    }
    if (v is String) return parseNumber(v);
    return null;
  }

  double number(String module, String key, double fallback) {
    final v = modules[module]?[key];
    if (v is num) {
      final double d = v.toDouble();
      return d.isFinite ? d : fallback;
    }
    if (v is String) return parseNumber(v) ?? fallback;
    return fallback;
  }

  List<double> numbers(String module, String key, List<double> fallback) {
    final v = modules[module]?[key];
    if (v is List) {
      final out = v.whereType<num>().map((e) => e.toDouble()).toList();
      if (out.isNotEmpty) return out;
    }
    return fallback;
  }

  /// Takes a key out of the project, so [has] answers false for it again.
  /// An emptied field is an input he withdrew, not an input of zero.
  /// A yes/no the project holds, or null when it holds none. Null is not
  /// false: a flag nobody answered is a question, and `?? false` answers it.
  bool? maybeBool(String module, String key) {
    final v = modules[module]?[key];
    if (v is bool) return v;
    if (v is String) {
      if (v == 'true') return true;
      if (v == 'false') return false;
    }
    return null;
  }

  /// The project's own list of words, or [fallback] when it holds none.
  ///
  /// The sibling of [numbers], for a list that is not arithmetic: the columns
  /// taken off the grid are 'i,j' grid keys, and a grid key is a name.
  List<String> strings(String module, String key, List<String> fallback) {
    final v = modules[module]?[key];
    if (v is List) {
      final out = v.whereType<String>().toList();
      if (out.isNotEmpty) return out;
    }
    return fallback;
  }

  void clear(String module, String key) {
    modules[module]?.remove(key);
    modified = DateTime.now();
    writeCount++;
  }

  void setValue(String module, String key, Object? value) {
    modules.putIfAbsent(module, () => <String, dynamic>{})[key] = value;
    // The mark says "the app chose this number". The first write of the key by
    // anyone - a page, an import, a test - makes the number theirs, and the mark
    // goes here rather than in each of the callers.
    if (module == 'slab' &&
        (key == kSustainedLiveStoreKey ||
            key == kZetaLongTermStoreKey ||
            key == kZetaFinishesStoreKey)) {
      modules[module]!.remove(defaultMarkKey(key));
    }
    modified = DateTime.now();
    writeCount++;
  }

  /// Writes a value the engine derived, not a value the engineer entered.
  ///
  /// `modified` and `writeCount` both mean "the engineer changed this file":
  /// the first is what makes the app ask him to save, the second is what every
  /// cache in the app keys on. A design is computed from his inputs, so storing
  /// it may claim neither - otherwise the app spends its life telling him he
  /// has unsaved changes he did not make, and every cache misses on every
  /// rebuild. The value is still saved with the file when he does save, and it
  /// is read back the same way any other value is.
  /// The first value in the project that a JSON file cannot hold, or null.
  ///
  /// `jsonEncode` throws on NaN and on infinity, and that throw lands in the
  /// save, one step away from the field that put the number there: the whole
  /// file then stops saving, and every later keystroke reports the same failure
  /// without naming a field.
  String? firstNonFiniteValue() {
    for (final MapEntry<String, Map<String, dynamic>> m in modules.entries) {
      for (final MapEntry<String, dynamic> e in m.value.entries) {
        final Object? v = e.value;
        if (v is double && !v.isFinite) return '${m.key}.${e.key}';
        if (v is List) {
          for (int i = 0; i < v.length; i++) {
            final Object? x = v[i];
            if (x is double && !x.isFinite) return '${m.key}.${e.key}[$i]';
          }
        }
      }
    }
    return null;
  }

  void setDerivedValue(String module, String key, Object? value) {
    modules.putIfAbsent(module, () => <String, dynamic>{})[key] = value;
  }

  /// Takes a derived value out without marking the project modified.
  bool clearDerivedValue(String module, String key) {
    final Map<String, dynamic>? m = modules[module];
    if (m == null || !m.containsKey(key)) return false;
    m.remove(key);
    return true;
  }

  /// How many times this project's values have been written in this session.
  ///
  /// A stamp, not data: it is not saved and it means nothing across sessions.
  /// It exists so a reader that caches an expensive result can key the cache on
  /// the values themselves instead of on a notifier some writer has to remember
  /// to bump - a cache keyed on a remembered bump goes stale the first time a
  /// screen writes the project directly, which four screens did.
  int writeCount = 0;

  Map<String, dynamic> toJson() => {
    'schema': kSchemaVersion,
    'engine': engineVersion,
    'id': id,
    'name': name,
    'created': created.toIso8601String(),
    'modified': modified.toIso8601String(),
    'source': {'build': sourceBuild, 'sha': sourceSha},
    'modules': modules,
  };

  static Project fromJson(Map<String, dynamic> json) {
    final schema = json['schema'];
    if (schema is! int || schema > kSchemaVersion) {
      throw FormatException(
        'project schema $schema is newer than $kSchemaVersion',
      );
    }
    final modules = <String, Map<String, dynamic>>{};
    final raw = json['modules'];
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) modules['$k'] = v.map((a, b) => MapEntry('$a', b));
      });
    }
    final src = json['source'];
    _migrate(modules, schema);
    return Project(
      name: (json['name'] as String?) ?? 'مشروع',
      // A file written before the id existed has none: one is made for it and
      // the store writes it under that id the first time it is read, so the
      // migration happens once and nothing has to be renamed by hand.
      id: json['id'] as String?,
      // A file written before the tag existed is from the first model, and it
      // says so rather than passing itself off as current.
      engineVersion: (json['engine'] as num?)?.toInt() ?? 1,
      modules: modules,
      sourceBuild: src is Map ? src['build'] as String? : null,
      sourceSha: src is Map ? src['sha'] as String? : null,
      created:
          DateTime.tryParse((json['created'] as String?) ?? '') ??
          DateTime.now(),
      modified:
          DateTime.tryParse((json['modified'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

/// Brings a project written by an older version up to this one, in place.
///
/// Version 1 held one storey height for the whole building. Version 2 holds one
/// per storey, so the old value is repeated for every storey the project has:
/// nothing is invented and nothing is lost, the building is the one it was.
void _migrate(Map<String, Map<String, dynamic>> modules, int schema) {
  _moveLegacySoilKeys(modules);
  if (schema >= 2) return;
  final model = modules['model'];
  if (model == null) return;
  if (model.containsKey('storeyHeights')) return;
  // Nothing is invented here. This used to fill five storeys of 3.1 m when the
  // project held neither, and the design then worked on a building nobody
  // described: the storey heights are the one input a wall load follows, so a
  // made-up 3.1 m came back as wrong steel. The single height of the older
  // schema is repeated only when the project really holds it and really holds
  // a storey count.
  final floors = (model['floors'] as num?)?.toInt();
  final height = (model['storeyHeightM'] as num?)?.toDouble();
  if (floors == null || height == null) return;
  model['storeyHeights'] = List<double>.filled(floors < 1 ? 1 : floors, height);
}

/// The soil numbers had a home each on the footings card before the soil card
/// became their one home: `footings/qAllow`, `footings/foundingDepth` and
/// `footings/soilDensity`. Nothing writes them any more. A project saved then
/// still carries them, and a key nothing writes that something still reads is
/// a trap: the next reader sizes a pad on a number the engineer is not looking
/// at.
///
/// So they are moved where the design reads them and taken out of the file, at
/// the one moment the file is opened. The soil card's number wins when a
/// project carries both - it is the one the engineer saw.
void _moveLegacySoilKeys(Map<String, Map<String, dynamic>> modules) {
  Map<String, dynamic> card() =>
      modules.putIfAbsent('soil', () => <String, dynamic>{});
  final footings = modules['footings'];
  if (footings != null) {
    const Map<String, String> moves = <String, String>{
      'qAllow': 'bearing',
      'foundingDepth': 'foundingDepth',
      'soilDensity': 'unitWeight',
    };
    for (final MapEntry<String, String> e in moves.entries) {
      final value = footings.remove(e.key);
      if (value == null) continue;
      card().putIfAbsent(e.value, () => value);
    }
  }
  // The ground block's own copy of the founding level, moved for the same
  // reason and by the same rule. Nothing in `lib` writes it - the two writers
  // under `tool/` are drawing tools - so it cannot be the current level of any
  // project this app saved: it is a level an older build left in the block.
  // Left in place it answers the read order's second entry, so a project that
  // also has the soil card's level carries two numbers and the one nobody can
  // see decides when the card's is cleared. Moved here, the block holds no
  // level at all and the card's number is the only one there is.
  final geotech = modules['geotech'];
  final blockLevel = geotech?.remove('foundingDepth');
  if (blockLevel != null) {
    card().putIfAbsent('foundingDepth', () => blockLevel);
  }
}

/// A new project's identity: the clock in microseconds plus a counter, so two
/// projects made in the same microsecond still differ. It is not a security
/// token and does not need to be one; it only has to be unique among this
/// phone's projects and stable for the life of the project.
int _idCounter = 0;
String newProjectId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_idCounter++).toRadixString(36)}';

/// The folder projects live in now, and the one the first builds used. The
/// rename is the app's, not the user's: a phone that has run the old build has
/// his projects in the old folder, and losing one of those is not acceptable.
const String kProjectsFolder = 'astruct-projects';
const String kLegacyProjectsFolder = 'mansha-projects';

/// Written into the new folder once every file from the old one is in it.
/// Informational: the app decides by comparing files, never by this marker.
const String kMigrationMarker = '.migrated-from-mansha';

/// A storage step that failed, named so the screen can say where it happened
/// instead of swallowing it. The path is the one the app tried, on the phone.
