import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../theme/tokens.dart';
import 'health.dart';

/// The product name lives in the clip itself; it is never repeated as text.
const String kProductName = 'ASTRUCT';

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
          const SplashScrim(),
          SafeArea(child: SplashOverlay(report: _report, onStart: _done)),
        ],
      ),
    );
  }
}

/// Dark gradient under the overlay. Without it the name and the button vanish
/// on the clip's bright frames, which are the majority of the middle.
class SplashScrim extends StatelessWidget {
  const SplashScrim({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0x00000000),
            Color(0x1F000000),
            Color(0x80000000),
            Color(0xD9000000),
            Color(0xF5000000),
          ],
          stops: <double>[0.0, 0.32, 0.55, 0.74, 1.0],
        ),
      ),
    );
  }
}

/// Bottom overlay, from the bottom up: ابدأ التصميم + the dot, the Start button,
/// the colour strip, then the owner line. Nothing else is on this screen.
class SplashOverlay extends StatelessWidget {
  const SplashOverlay({super.key, required this.report, required this.onStart});

  final HealthReport report;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
    final bool isAr = Directionality.of(context) == TextDirection.rtl;
    final List<Color> strip = <Color>[
      t.blue, t.violet, t.pink, t.rose, t.orange, t.amber,
      t.lime, t.green, t.teal, t.cyan, t.muted,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            kOwnerLine,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xE6FFFFFF),
              fontSize: 13,
              letterSpacing: 0,
              fontWeight: FontWeight.w500,
              shadows: <Shadow>[Shadow(color: Color(0x99000000), blurRadius: 6)],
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
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: Material(
              color: t.inverse,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onStart,
                child: Center(
                  child: Text(
                    isAr ? 'ابدأ' : 'Start',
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
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                isAr ? 'ابدأ التصميم' : 'Start designing',
                style: const TextStyle(
                  color: Color(0xB3FFFFFF),
                  fontSize: 11,
                  letterSpacing: 0,
                  shadows: <Shadow>[Shadow(color: Color(0x99000000), blurRadius: 6)],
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
          border: Border.all(color: const Color(0x66000000)),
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
