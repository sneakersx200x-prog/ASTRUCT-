// The joint rows the portal frame page made, kept on the project.
//
// The frame page designs a frame and prints its nine joint rows; the results
// board could not read them, and running the portal frame inside a results
// board is the defect this evening was spent removing from seven screens. So
// the page stores what it made and the board reads it.
//
// A stored result is a design, and a design that is not keyed to the thing it
// describes goes stale in silence - a row printing «6 joints, none failing»
// over a frame whose depth changed an hour ago. The key is a fingerprint of the
// project's own values, so any later edit makes the stored result absent rather
// than old. Absent, not zero: the row then says the joints are checked on the
// frame page, which is true.
//
// The key is the values and not the clock on purpose. `modified` moves on every
// write and on every save, so a key taken from it would invalidate the result
// on the write that created it, and again on the save that persisted it: the
// page would store, rebuild, store. A save that changes no number is not a
// change to the design.
import 'dart:convert';

import '../../input/project/project.dart';
import 'frame_joint_checks.dart';


/// One joint row, kept as the frame page made it.
///
/// The page built nine rows and stored two numbers about them, so the board
/// could say "six checked, none failing" and could not print one of the nine.
/// A count is not a row: a reader who wants to know which clause failed has to
/// open the frame page, and a board that only counts agrees with itself.
///
/// The two sentences are resolved here, where the row is made, and not where it
/// is printed. The row is a screen row, and its note comes from the screen's
/// dictionary - the same call the page makes - so the page and the board print
/// one sentence from one entry instead of two lookups that can drift.
class FrameJointRow {
  const FrameJointRow({
    required this.key,
    required this.item,
    required this.text,
    required this.state,
    required this.clause,
    required this.page,
    required this.atMost,
    this.value,
    this.limit,
    this.unit = '',
    this.decimals = 0,
    this.noteEn = '',
    this.noteAr = '',
  });

  /// The row's stable key inside the frame: `a1`, `b1`, `c3`.
  final String key;

  /// The clause's own letter: 'أ', 'ب' or 'ج'.
  final String item;

  /// The requirement, as the key the page resolves.
  final String text;

  final FrameJointCheckState state;
  final double? value;
  final double? limit;
  final String unit;
  final int decimals;

  /// The clause and the printed page this row comes from.
  final String clause;
  final String page;

  /// True where the clause puts a ceiling on the value rather than a floor.
  final bool atMost;

  /// The note in both languages, as the page prints it.
  final String noteEn, noteAr;

  factory FrameJointRow.of(FrameJointCheck c) => FrameJointRow(
    key: c.key,
    item: c.item,
    text: c.text,
    state: c.state,
    clause: c.clause,
    page: c.page,
    atMost: c.atMost,
    value: c.value,
    limit: c.limit,
    unit: c.unit,
    decimals: c.decimals,
    noteEn: c.noteIn(arabic: false),
    noteAr: c.noteIn(arabic: true),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'key': key,
    'item': item,
    'text': text,
    'state': state.name,
    'clause': clause,
    'page': page,
    'atMost': atMost,
    if (value != null) 'value': value,
    if (limit != null) 'limit': limit,
    'unit': unit,
    'decimals': decimals,
    'noteEn': noteEn,
    'noteAr': noteAr,
  };

  /// Null for a row that is not a row: a stored file from another build, or a
  /// value written by hand. A row half read is worse than a row missing, so a
  /// state this build does not know makes the whole row absent.
  static FrameJointRow? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? key = raw['key'];
    final Object? stateName = raw['state'];
    if (key is! String || key.isEmpty || stateName is! String) return null;
    FrameJointCheckState? state;
    for (final FrameJointCheckState v in FrameJointCheckState.values) {
      if (v.name == stateName) state = v;
    }
    if (state == null) return null;
    double? num_(Object? v) => v is num ? v.toDouble() : null;
    return FrameJointRow(
      key: key,
      item: '${raw['item'] ?? ''}',
      text: '${raw['text'] ?? ''}',
      state: state,
      clause: '${raw['clause'] ?? ''}',
      page: '${raw['page'] ?? ''}',
      atMost: raw['atMost'] == true,
      value: num_(raw['value']),
      limit: num_(raw['limit']),
      unit: '${raw['unit'] ?? ''}',
      decimals: raw['decimals'] is num ? (raw['decimals'] as num).round() : 0,
      noteEn: '${raw['noteEn'] ?? ''}',
      noteAr: '${raw['noteAr'] ?? ''}',
    );
  }
}

class FrameJointsResult {
  const FrameJointsResult({
    required this.checked,
    required this.failed,
    this.rows = const <FrameJointRow>[],
  });

  /// How many joint rows the frame page made.
  final int checked;

  /// How many of them failed.
  final int failed;

  /// The rows themselves, so a reader of the board sees which clause failed
  /// and not only how many did.
  ///
  /// Empty on a result stored by a build that kept only the two counts: the
  /// counts are still true and the rows are absent, and a reader that wants
  /// them is told to open the page rather than shown a number with nothing
  /// under it.
  final List<FrameJointRow> rows;

  static const String module = 'frame';
  static const String key = 'jointsResult';
  static const String stampKey = 'jointsStamp';

  /// The stored result, or null when there is none or it describes a project
  /// that has changed since.
  static FrameJointsResult? read(Project? project) {
    if (project == null) return null;
    final Map<String, dynamic>? held =
        project.value<Map<String, dynamic>>(module, key);
    if (held == null) return null;
    final String? stamp = project.value<String>(module, stampKey);
    if (stamp == null || stamp != fingerprintOf(project)) return null;
    final Object? checked = held['checked'];
    final Object? failed = held['failed'];
    if (checked is! num || failed is! num) return null;
    final Object? rows = held['rows'];
    return FrameJointsResult(
      checked: checked.round(),
      failed: failed.round(),
      rows: rows is List
          ? <FrameJointRow>[
              for (final Object? r in rows)
                if (FrameJointRow.fromJson(r) != null) FrameJointRow.fromJson(r)!,
            ]
          : const <FrameJointRow>[],
    );
  }

  /// Whether a result was stored and the project has changed since: the row
  /// says so in its own words instead of printing the old numbers.
  static bool hasStaleResult(Project? project) {
    if (project == null) return false;
    if (project.value<Map<String, dynamic>>(module, key) == null) return false;
    final String? stamp = project.value<String>(module, stampKey);
    return stamp == null || stamp != fingerprintOf(project);
  }

  /// A stable fingerprint of the project's values, with this module taken out:
  /// the result describes the project and must not describe itself.
  ///
  /// Keys are sorted at every level, so two projects that hold the same numbers
  /// fingerprint the same however the file was written.
  static String fingerprintOf(Project project) {
    final Map<String, dynamic> modules =
        Map<String, dynamic>.from(project.modules)..remove(module);
    return jsonEncode(_sorted(modules));
  }

  static Object? _sorted(Object? value) {
    if (value is Map) {
      final List<String> keys = value.keys.map((Object? k) => '$k').toList()
        ..sort();
      return <String, Object?>{
        for (final String k in keys) k: _sorted(value[k]),
      };
    }
    if (value is List) return value.map(_sorted).toList();
    return value;
  }

  /// The result of a frame's joint rows, ready to store.
  factory FrameJointsResult.of(List<FrameJointCheck> checks) =>
      FrameJointsResult(
        checked: checks.length,
        failed: frameJointFailures(checks).length,
        rows: <FrameJointRow>[for (final FrameJointCheck c in checks) FrameJointRow.of(c)],
      );

  /// Writes the result and the fingerprint it describes.
  void saveTo(Project project) {
    final String stamp = fingerprintOf(project);
    project.setValue(module, key, <String, dynamic>{
      'checked': checked,
      'failed': failed,
      'rows': <Map<String, dynamic>>[
        for (final FrameJointRow r in rows) r.toJson(),
      ],
    });
    project.setValue(module, stampKey, stamp);
  }
}
