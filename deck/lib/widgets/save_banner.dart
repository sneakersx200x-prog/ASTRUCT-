// The save banner: what the store answered, on the screen, until it is closed.
//
// It computes nothing. It reads [AppState.lastSave] and [AppState.storageError]
// and prints them: "اتحفظ" in the pass colour when the write landed, and the
// step, the path and the platform's own words in the fail colour when it did
// not. A toast that leaves after three seconds is what a silent failure looks
// like from the outside, so a failure stays until he closes it himself; a
// success stays too, because "did it save?" is the question he has asked five
// times and a confirmation he can read is the answer.
import 'package:flutter/material.dart';

import 'package:astruct/l10n/l10n.dart';
import '../state/app_state.dart';
import '../state/project_store.dart';
import '../theme/tokens.dart';

/// What the banner has to treat as "the same answer".
///
/// A different answer must show, even when the one before it was closed: a save
/// that failed and then worked has to say it worked, and a save that worked and
/// then failed has to say that too - an old success that keeps the banner shut
/// hides the failure behind it, which is the one thing this banner exists to
/// prevent. The same answer keeps quiet once he has closed it, or every
/// keystroke of a save that cannot land would put it back on the screen.
String? saveBannerKey(SaveResult? r) {
  if (r == null) return null;
  return '${r.ok}|${r.at?.microsecondsSinceEpoch}|${r.failure?.step}|${r.failure?.cause}';
}

class SaveBanner extends StatefulWidget {
  const SaveBanner({Key? key}) : super(key: key);

  @override
  State<SaveBanner> createState() => _SaveBannerState();
}

class _SaveBannerState extends State<SaveBanner> {
  /// The answer this banner has already shown. A new answer shows again; the
  /// same one stays closed once he closes it.
  String? _closed;

  /// Whether the technical line is open. It is secondary by default: an
  /// engineer reading a raw FileSystemException on screen reads a crash, not a
  /// full disk.
  bool _details = false;

  String? _key(AppState app) => saveBannerKey(app.lastSave);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[context.app, context.app.revision, context.app.valueRevision]),
      builder: (BuildContext context, Widget? _) {
        final AppState app = context.app;
        final String? key = _key(app);
        if (key == null || key == _closed) return const SizedBox.shrink();
        final SaveResult r = app.lastSave!;
        final Color colour = r.ok ? t.ok : t.fail;
        final String text = r.ok
            ? '${tr('Saved')} · ${_time(r.at!)}'
            : r.failure!.headline();
        return Container(
          width: double.infinity,
          padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
          color: colour.withOpacity(0.12),
          child: Row(
            children: <Widget>[
              Icon(r.ok ? Icons.check_circle_outline : Icons.error_outline, size: 15, color: colour),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, height: 1.35, fontWeight: FontWeight.w600, color: colour),
                    ),
                    // The diagnostic, one tap away and in the muted ink: it is
                    // evidence for whoever fixes it, not a sentence for him.
                    if (!r.ok) ...<Widget>[
                      GestureDetector(
                        onTap: () => setState(() => _details = !_details),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            _details ? tr('Hide details') : tr('Details'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                              color: colour.withOpacity(0.85),
                            ),
                          ),
                        ),
                      ),
                      if (_details)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          // Left to right, the way the platform wrote it: an
                          // exception sentence laid into an Arabic paragraph
                          // comes back with its words in the wrong order, and a
                          // diagnostic nobody can read is not evidence.
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              r.failure!.details(),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 9.5, height: 1.3, color: t.muted),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('Dismiss'),
                icon: Icon(Icons.close, size: 15, color: colour),
                onPressed: () => setState(() => _closed = key),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The clock, as a reader writes it: 16:42. The date is left out because the
  /// answer is about this session's write.
  static String _time(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
}
