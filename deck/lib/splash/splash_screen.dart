import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../theme/tokens.dart';
import 'health.dart';

/// The product name, written once and never translated.
const String kProductName = 'ASTRUCT';

/// The owner line, written once and never translated, never re-spelled.
const String kOwnerLine = 'Eng. Abdelrahman Mamdouh Khalaf';

/// First impression: the intro clip, then a still card that says what this is,
/// who made it, and lets him start when he is ready.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});

  /// Called when he presses ابدأ. Runs once.
  final VoidCallback onDone;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with WidgetsBindingObserver {
  VideoPlayerController? _video;
  bool _settled = false; // the still card is showing
  bool _finished = false; // onDone already fired
  bool _leftOnce = false; // we went to the background at least once
  final HealthReport _report = HealthReport.runAll(kHealthChecks);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    final VideoPlayerController c = VideoPlayerController.asset('assets/brand/astruct_intro.mp4');
    _video = c;
    try {
      await c.initialize();
      await c.setVolume(0); // muted on every open
      await c.setLooping(false);
      if (!mounted) return;
      c.addListener(_onTick);
      await c.play();
      setState(() {});
    } catch (_) {
      // A splash that blocks the app because a clip failed is worse than no clip.
      _settle();
    }
  }

  void _onTick() {
    final VideoPlayerController? c = _video;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isCompleted && !_settled) _settle();
  }

  /// Stop on the still card. No auto-entry: he presses ابدأ.
  void _settle() {
    if (_settled || !mounted) return;
    setState(() => _settled = true);
  }

  void _done() {
    if (_finished || !mounted) return;
    _finished = true;
    _video?.removeListener(_onTick);
    _video?.dispose();
    widget.onDone();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftOnce = true;
    }
    if (state == AppLifecycleState.resumed && _leftOnce && !_settled) {
      // Coming back from the background is not a first impression: skip the clip.
      _settle();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _video?.removeListener(_onTick);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = Theme.of(context).extension<AppTokens>() ?? AppTokens.dark;
    return Scaffold(
      backgroundColor: t.bg,
      body: _settled
          ? SplashStillCard(report: _report, onStart: _done)
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _settle, // tap shortens the clip; ابدأ is still the only way in
              child: _clip(),
            ),
    );
  }

  Widget _clip() {
    final VideoPlayerController? c = _video;
    if (c == null || !c.value.isInitialized) {
      return const SizedBox.expand();
    }
    // Never upscale past the source: shown at the clip's own 720x1280, centred.
    return Center(
      child: SizedBox(
        width: c.value.size.width,
        height: c.value.size.height,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: c.value.size.width,
            height: c.value.size.height,
            child: VideoPlayer(c),
          ),
        ),
      ),
    );
  }
}

/// The still card: ASTRUCT, colour strip, owner line, ابدأ, and the health dot.
///
/// Everything here has a job. The button is the only way into the app, and it
/// stays on screen on a short phone, so the page scrolls rather than clipping it.
class SplashStillCard extends StatelessWidget {
  const SplashStillCard({super.key, required this.report, required this.onStart});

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
    return SafeArea(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          kProductName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              for (final Color c in strip)
                                Container(width: 16, height: 4, color: c),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          kOwnerLine,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: t.muted,
                            fontSize: 12.5,
                            letterSpacing: 0,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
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
                              style: TextStyle(
                                color: t.faint,
                                fontSize: 11,
                                letterSpacing: 0,
                              ),
                            ),
                            const SizedBox(width: 8),
                            HealthDot(report: report),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
    final Color c = report.colorOf(t);
    return GestureDetector(
      onTap: () => showHealthSheet(context, report),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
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
