// The frame numbers, on a page he can photograph.
//
// The summary has to leave the phone, and the way it leaves is a screenshot:
// there is no cable, no logcat and no report screen, and a man with a phone in
// his hand sends a picture. So the card sits at the end of the tools page - a
// page that is already a list of cards - and only in a build made to be
// measured, so the screen he uses every day does not grow a block of numbers.
import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import 'frame_log.dart';

class FrameSummaryCard extends StatelessWidget {
  const FrameSummaryCard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The first frame of each screen is recorded in every build, so the card
    // shows it in every build: it is the one number that comes off the phone
    // the complaint came from. The per-frame log under it needs a build made to
    // be measured.
    final List<String> first = firstFrameLines(top: 8);
    final List<String> lines = frameSummaryLines(top: 8);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('FRAME LOG',
              style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text)),
          const SizedBox(height: 6),
          if (first.isEmpty)
            Text('no screen has been timed yet',
                style: ts(context, size: 11.5, color: t.muted))
          else
            for (final String line in first)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(line, style: ts(context, size: 11.5)),
              ),
          if (lines.isEmpty)
            const SizedBox.shrink()
          else
            for (final String line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(line,
                    style: ts(context, size: 10.5, color: t.muted)),
              ),
        ],
      ),
    );
  }
}
