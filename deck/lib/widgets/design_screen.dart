// The design-screen template: a title, the drawing, then the rows.
//
// Every design screen is built on this so the drawing cannot be forgotten: the
// drawing is a required argument, not a section a screen may add later. The app
// grew as fields with no drawing, and a field with no drawing is a number the
// engineer cannot check against the section it has to fit into.
import 'package:flutter/material.dart';

import '../engine/input/text/l10n.dart';
import '../theme/text.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import 'section_card.dart';

class DesignScreen extends StatelessWidget {
  const DesignScreen({
    super.key,
    required this.titleEn,
    required this.subtitle,
    required this.drawing,
    this.drawingCaption,
    this.statusWord,
    this.statusColor,
    this.sections = const <Widget>[],
    this.drawingHeight = 190,
  });

  final String titleEn;
  final String subtitle;

  /// The section, drawn. Required: there is no design screen without one.
  final Widget drawing;

  /// Printed under the drawing: the scale it is drawn at, and what the bars are.
  final String? drawingCaption;

  final String? statusWord;
  final Color? statusColor;
  final List<Widget> sections;

  /// The height the drawing gets. A screen with nothing to draw passes a small
  /// one: an empty box the size of a drawing reads as a hang.
  final double drawingHeight;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(tr(titleEn), style: ts(context, size: 20, weight: FontWeight.w600)),
            ),
            if (statusWord != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (statusColor ?? t.muted).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusWord!,
                  style: ts(context, size: 10.5, weight: FontWeight.w600, color: statusColor ?? t.muted),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 14),
        SectionCard(
          title: tr('Section'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(height: drawingHeight, child: Center(child: drawing)),
              if (drawingCaption != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    drawingCaption!,
                    textAlign: TextAlign.center,
                    style: ts(context, size: 10.5, color: t.faint),
                  ),
                ),
            ],
          ),
        ),
        for (final Widget s in sections) ...<Widget>[const SizedBox(height: 14), s],
      ],
    );
  }
}
