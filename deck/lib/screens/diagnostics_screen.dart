// What went wrong, on the screen, in the words it was written in.
//
// The app kept a fault file and nothing read it: every save that failed on his
// phone wrote the step, the path and the platform's words into faults.txt and
// they stayed there. So the screen that shows them is the point of the file.
//
// The lines are printed as they were written - not translated, not reworded.
// The reader of a fault line is whoever fixes it, and a sentence the app
// rewrote is a sentence nobody can search for.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app_version.dart';
import '../diagnostics/crash_log.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, this.lines});

  /// The lines to show, when a test hands them in. Null in the app, which reads
  /// the fault file; a test cannot wait on real file I/O inside its fake clock.
  final List<String>? lines;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  List<String>? _lines;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    final List<String>? given = widget.lines;
    if (given != null) {
      _lines = given;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final List<String> lines = await CrashLog.read();
    if (!mounted) return;
    setState(() => _lines = lines);
  }

  String _text(List<String> lines) =>
      '${installedStampText()}\n${lines.join('\n')}';

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<String> all = _lines ?? const <String>[];
    final List<String> last =
        all.length <= 20 ? all : all.sublist(all.length - 20);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Diagnostics'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(installedStampText(),
                style: TextStyle(fontSize: 12, color: t.muted)),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                // Copy first, and bigger than send: sending needs a network,
                // and pasting into a chat needs nothing. This is the button
                // that works when the phone has no data.
                Pressable(
                  onTap: all.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(
                              ClipboardData(text: _text(all)));
                          if (mounted) setState(() => _copied = true);
                        },
                  radius: 10,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(_copied ? tr('Copied') : tr('Copy')),
                ),
                const SizedBox(width: 10),
                Pressable(
                  onTap: all.isEmpty
                      ? null
                      : () => Share.share(
                            _text(all),
                            subject: 'ASTRUCT · ${installedStampText()}',
                          ),
                  radius: 10,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Text(tr('Send')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _lines == null
                  ? const Center(child: CircularProgressIndicator())
                  : last.isEmpty
                      ? Text(
                          tr('Nothing has failed on this phone yet.'),
                          style: TextStyle(fontSize: 13, color: t.muted),
                        )
                      : ListView(
                          children: <Widget>[
                            for (final String line in last)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                // Left to right, as the platform wrote it.
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    line,
                                    style: TextStyle(
                                        fontSize: 11, height: 1.35),
                                  ),
                                ),
                              ),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
