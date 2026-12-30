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
/// The clause-citing notes the sources hold.
///
/// Not a ceiling and not a debt figure: the size of the set the scanner finds.
/// Pinned because the derived counts cannot see a note that stops being
/// counted, and that failure - a promise that disappears without being paid -
/// is the one this file exists to catch. It may move, with a reason written
/// here in the same commit as the sentence that moved it.
///
/// 394 on my branch on 29 December, after the stair and chapter-6 rewrites;
/// 405 on the merged head the same day, where the bay-grid branch added eleven
/// clause-citing sentences. The number is the merged tree's, because that is
/// where this file runs: 394 + 11.
///
/// The same day it read 393 on my branch while a rewritten sentence cited
/// «6-1 item ي» in a form the scanner did not see - which is the case this pin
/// is for.
// 412 on this tree: the pin read 405 and the merged patches after it added
// seven clause-citing notes - the pile cap's sentence, the wall's two, the
// stair's and the three the report work brought. The pin exists for the other
// direction: a note that stops being counted because a sentence was edited
// until the scanner no longer sees its clause. That is not what happened here;
// every one of the seven is a new sentence, and the inventory is generated, so
// the number follows the sources.
// 417: this branch's walls add five sentences above the pin - the intersection
// row's two, and the Q_u row's three: the analysis's share, the engineer's
// override, and the not-computed case. Each cites its clause. The inventory is
// generated, so the number follows the sources.
// 420: the deflection merge (0cebf7b44) added four sentences that cite a
// clause and were not in the inventory: the ratio line and the two-way panel
// line in slab_concentrated_load.dart (cl. 6-2-1-5-2 and cl. 6-2-1-5-1), the
// E_c line in slab_deflection.dart (Eq 2-1, cl. 2-3-3-1) and the resistance
// line in slab_yield_line.dart (Eq [6-10]). Four notes, four hashes, and the
// debt count rose by the same four - they are counted, not hidden. The
// inventory was regenerated with the tool the test names, not edited by hand.
// 424: the slab detailing rows of cl. 6-2-1-3-4 added four sentences that
// cite a clause: the three branch أ basis lines in slab_detailing.dart (the
// 200 mm spacing, the 5 bars per metre, the secondary share) and the branch ب
// label on the positive-steel-cut row. Four notes, four hashes, and the debt
// count rose by the same four - they are counted, not hidden. The inventory
// was regenerated with `dart run tool/clause_promise_inventory.dart`, not
// edited by hand.
const int kNoteTotal = 424;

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
        reason:
            'a note cites a clause and the inventory does not hold it - run '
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
    final bare =
        kClauseNoteHashes.difference(verified).difference(owned).toSet();
    // Name them, do not count them. A ceiling that reports only a number sends
    // the reader to a 400-row file with no way to tell which row is new; the
    // inventory already carries the file and the start of the sentence above
    // every hash, and that is what a person can act on.
    final Map<String, String> labelled = _labels(
        File('test/engine/clause_promise_inventory.dart').readAsStringSync());
    expect(bare.length, lessThanOrEqualTo(kUnownedCeiling),
        reason:
            'the bare promises grew from $kUnownedCeiling to ${bare.length}: '
            'a new clause-citing note must arrive with a test or with an owner.\n'
            '${(bare.toList()..sort()).map((String h) => '  $h  ${labelled[h] ?? '(no comment in the inventory)'}').join('\n')}');
  });

  test('the debt is counted, not hidden', () {
    final open = kClauseNoteHashes.difference(kTestedClauseNoteHashes);
    expect(
        open.length + kTestedClauseNoteHashes.length, kClauseNoteHashes.length);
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
    // 15, not 17: two hashes in this set were re-keyed by the bidi pass and no
    // comment recorded which sentence each one was, so they are counted as bare
    // debt until the tests that assert them are pointed at the notes again. A
    // promise left "asserted" against a hash no note produces is the lie this
    // count exists to stop, so the number comes down with the sentences it
    // names, not to keep a total level.
    expect(kTestedClauseNoteHashes.length, 15);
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
    // The debt is not a number to keep level: it is the inventory minus the
    // asserted set, and the identity is what has to hold. A fixed number here
    // passed while a promise was quietly leaving the count, because the count
    // is derived and a derived count moves with its inputs.
    expect(open, kClauseNoteHashes.difference(kTestedClauseNoteHashes));
    expect(
        open.length, kClauseNoteHashes.length - kTestedClauseNoteHashes.length);

    // What the identity cannot see is the promise that stops being counted: a
    // sentence that still cites a clause but no longer matches the scanner
    // leaves both sides of the identity one lower, and the debt looks right.
    // That is how a note went missing on 29 December - «cl 6-1-7 states» became
    // «the analysis clause prints», and the debt fell by one in silence. So the
    // inventory's own size is pinned, and a note that leaves it has to be
    // explained beside kNoteTotal before the number moves.
    expect(kClauseNoteHashes.length, kNoteTotal,
        reason: 'the inventory holds ${kClauseNoteHashes.length} notes against '
            '$kNoteTotal: a note that stopped being counted - a sentence edited '
            'until the scanner no longer sees its clause - is a promise that '
            'left the debt without being paid. Fix the sentence, or explain the '
            'change beside kNoteTotal.');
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

/// hash -> the comment the inventory carries above it, as one line.
///
/// The inventory keeps a `// file.dart: the start of the sentence` line over
/// each hash it writes, so a bare promise can be named by the sentence it
/// makes rather than by twelve hex characters.
Map<String, String> _labels(String inventory) {
  final Map<String, String> out = <String, String>{};
  String? pending;
  for (final String line in inventory.split('\n')) {
    final String t = line.trim();
    if (t.startsWith('//')) {
      pending = t.substring(2).trim();
      continue;
    }
    final RegExpMatch? m = RegExp(r"^  '([0-9a-f]{12})',$").firstMatch(line);
    if (m != null) {
      if (pending != null) out[m.group(1)!] = pending;
      pending = null;
      continue;
    }
    pending = null;
  }
  return out;
}
