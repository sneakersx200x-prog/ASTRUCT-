// The settings page: the language, the theme, and the line the app is under.
//
// He asked for it on 20 December and there was no page behind the name: the
// tree carried `ScreenEntry('settings', 'Settings')` in a list of names, and no
// row, no route and no screen. The language and the theme were two buttons in
// the top bar - reachable from the drawing page, but nowhere else, and not a
// place a reader looks for them.
//
// Everything here reads and writes the one AppState that owns both, so the two
// buttons in the bar and the two rows on this page cannot disagree.
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';


import '../app_version.dart';
import '../l10n/l10n.dart';
import '../diagnostics/crash_log.dart';
import 'diagnostics_screen.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';
import '../widgets/section_card.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final bool ar = context.isAr;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Settings'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // The language: the two codes the app already prints in the bar,
              // so a reader who found the letter there finds the same two here.
              _Row(
                label: tr('Language'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Choice(
                      label: 'ع',
                      selected: ar,
                      onTap: () => app.setArabic(true),
                    ),
                    const SizedBox(width: 8),
                    _Choice(
                      label: 'EN',
                      selected: !ar,
                      onTap: () => app.setArabic(false),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // The two symbols, Latin: mm and m are symbols, not words, and a
              // translated symbol is a unit the reader has to decode.
              _Row(
                label: tr('unit'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Choice(
                      label: 'mm',
                      selected: app.units == 'mm',
                      onTap: () => app.setUnits('mm'),
                    ),
                    const SizedBox(width: 8),
                    _Choice(
                      label: 'm',
                      selected: app.units != 'mm',
                      onTap: () => app.setUnits('m'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Row(
                label: tr('Theme'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _Choice(
                      label: tr('Light'),
                      selected: !app.isDark,
                      onTap: () {
                        if (app.isDark) app.toggleTheme();
                      },
                    ),
                    const SizedBox(width: 8),
                    _Choice(
                      label: tr('Dark'),
                      selected: app.isDark,
                      onTap: () {
                        if (!app.isDark) app.toggleTheme();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // The export: it was a button in the top bar that did nothing, and
              // only on the wide layout, while the page that actually makes the
              // file had no door from here. It is a row on this page and it
              // opens that page - the file is built in one place, and this is
              // the way to it, not a second button that builds its own.
              Pressable(
                onTap: () => app.setNav('reports'),
                radius: 10,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _Row(
                  label: tr('Export report'),
                  trailing: Icon(Icons.chevron_right, size: 18, color: t.muted),
                ),
              ),
              const SizedBox(height: 12),
              // The fault file, sent as text. A save that fails on his phone
              // used to leave a sentence he had already closed and nothing to
              // read afterwards; the file is what survives the app closing, and
              // this is the door out of the phone. It carries the build, the
              // step, the path and the platform's own words, so the next report
              // is the reason instead of a guess.
              Pressable(
                onTap: () async {
                  final List<String> lines = await CrashLog.read();
                  final String body = lines.isEmpty
                      ? '${tr('Nothing has failed on this phone yet.')}\n$installedStamp'
                      : '$installedStamp\n${lines.join('\n')}';
                  await Share.share(body, subject: 'ASTRUCT · $installedStamp');
                },
                radius: 10,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _Row(
                  label: tr('Send the fault log'),
                  trailing: Icon(Icons.ios_share, size: 18, color: t.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // The line the app is under, and the one place it is written down. The
        // year is the app's own, so it does not go stale in a constant.
        SectionCard(
          title: tr('About'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('ASTRUCT · ECP 203 / 2025',
                  style: ts(context, size: 13, color: t.text)),
              const SizedBox(height: 4),
              // The build he is running, on the screen he was sent to for it.
              // It lived in app_version.dart and was printed by the update
              // notice alone, so on 31 December he went to settings to answer
              // "which build?" and found no number - and said there was no
              // settings screen. The screen was there; the number was not.
              // One expression, the same one the notice prints, so the two
              // cannot disagree about which build he has.
              Text(installedStampText(),
                  style: ts(context, size: 12, color: t.muted)),
              const SizedBox(height: 4),
              Text('© ${footerYear()}',
                  style: ts(context, size: 12, color: t.muted)),
              const SizedBox(height: 10),
              // The fault file had no reader: the app wrote it and nothing
              // showed it. This is the door to the screen that does.
              Pressable(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DiagnosticsScreen(),
                  ),
                ),
                radius: 10,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _Row(
                  label: tr('Diagnostics'),
                  trailing: Icon(Icons.chevron_right, size: 18, color: t.muted),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: ts(context, size: 13.5))),
        trailing,
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Pressable(
      onTap: onTap,
      radius: 10,
      color: selected ? t.surfaceAlt : t.surface,
      border: Border.all(color: selected ? t.blue : t.border),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: ts(context,
              size: 12.5,
              weight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? t.text : t.muted),
        ),
      ),
    );
  }
}
