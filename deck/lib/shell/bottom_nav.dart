import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class _BItem {
  const _BItem(this.id, this.icon, this.en, this.group, {this.ar});

  final String id;
  final IconData icon;

  /// The English label, and the dictionary's key for the Arabic one.
  final String en;

  /// The Arabic when it is not the dictionary's word.
  ///
  /// One tab has one: the first tab opens the dashboard, and the dictionary
  /// calls it «اللوحة» - a word he read as one more results page and said there
  /// is no home. It reads «الرئيسية». Every other tab takes the dictionary's
  /// word, so a translator's change reaches the bar without a second edit here.
  final String? ar;

  final List<String> group;

  String get arLabel => ar ?? translations[en] ?? en;
}

/// Phone bottom bar: five shortcuts, each owning a group of modules.
class BottomNav extends StatelessWidget {
  const BottomNav({Key? key}) : super(key: key);

  static const List<_BItem> _items = <_BItem>[
    _BItem('dashboard', Icons.space_dashboard_outlined, 'Dashboard',
        <String>['dashboard'], ar: 'الرئيسية'),
    _BItem('inputs', Icons.tune, 'Inputs', <String>['inputs', 'layout', 'loads']),
    // The design tab opens the modules list, not the last design screen: a tab
    // that lands on Columns hides every other design module behind a screen the
    // reader has to guess at.
    _BItem('modules', Icons.view_column_outlined, 'Design', <String>['modules', 'slabs', 'beams', 'columns', 'footings', 'tank', 'flat_slab', 'pile_cap', 'seismic', 'portal_frame', 'walls_guide', 'tie_beams', 'checks']),
    _BItem('boq', Icons.calculate_outlined, 'Quantities',
        <String>['boq', 'mix', 'reports', 'tables']),
    // Projects had no door at all on a phone: the screen exists and no tab
    // reached it, so the app opened empty and every page said so.
    _BItem('projects', Icons.folder_outlined, 'Projects',
        <String>['projects', 'new_project']),
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final bool ar = context.isAr;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: <Widget>[
              const SizedBox(width: 4),
              for (final _BItem item in _items)
                Expanded(
                  child: _BottomTile(
                    item: item,
                    selected: item.group.contains(app.navId),
                    label: ar ? item.arLabel : item.en,
                    onTap: () => app.setNav(item.id),
                  ),
                ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomTile extends StatelessWidget {
  const _BottomTile({
    Key? key,
    required this.item,
    required this.selected,
    required this.label,
    required this.onTap,
  }) : super(key: key);

  final _BItem item;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Color fg = selected ? t.text : t.faint;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 2,
            width: selected ? 24 : 0,
            decoration: BoxDecoration(
              color: t.text,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(2)),
            ),
          ),
          const SizedBox(height: 9),
          Icon(item.icon, size: 22, color: fg),
          const SizedBox(height: 3),
          // Six places in a phone's width: an Arabic label is wider than the
          // English one and the last place was cut at the edge of the screen.
          // The label shrinks to the width it has instead of being clipped.
          SizedBox(
            height: 14,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: ts(context, size: 10.5, weight: selected ? FontWeight.w700 : FontWeight.w500, color: fg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
