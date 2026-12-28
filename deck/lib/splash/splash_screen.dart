import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n/l10n.dart';
import '../theme/tokens.dart';
import '../report/identity.dart';
import 'health.dart';

/// The product name lives in the clip itself; it is never repeated as text.
/// It is the report's constant, not a second copy of it: the name is one string
/// and every place that prints it reads it.
const String kProductName = kAppName;

/// The owner line, written once and never translated, never re-spelled.
const String kOwnerLine = 'Eng. Abdelrahman Mamdouh Khalaf';

/// First impression: the intro clip plays full screen on a loop, with the way
/// into the app pinned at the bottom over it.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});

  /// Called when he presses ابدأ. Runs once.
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _video;
  bool _finished = false;
  final HealthReport _report = HealthReport.runAll(kHealthChecks);

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final VideoPlayerController c = VideoPlayerController.asset('assets/brand/astruct_intro.mp4');
    _video = c;
    try {
      await c.initialize();
      await c.setVolume(0); // muted on every open
      await c.setLooping(true); // the clip runs while he decides
      if (!mounted) return;
      await c.play();
      setState(() {});
    } catch (_) {
      // A splash that blocks the app because a clip failed is worse than no clip:
      // the overlay still shows over the plain ground.
      if (mounted) setState(() {});
    }
  }

  void _done() {
    if (_finished || !mounted) return;
    _finished = true;
    _video?.dispose();
    widget.onDone();
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? c = _video;
    final bool ready = c != null && c.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (ready)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: c.value.size.width,
                height: c.value.size.height,
                child: VideoPlayer(c),
              ),
            )
          else
            const ColoredBox(color: Colors.black),
          const SplashBottomFade(),
          SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SplashOverlay(report: _report, onStart: _done),
            ),
          ),
        ],
      ),
    );
  }
}

/// A short fade at the foot of the clip, so the controls have ground without
/// a panel and without a seam. A fifth of the screen, not half: the clip keeps
/// the rest of the frame.
class SplashBottomFade extends StatelessWidget {
  const SplashBottomFade({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: 0.40,
        child: const SizedBox.expand(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x8C000000),
                  Color(0xC9000000),
                  Color(0xE6000000),
                ],
                stops: <double>[0.0, 0.18, 0.42, 0.68, 1.0],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The controls that sit over the clip, bottom of the screen, in this order
/// from the top: the Start button, the owner line, the colour strip, then the
/// Start line and the health dot.
///
/// There is no surface under them: they stand on the video, so every word
/// carries its own shadow and the colours were checked against the clip's
/// brightest frame, not its darkest.
class SplashOverlay extends StatelessWidget {
  const SplashOverlay({super.key, required this.report, required this.onStart});

  final HealthReport report;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
    // The words come from the dictionary and not from the direction the parent
    // gave this page: tr() reads the language the app is set to, and reading
    // Directionality here made the start screen a second source of the same
    // fact - an Arabic line over an English dictionary, or the reverse. The
    // flag stays for the sizes, which are a layout question and not a word.
    final bool isAr = Directionality.of(context) == TextDirection.rtl;
    final List<Color> strip = <Color>[
      t.blue, t.violet, t.pink, t.rose, t.orange, t.amber,
      t.lime, t.green, t.teal, t.cyan, t.muted,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 48,
            child: Material(
              color: t.inverse,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: t.border),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onStart,
                child: Center(
                  child: Text(
                    tr('Start'),
                    style: TextStyle(
                      color: t.onInverse,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            kOwnerLine,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 13,
              letterSpacing: 0,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          // The palette is content, not language: it reads in the same order in
          // both directions, so the strip is not mirrored in Arabic.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < strip.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 2),
                  Container(width: 14, height: 6, color: strip[i]),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                tr('Start designing'),
                style: const TextStyle(
                  color: Color(0xF2FFFFFF),
                  fontSize: 11,
                  letterSpacing: 0,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 8),
              HealthDot(report: report),
            ],
          ),
        ],
      ),
    );
  }
}

/// A dot that reports the engines, not the app: green only when a real check
/// ran and matched the sheet, red when one failed, grey when nothing ran.
class HealthDot extends StatelessWidget {
  const HealthDot({super.key, required this.report});

  final HealthReport report;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
    return GestureDetector(
      onTap: () => showHealthSheet(context, report),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: report.colorOf(t),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Every check, its result and its reason.
void showHealthSheet(BuildContext context, HealthReport report) {
  final AppTokens t = Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: t.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: report.colorOf(t), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    report.label,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (report.results.isEmpty)
                Text(
                  'مفيش أي فحص متسجل في البيلد ده. الفحص بيتسجل مع كل محرك أول ما يتربط بحالة مرجعية ونتيجته تتقارن برقم الشيت.',
                  style: TextStyle(color: t.muted, fontSize: 12, height: 1.6, letterSpacing: 0),
                )
              else
                for (final HealthResult r in report.results)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          r.check.name,
                          style: TextStyle(
                            color: r.status == HealthStatus.fail ? t.fail : t.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                          ),
                        ),
                        Text(
                          r.detail,
                          style: TextStyle(color: t.muted, fontSize: 11, letterSpacing: 0),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}
