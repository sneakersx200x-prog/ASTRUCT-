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

class FrameJointsResult {
  const FrameJointsResult({
    required this.checked,
    required this.failed,
  });

  /// How many joint rows the frame page made.
  final int checked;

  /// How many of them failed.
  final int failed;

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
    return FrameJointsResult(
      checked: checked.round(),
      failed: failed.round(),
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
      );

  /// Writes the result and the fingerprint it describes.
  void saveTo(Project project) {
    final String stamp = fingerprintOf(project);
    project.setValue(module, key, <String, dynamic>{
      'checked': checked,
      'failed': failed,
    });
    project.setValue(module, stampKey, stamp);
  }
}
