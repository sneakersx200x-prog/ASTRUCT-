import 'package:flutter/material.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// Stand-in for modules that are not designed yet.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({Key? key, required this.item}) : super(key: key);

  final NavItem item;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: t.border),
                ),
                child: Icon(item.icon, size: 28, color: t.muted),
              ),
              const SizedBox(height: 20),
              Text(
                item.label(ar),
                textAlign: TextAlign.center,
                style: ts(context, size: 22, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'This screen is not built yet. Nothing on it is computed: the engine behind it has not been connected, so there is nothing to show and nothing to check.',
                  'الشاشة دي لسه ما اتبنتش. مفيش حاجة عليها محسوبة: المحرك اللي وراها لسه ما اتوصلش، فمفيش حاجة تتعرض ومفيش حاجة تتفحص.',
                ),
                textAlign: TextAlign.center,
                style: ts(context, size: 13.5, color: t.muted, height: 1.5),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: t.border),
                ),
                child: Text(
                  context.tr('Coming next', 'قريبًا'),
                  style: ts(context, size: 12, weight: FontWeight.w600, color: t.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
