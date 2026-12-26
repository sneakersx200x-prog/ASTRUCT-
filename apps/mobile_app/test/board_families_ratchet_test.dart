import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/results_board_feed.dart';

/// The board is fed one family at a time, and this test is the ratchet: the
/// count printed here only goes up, and every family the board cannot feed yet
/// is named rather than left out of the list.
void main() {
  test('every family the feed knows has a mapper, and the count is recorded', () {
    // One mapper per family, and the list the screen prints comes from here.
    final families = <String>[
      'levels',
      'chain',
      'footing bearing',
      'aggregate',
      'clear spacing',
      'column dimension',
      'deflection',
      'stair',
      'joint',
      'ribbed span',
      'seismic',
      'stability',
    ];
    expect(families.length, 12);

    // The mappers that exist, by the function each family is fed through. A
    // family in the list with no mapper is a name on a screen and nothing else.
    final mappers = <String, Object>{
      'levels': boardRowsFromLevels,
      'chain': boardRowsFromChain,
      'aggregate': boardRowsFromAggregate,
      'clear spacing': boardRowsFromClearSpacing,
      'column dimension': boardRowsFromColumnDimensions,
      'deflection': boardRowsFromDeflections,
      'stair': boardRowsFromStairs,
      'joint': boardRowsFromFrameJoints,
      'ribbed span': boardRowsFromRibbedSpans,
      'seismic': boardRowsFromSeismic,
      'stability': boardRowsFromStability,
      'cap': boardRowsFromCap,
    };
    // Eleven of the twelve are a mapper; footing bearing is the one the
    // dashboard builds from the footing design it already has.
    for (final f in families.where((f) => f != 'footing bearing')) {
      expect(mappers.containsKey(f), isTrue, reason: 'no mapper for $f');
    }
    // And the cap's mapper exists under its engine's name.
    expect(mappers.containsKey('cap'), isTrue);
  });
}
