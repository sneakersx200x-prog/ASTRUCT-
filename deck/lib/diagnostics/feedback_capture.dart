// What a report is made of, taken from the screen that is up.
//
// The engineer should not have to describe where he was or retype the numbers
// on it: the app knows the screen, the version, and the words it is showing. So
// the capture walks the widget tree and collects the text, which is the closest
// thing to "the inputs and values on screen" that does not need every screen to
// be rewritten to declare its fields.
//
// The picture is taken from a boundary the app wraps itself in once, so the
// report shows what he saw, chrome and all. A phone that refuses the picture
// still gets a report: the words and the log are the part that carries the
// defect.
//
// The language and the theme are passed in rather than read off a global: the
// report says which ones were on screen, and a capture that read the app's
// state would be a second copy of the truth.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../app_version.dart';
import 'app_log.dart';
import 'feedback_entry.dart';

/// The one boundary the app is wrapped in, so a report can photograph it.
final GlobalKey kAppBoundaryKey = GlobalKey(debugLabel: 'app-boundary');

/// Collects the words on screen, in drawing order, duplicates dropped.
///
/// Depth-first over the element tree: the order is the order they appear, which
/// is what makes the list readable as "the screen as he saw it". Capped, because
/// a long sheet has hundreds of lines and a report is not a dump.
List<String> visibleTexts({int limit = 220}) {
  final out = <String>[];
  final seen = <String>{};
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return out;
  void visit(Element e) {
    if (out.length >= limit) return;
    final w = e.widget;
    if (w is Text) {
      final data = w.data;
      if (data != null && data.trim().isNotEmpty && seen.add(data)) {
        out.add(data);
      }
    } else if (w is EditableText) {
      final data = w.controller.text;
      if (data.trim().isNotEmpty && seen.add(data)) out.add(data);
    }
    e.visitChildren(visit);
  }

  visit(root);
  return out;
}

/// The screen as a PNG, base64, or null when the boundary is not mounted yet or
/// the engine refused the image.
/// [maxWidth] is a cap in pixels, not the phone's own width: a 1440-wide phone
/// photographed at its own density makes a report he cannot afford to send on a
/// metered connection, and 720 is enough to see which page he was on and what
/// it said.
Future<String?> captureScreenBase64({double maxWidth = 720}) async {
  try {
    final ctx = kAppBoundaryKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    // The ratio is computed from the cap, not from the screen: 1.0 would give
    // the logical width (about 411 on a 1080 phone), which is too small to read
    // the screen he photographed.
    final double logical = boundary.size.width;
    final double ratio =
        logical <= 0 ? 1.0 : (maxWidth / logical).clamp(1.0, 2.5);
    final image = await boundary.toImage(pixelRatio: ratio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) return null;
    return base64Encode(bytes.buffer.asUint8List());
  } catch (e) {
    AppLog.add('feedback: the picture was not taken: $e');
    return null;
  }
}

/// A string with anything that looks like a key taken out of it.
///
/// The key is never logged and never shown, but an exception can carry a
/// request's headers, and a report that leaks his key to whoever he sends it to
/// is worse than no report. Long unbroken runs of letters and digits, and
/// anything after "Bearer ", are replaced.
String redact(String s) {
  var out = s.replaceAll(
    RegExp(r'(Bearer\s+)[A-Za-z0-9._\-]{8,}'),
    r'$1<redacted>',
  );
  out = out.replaceAll(
    RegExp(r'\b(?:sk|pk|api)[-_][A-Za-z0-9_\-]{12,}'),
    '<redacted>',
  );
  out = out.replaceAll(RegExp(r'\b[A-Za-z0-9_\-]{40,}\b'), '<redacted>');
  return out;
}

/// Builds the report for the screen that is up.
///
/// [trail] is where he was before this page, oldest first: the page a report is
/// made from is the page he went to in order to make it, and the defect is
/// usually one behind.
Future<FeedbackEntry> captureReport({
  required String screen,
  String subtitle = '',
  List<String> trail = const <String>[],
  required String language,
  required String theme,
  String? note,
  bool withShot = false,
}) async {
  final now = DateTime.now();
  final id =
      '${now.toIso8601String().replaceAll(RegExp(r'[^0-9]'), '')}'
      '-${screen.hashCode.toRadixString(16)}';
  final shown = [for (final line in visibleTexts()) redact(line)];
  final log = [for (final line in AppLog.lines) redact(line)];
  return FeedbackEntry(
    id: id,
    at: now,
    screen: screen,
    subtitle: subtitle,
    // Six is a path, not a history: enough to see how he reached the page, and
    // short enough to read at a glance.
    trail: trail.length <= 6 ? trail : trail.sublist(trail.length - 6),
    language: language,
    theme: theme,
    version: kAppVersion,
    build: kAppBuild,
    // A build that was never told its commit says so: an empty field reads as
    // "the app did not bother", and this one is a fact about the build.
    commit: kAppCommit.isEmpty ? 'no-commit' : kAppCommit,
    shown: shown,
    log: log,
    note: note == null || note.trim().isEmpty ? null : redact(note.trim()),
    // Named after the report's own id, so two reports in one folder cannot
    // overwrite each other's picture.
    shot: withShot ? '$id.png' : null,
  );
}
