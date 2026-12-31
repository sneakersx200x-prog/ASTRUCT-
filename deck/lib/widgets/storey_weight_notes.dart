// The three lines under the storey table, as one widget so a test can read
// them without the page: where the numbers came from, what the model could not
// count, and which storeys carry a weight the engineer typed over the model's.
import 'package:flutter/material.dart';

import '../painters/drawing_words.dart';

import '../engine/design/quantities/storey_weights.dart';
import '../l10n/l10n.dart';

class StoreyWeightNotes extends StatelessWidget {
  const StoreyWeightNotes({
    super.key,
    required this.weights,
    required this.overridden,
  });

  final StoreyWeights? weights;

  /// The storey numbers whose dead or live weight was typed over the model's.
  final Set<int> overridden;

  @override
  Widget build(BuildContext context) {
    final StoreyWeights? w = weights;
    if (w == null) return const SizedBox.shrink();
    // The theme's own style carries no Arabic face, and the notes are Arabic:
    // passed through the same helper the painters use, so a sentence here cannot
    // print as boxes while the drawing beside it reads.
    final TextStyle? style =
        arabicReady(Theme.of(context).textTheme.labelSmall);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: 4),
        // Each number and its unit is isolated: inside an Arabic line the two
        // Latin numbers swap places, and a total that reads live-then-dead is
        // a total nobody can check. The words dead and live are the table's.
        Text(
          '${tr('from the model')}: '
          '${tr('dead')} \u2066${w.totalDeadKN.toStringAsFixed(1)} kN\u2069 · '
          '${tr('live')} \u2066${w.totalLiveKN.toStringAsFixed(1)} kN\u2069',
          style: style,
        ),
        // The engine carries the fact, the dictionary carries the words: an
        // English sentence inside an Arabic page is a page that stops reading
        // like the reader's language in its most important line.
        if (w.storeys.isNotEmpty && w.storeys.first.wallsNotCounted)
          Text(
            '${tr('not counted')}: '
            '${tr('the walls: the material takeoff has no inputs for this building, so their weight is not in this number')}',
            style: style,
          ),
        for (final String part in w.storeys.isEmpty
            ? const <String>[]
            : w.storeys.first.notCountedBillParts)
          Text(
            '${tr('not counted')}: ${trf('the bill did not count {0}', <String>[part])}',
            style: style,
          ),
        if (overridden.isNotEmpty)
          Text(
            trf(
              'written by hand on this screen: storey {0}',
              <String>[
                overridden
                    .map((int k) => '\u2066${k + 1}\u2069')
                    .join('، '),
              ],
            ),
            style: style,
          ),
      ],
    );
  }
}
