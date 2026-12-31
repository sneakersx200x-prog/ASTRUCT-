// The card a page shows instead of a design when the project has no place.
//
// It is one widget for the two pages, because a page that words the same
// refusal differently is a page that reads as a different rule: the wind page
// and the seismic page are shut by the same missing input, and they say so in
// the same words and point at the same page.
import 'package:flutter/material.dart';

import '../engine/input/site/site_gate.dart';
import '../l10n/l10n.dart';
import '../theme/text.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import 'section_card.dart';

class SiteGateCard extends StatelessWidget {
  const SiteGateCard({super.key, required this.gate, required this.page});

  final SiteGate gate;

  /// What the page is called, so the refusal says which page is shut.
  final String page;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SectionCard(
      title: page,
      subtitle: tr('the place comes first'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            tr('This page designs nothing until the project has a place.'),
            style: ts(context, size: 13, weight: FontWeight.w600, color: t.amber),
          ),
          const SizedBox(height: 6),
          Text(
            // The engine's refusal is a sentence, and it was printed raw: this
            // card sits on every page the site gate shuts, so one English line
            // in the engine reached all of them. Looked up here like every
            // other word on the page; a sentence with no entry prints as it is
            // rather than disappearing.
            tr(gate.refusal ?? ''),
            style: ts(context, size: 12, color: t.text),
          ),
          const SizedBox(height: 8),
          Text(
            tr('Open the site page from the sidebar and pick the governorate '
                'and the city, or read the place from the device: the wind '
                'speed, the exposure and the seismic zone are read from there '
                'and from nothing else.'),
            style: ts(context, size: 11.5, color: t.muted),
          ),
        ],
      ),
    );
  }
}
