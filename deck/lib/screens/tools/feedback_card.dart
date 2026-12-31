import 'package:flutter/material.dart';

import '../../diagnostics/feedback_capture.dart';
import '../../diagnostics/feedback_entry.dart';
import '../../diagnostics/feedback_export.dart';
import '../../diagnostics/feedback_store.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';

/// The defect report: one button that writes a report, and the reports already
/// written with a way to send each one.
///
/// It lives on the tools page because that page is already a list of cards and
/// nothing here belongs on a page he draws on. The cost of that is real and is
/// paid in the trail: he reports from here, so this page is the one he is on,
/// and the report carries the pages he came from, which is where the defect
/// was.
class FeedbackCard extends StatefulWidget {
  const FeedbackCard({super.key, this.store, this.shot, this.where});

  /// Injected by a test; the app opens the phone's own folder.
  final FeedbackStore? store;

  /// Injected by a test: the picture, or null when there is none.
  final Future<String?> Function()? shot;

  /// The page he is on and the pages behind it, oldest first.
  final (String, List<String>) Function()? where;

  @override
  State<FeedbackCard> createState() => _FeedbackCardState();
}

class _FeedbackCardState extends State<FeedbackCard> {
  final TextEditingController _note = TextEditingController();
  late final FeedbackStore _store = widget.store ?? FeedbackStore();
  List<FeedbackEntry> _entries = const <FeedbackEntry>[];
  bool _busy = false;
  String? _said;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<FeedbackEntry> all = await _store.all();
      if (!mounted) return;
      setState(() => _entries = all);
    } catch (e) {
      if (!mounted) return;
      setState(() => _said = '${tr('reading the reports folder')}: $e');
    }
  }

  (String, List<String>) _fromApp() {
    final AppState app = context.app;
    return (app.navId, app.navTrail);
  }

  Future<void> _capture() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    try {
      final (String screen, List<String> trail) = widget.where?.call() ?? _fromApp();
      final String? shot = await (widget.shot ?? captureScreenBase64)();
      final FeedbackEntry entry = await captureReport(
        screen: screen,
        trail: trail,
        language: context.isAr ? 'ar' : 'en',
        theme: Theme.of(context).brightness == Brightness.dark ? 'dark' : 'light',
        note: _note.text,
        withShot: shot != null,
      );
      await _store.add(entry, shotBase64: shot);
      _note.clear();
      await _load();
      if (!mounted) return;
      setState(() => _said = '${tr('Report saved')}: ${entry.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _said = '${tr('saving the report')}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(FeedbackEntry entry) async {
    setState(() => _said = null);
    String? shot;
    try {
      shot = await _store.shotOf(entry);
    } catch (_) {
      // The report is still worth sending without its picture.
    }
    final FeedbackExport done = await shareReport(entry, shot);
    if (!mounted) return;
    setState(() => _said = done.ok
        ? '${tr('Shared')}: ${done.files.length}'
        : '${tr('sharing the report')}: ${done.error}');
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Defect report'),
              style: ts(context, size: 15, weight: FontWeight.w600, color: t.text)),
          const SizedBox(height: 4),
          Text(
              tr('The report carries the page, the build and its commit, the words '
                  'on the screen and the last log lines. Nothing is sent from inside '
                  'the app: the file leaves with the share sheet, the way a drawing '
                  'does.'),
              style: ts(context, size: 11.5, color: t.muted)),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            maxLines: 2,
            style: ts(context, size: 13, color: t.text),
            decoration: InputDecoration(
              isDense: true,
              labelText: tr('What happened? (optional)'),
              labelStyle: ts(context, size: 12, color: t.muted),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              FilledButton(
                onPressed: _busy ? null : _capture,
                child: Text(tr('Save the report')),
              ),
              const SizedBox(width: 10),
              if (_busy) const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ],
          ),
          if (_said != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_said!, style: ts(context, size: 11.5, color: t.muted)),
          ],
          const SizedBox(height: 10),
          Text(tr('Saved reports'),
              style: ts(context, size: 12, weight: FontWeight.w600, color: t.muted)),
          if (_entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('No reports yet'),
                  style: ts(context, size: 11.5, color: t.muted)),
            ),
          for (final FeedbackEntry e in _entries)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${e.screen} · v${e.version}+${e.build} · ${e.commit}'
                      '${e.shot == null ? '' : ' · ${tr('with a picture')}'}',
                      style: ts(context, size: 11.5, color: t.text),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _share(e),
                    child: Text(tr('Share')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
