import 'package:flutter/material.dart';

import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'self_test.dart';

/// One button, one run, one answer.
///
/// The three things that need a phone - a folder it can write to, a fault that
/// reaches the record, a picture of the screen - are checked together, and the
/// result is printed under the button: where the faults are, whether the fault
/// landed, where the report went, and whether the picture came out. Nothing is
/// behind another tap, because the person testing this is holding a phone and
/// will not go looking.
class DiagnosticsSelfTestButton extends StatefulWidget {
  const DiagnosticsSelfTestButton({super.key, this.run});

  /// A test's own run; the app uses the real one.
  final Future<DiagnosticsSelfTest> Function()? run;

  @override
  State<DiagnosticsSelfTestButton> createState() =>
      _DiagnosticsSelfTestButtonState();
}

class _DiagnosticsSelfTestButtonState extends State<DiagnosticsSelfTestButton> {
  bool _running = false;
  DiagnosticsSelfTest? _result;
  String? _failed;

  Future<void> _go() async {
    final AppState app = context.app;
    setState(() {
      _running = true;
      _failed = null;
    });
    try {
      final DiagnosticsSelfTest result = await (widget.run ??
          () => runDiagnosticsSelfTest(
                language: app.isAr ? 'ar' : 'en',
                theme: app.isDark ? 'dark' : 'light',
              ))();
      if (!mounted) return;
      setState(() => _result = result);
    } catch (e) {
      // A check that throws is a result too, and the one a silent catch would
      // have hidden.
      if (!mounted) return;
      setState(() => _failed = '$e');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final String? text = _failed != null
        ? '${uiText('The check could not run', ar: ar)}: $_failed'
        : _result?.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FilledButton(
          onPressed: _running ? null : _go,
          style: FilledButton.styleFrom(
            backgroundColor: t.inverse,
            foregroundColor: t.onInverse,
          ),
          child: Text(
            _running
                ? uiText('Running…', ar: ar)
                : uiText('Run the diagnostics check', ar: ar),
            style:
                ts(context, size: 12.5, weight: FontWeight.w700, color: t.onInverse),
          ),
        ),
        if (text != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.border),
            ),
            child: SelectableText(
              text,
              style: ts(context, size: 11, color: t.text, height: 1.4),
            ),
          ),
        ],
      ],
    );
  }
}
