import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/clause_promise_inventory.dart';

import 'clause_promise_inventory.dart';

/// A note that cites a clause is a promise: the report prints it beside a
/// number, and the engineer reading it believes the clause was applied.
///
/// This harness does not check the arithmetic. It checks that no promise is
/// made without being tracked, and it counts how many are asserted by a test
/// and how many are still open debt.
void main() {
  test('every clause-citing note is tracked, and the set is generated', () {
    // The set is not typed by hand: tool/clause_promise_inventory.dart reads the
    // sources and writes it. Two branches that each add a note used to edit the
    // same lines and merge into a coin toss; now each runs the tool and the file
    // is the sources' own answer.
    final List<ClauseNote> notes = scanClauseNotes(Directory.current.path);
    final Set<String> now = <String>{for (final ClauseNote n in notes) n.hash};
    final Set<String> missing = now.difference(kClauseNoteHashes);
    final Set<String> extra = kClauseNoteHashes.difference(now);
    expect(missing, isEmpty,
        reason: 'a note cites a clause and the inventory does not hold it - run '
            'dart run tool/clause_promise_inventory.dart:\n'
            '${notes.where((ClauseNote n) => missing.contains(n.hash)).take(10).map((ClauseNote n) => '${n.path}: ${n.note}').join('\n')}');
    expect(extra, isEmpty,
        reason: 'the inventory holds a hash no note produces any more: '
            '${extra.join(', ')}');

    // And the file is what the generator writes, not what a person typed: a
    // hand-added hash, a deleted comment or a reordered set all fail here.
    final String text =
        File('test/engine/clause_promise_inventory.dart').readAsStringSync();
    expect(rewriteInventory(text, notes), text,
        reason: 'the inventory is not what the generator writes: run '
            'dart run tool/clause_promise_inventory.dart');
  });

  test('every promise is verified, owned, or counted as bare', () {
    // Three states and no fourth: a promise with a test is verified, a promise
    // in the register is debt with an owner, and the rest are bare - counted,
    // and held by a ceiling that may only fall. A register that knew only
    // "tracked" said every promise had been looked at, which is the same lie as
    // a clause-citing note with nobody behind it.
    final owned = kRegisteredDebt.keys.toSet();
    final verified = kTestedClauseNoteHashes;
    expect(owned.difference(kClauseNoteHashes), isEmpty,
        reason: 'the register names a note the inventory does not hold');
    expect(owned.intersection(verified), isEmpty,
        reason: 'a note cannot be both asserted and open debt');
    for (final MapEntry<String, ({String who, String why})> e
        in kRegisteredDebt.entries) {
      expect(e.value.who, isNotEmpty,
          reason: '${e.key} is registered as debt with no owner');
      expect(e.value.why, isNotEmpty,
          reason: '${e.key} is registered as debt with no reason');
    }
    final bare = kClauseNoteHashes
        .difference(verified)
        .difference(owned)
        .length;
    expect(bare, lessThanOrEqualTo(kUnownedCeiling),
        reason: 'the bare promises grew from $kUnownedCeiling to $bare: a new '
            'clause-citing note must arrive with a test or with an owner');
  });

  test('the debt is counted, not hidden', () {
    final open = kClauseNoteHashes.difference(kTestedClauseNoteHashes);
    expect(open.length + kTestedClauseNoteHashes.length, kClauseNoteHashes.length);
    // The number is the report's: promises made, promises asserted, debt.
    // The footing's two equilibrium checks moved from the note set to the
    // tested one: 8-8-2-4 is asserted with numbers in
    // footing_equilibrium_test.dart, so it is a claim and not a note. That is a
    // reclassification, not a raised ceiling: the total grew by the four the
    // footing branch added, and two of those four are now counted as asserted.
    // 16 on the wall-seismic branch: 6-8-3-3-3's two notes - the bar floor with
    // the two ratios, and the verdict line that prints them - are asserted with
    // numbers in wall_seismic_ties_ends_test.dart, so they are claims and not
    // notes. The row they replaced said the clause printed no ratio, which is
    // not a promise anyone could keep.
    // 17: the shear row's no-shear sentence is asserted, because the state it
    // names is the one a reader would otherwise assume had passed.
    expect(kTestedClauseNoteHashes.length, 17);
    // 331 on deck-main; the footing kern refusal adds one clause-citing note.
    // 332 before this branch's combined-footing and horizontal-load notes; the
    // four they add are all debt still: the footing's horizontal-load key, the
    // two sentences the page prints about it, and 6-7-3-3's own sentence.
    // 337 on this tree: the footing's no-stated-ends refusal adds one note.
    // 338 on the tree the overturning limit moved into: the sentence that
    // says the factor is the project's input cites 8-8-2-4, so it is a new
    // promise; the three notes the unit change orphaned are gone from the
    // inventory rather than left as debt for text that no longer exists.
    // 342 on the deep-beam branch: the four notes that design the web steel of
    // 4-2-2-7-1-ك add four promises, and the numbers inside them are asserted
    // in deep_beam_engine_test.dart while the sentences stay debt.
    // 369 on the tree this lands on: the stair v76 delta registered its own
    // thirteen notes, and six of them it then rewrote from cl. 4-3-1-3-2 to
    // cl. 4-3-1-2 without moving their keys, so the inventory held six keys no
    // note produces and missed the six that do. Two more are this branch's: the
    // sentence that says a pass outside the kern is a pass on the factor alone
    // cites 6-7-2-1, and the reduced-area method names 6-7-2-1 in its own
    // sentence.
    // 371 on this tree: the wall's coupling-route sentence became a key with the
    // ratio as its slot, so the lines the guard reads are different lines. Six
    // rows went with the literals that no longer exist and two came with the
    // template; the sentence itself is unchanged, which the probe that prints
    // it in both languages before and after shows word for word.
    // 369 before this branch: the θ that is not computed adds two sentences
    // that cite 8-8-2-2 - the run's note and its step line.
    // 372 on this tree: the pile cap's own sentence names cl. 6-7-1 item 5 as
    // the floor its thickness grows from, and it is debt like the rest - the
    // floor itself is the code's, the sentence beside it is not yet asserted.
    // 372 on this tree. The minimum-steel row gained a second sentence - which
    // of the two set the bars - and it adds no line the guard counts: the
    // clause is cited in the row's first fragment, and the governor sentence
    // carries no clause number of its own.
    // 370 on the wall-seismic branch: the two notes the concentrated row used
    // to carry - "the clause prints no ratio for it" and the sentence beside
    // it - are gone from the source and from the inventory, because text for a
    // clause that does print ratios was debt nobody could ever close. The three
    // notes that replaced them are two asserted and one owned, so the open
    // count falls by the two orphans and gains nothing.
    // 374 on the wall-seismic branch: the tie row and the end-bar row on the
    // wall schedule are new clause-citing notes - four fragments between them -
    // and each is registered as debt against bar_schedules.dart, because the
    // numbers are asserted and the sentences beside them are not.
    // 373 on this tree: the bracing question the columns page asks cites 6-4-2
    // and is registered as debt (the checklist is the engineer's answer and no
    // test can tick it for him), while the bar-schedule notes another branch
    // renamed were re-keyed from four stale entries to the three they produce -
    // the four and the three cancel, and the open count does not move.
    // 375 on this tree: the bracing question prints two sentences - one
    // direction unanswered and both - and the second is its own note, because
    // the join was an English word inside an Arabic slot and a word in a slot
    // is a word the dictionary never sees. The inventory is generated by
    // tool/clause_promise_inventory.dart, so the number follows the sources.
    // 376, not 375: the head's commit 648fcccb added a clause-citing note in
    // bar_schedules.dart (6-2-1-3-4-a, p.6-9) without regenerating the
    // inventory, so the head's own copy of this test was red by one. The
    // inventory here is regenerated from the sources and holds it.
    // 377, not 376: the mesh-clause patch gave the ribbed slab's spacing cap
    // its own note (6-2-1-3-4-a, the two-way slab clause, in bar_schedules),
    // and the inventory was regenerated from the sources after it.
    expect(open.length, 377);
  });
}

/// A small, stable digest: the inventory only needs equality, not security.
/// The key a note is tracked by: 12 hex characters, not a SHA1. It is an FNV-1a
/// pass mixed with a second multiply, short because the inventory is read by
/// eye. A real SHA1 here would produce a different key for every note and the
/// whole inventory would read as stale.
String _noteKey(String s) {
  var h1 = 0x811c9dc5, h2 = 0x1000193;
  for (final c in s.codeUnits) {
    h1 = (h1 ^ c) * 0x01000193 & 0xffffffff;
    h2 = (h2 + c) * 0x85ebca6b & 0xffffffff;
  }
  return (h1.toRadixString(16).padLeft(8, '0') +
          h2.toRadixString(16).padLeft(8, '0'))
      .substring(0, 12);
}
