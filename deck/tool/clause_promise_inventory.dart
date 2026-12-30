// The inventory of clause-citing notes, generated from the sources.
//
// `test/engine/clause_promise_inventory.dart` holds four things:
//
//   kClauseNoteHashes     every note in lib/engine/design that cites a clause
//   kTestedClauseNoteHashes  the notes a test asserts
//   kRegisteredDebt       the notes that are open debt, with an owner
//   kUnownedCeiling       the ceiling on notes that are neither
//
// Only the first is a fact about the sources. The other three are judgement -
// which note a test asserts, who owns a debt - so they stay hand-written. The
// first one is written here, because a file that a person types hashes into is
// a file that conflicts with every other branch that adds a note: two branches
// add two different notes, both edit the same set, and the merge is a coin
// toss over which hash survives.
//
// The generator keeps the order the file already has, drops the hashes whose
// note is gone, and appends the new ones at the end with a comment naming the
// file and the start of the sentence. The comments above the hashes are kept
// by hash, so an engineer's note about a promise survives every run.
//
// Run it after changing a note:
//
//   dart run tool/clause_promise_inventory.dart
//
// and `--check` to ask whether the file is current without writing it. The
// test does the same check, so a hand-edited set fails there too.
import 'dart:io';

/// A note that cites a clause, as the harness reads it. The pattern is the one
/// the test has always used: `cl.`, the Arabic `ص.`, `Eq [`, or a clause number
/// of the form 6-8-3 or a family prefix the chapter indexes carry.
final RegExp clausePattern =
    RegExp(r'(cl\.|ص\.|Eq \[|\b[0-9]-[0-9]-[0-9]|4-2-|6-7-|6-11-)');

/// A single-quoted Dart literal, escapes and all.
final RegExp literalPattern = RegExp(r"'((?:[^'\\]|\\.)*)'");

/// The shortest note the harness counts: a fragment under this length is a
/// word beside a number, not a sentence that promises anything.
const int kShortestNote = 25;

const String kSetOpen = 'const Set<String> kClauseNoteHashes = {';

/// The fewest notes the inventory has ever held, written by this generator and
/// never typed by hand.
///
/// The set above is generated, so a note that stops being counted - a sentence
/// edited until the scanner no longer sees its clause - leaves it silently, and
/// both sides of the debt identity fall together. A hand-written total used to
/// catch that, and it had to be raised beside every feature that added a note:
/// a ceiling that moves with every feature is a register, not a guard.
///
/// This floor only ever rises, and the generator refuses to write a smaller
/// set. Growth is free and needs no edit; a shrink stops the generator and
/// names the hashes that left, which is the only case worth a person's time.
const String kFloorLine = 'const int kNoteCountFloor =';

/// A small, stable digest: the inventory only needs equality, not security.
/// A real SHA1 here would produce a different key for every note and the whole
/// inventory would read as stale.
/// The note without the direction marks the bidi pass puts around a number.
///
/// A promise is a sentence, and U+2066..U+2069 are not part of it: they are the
/// marks that keep a number's own direction inside an Arabic line, and a pass
/// that adds one around a clause number used to re-key every note it touched.
/// Eighteen register entries went stale that way in a single day, and each one
/// looked like a promise that had disappeared. The hash is taken on the
/// sentence, so a mark is free.
String bareNote(String note) => note
    .replaceAll(RegExp(r'[\u2066-\u2069]'), '')
    .replaceAll(RegExp(r'\\u206[6-9]'), '');

String noteKey(String s) {
  var h1 = 0x811c9dc5, h2 = 0x1000193;
  for (final c in s.codeUnits) {
    h1 = (h1 ^ c) * 0x01000193 & 0xffffffff;
    h2 = (h2 + c) * 0x85ebca6b & 0xffffffff;
  }
  return (h1.toRadixString(16).padLeft(8, '0') +
          h2.toRadixString(16).padLeft(8, '0'))
      .substring(0, 12);
}

/// One note the sources carry.
class ClauseNote {
  const ClauseNote({
    required this.hash,
    required this.path,
    required this.note,
  });

  final String hash;

  /// The file, relative to the package root: `lib/engine/design/...`.
  final String path;
  final String note;

  String get fileName => path.split('/').last;
}

/// Every clause-citing note under [root], in the order the scan meets them.
///
/// Comments are skipped: they carry apostrophes that would open a false
/// literal, and a promise is a string the report prints, not a remark in the
/// source.
List<ClauseNote> scanClauseNotes(String root) {
  final Directory dir = Directory('$root/lib/engine/design');
  final List<File> files = dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((File f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));
  final List<ClauseNote> out = <ClauseNote>[];
  final Set<String> seen = <String>{};
  for (final File f in files) {
    final String path = f.path.replaceFirst(RegExp('^$root/'), '');
    final String source = f
        .readAsStringSync()
        .split('\n')
        .where((String l) => !l.trimLeft().startsWith('//'))
        .join('\n');
    // Adjacent literals are one sentence. Dart joins `'... is not '` and
    // `'held'` into one string and the report prints it as one, but the
    // scanner used to hash each literal on its own, so the key was the
    // fragment: a line wrap, an l10n conversion or any reformatting re-keyed a
    // promise that had not changed a word, and the gate cried wolf on a
    // re-indent. Two notes left the inventory that way and were neither lost
    // nor different. A gate that fires on formatting teaches people to ignore
    // it, and the next promise that really does go gets through.
    final List<RegExpMatch> literals =
        literalPattern.allMatches(source).toList();
    for (int i = 0; i < literals.length; i++) {
      String note = literals[i].group(1)!;
      int last = i;
      while (last + 1 < literals.length &&
          source
              .substring(literals[last].end, literals[last + 1].start)
              .trim()
              .isEmpty) {
        last++;
        note += literals[last].group(1)!;
      }
      i = last;
      if (note.length <= kShortestNote || !clausePattern.hasMatch(note)) {
        continue;
      }
      final String hash = noteKey('$path|${bareNote(note)}');
      if (!seen.add(hash)) continue;
      out.add(ClauseNote(hash: hash, path: path, note: note));
    }
  }
  return out;
}

/// The comment above one hash, as the file holds it, or null.
Map<String, List<String>> readComments(String inventory) {
  final List<String> lines = inventory.split('\n');
  final Map<String, List<String>> out = <String, List<String>>{};
  final int open = lines.indexWhere((String l) => l.startsWith(kSetOpen));
  if (open < 0) return out;
  final List<String> pending = <String>[];
  for (int i = open + 1; i < lines.length; i++) {
    final String l = lines[i];
    if (l == '};') break;
    final String t = l.trim();
    if (t.startsWith('//')) {
      pending.add(l);
      continue;
    }
    final RegExpMatch? m = RegExp(r"^  '([0-9a-f]{12})',$").firstMatch(l);
    if (m != null) {
      if (pending.isNotEmpty) out[m.group(1)!] = List<String>.of(pending);
      pending.clear();
      continue;
    }
    pending.clear();
  }
  return out;
}

/// The hashes the file currently holds, in the order it holds them.
List<String> readHashes(String inventory) {
  final List<String> lines = inventory.split('\n');
  final int open = lines.indexWhere((String l) => l.startsWith(kSetOpen));
  if (open < 0) return const <String>[];
  final List<String> out = <String>[];
  for (int i = open + 1; i < lines.length; i++) {
    final String l = lines[i];
    if (l == '};') break;
    final RegExpMatch? m = RegExp(r"^  '([0-9a-f]{12})',$").firstMatch(l);
    if (m != null) out.add(m.group(1)!);
  }
  return out;
}

/// The comment a new hash arrives with: the file and the start of the
/// sentence, so the reader can find the note without a lookup.
List<String> defaultComment(ClauseNote n) {
  final String sentence = n.note.replaceAll(RegExp(r'\s+'), ' ').trim();
  final String head =
      sentence.length <= 68 ? sentence : '${sentence.substring(0, 65)}...';
  return <String>['  // ${n.fileName}: $head'];
}

/// The inventory with its set of hashes rewritten from [notes].
///
/// The order the file already has is kept, hashes whose note is gone are
/// dropped, and the notes the file does not hold yet are appended in the order
/// the scan meets them. Every other line of the file - the header, the tested
/// set, the register, the ceiling - is returned untouched.
String rewriteInventory(String inventory, List<ClauseNote> notes) {
  final List<String> lines = inventory.split('\n');
  final int open = lines.indexWhere((String l) => l.startsWith(kSetOpen));
  if (open < 0) {
    throw StateError('the inventory has no $kSetOpen');
  }
  int close = -1;
  for (int i = open + 1; i < lines.length; i++) {
    if (lines[i] == '};') {
      close = i;
      break;
    }
  }
  if (close < 0) throw StateError('the inventory set is not closed');

  final Map<String, ClauseNote> byHash = <String, ClauseNote>{
    for (final ClauseNote n in notes) n.hash: n,
  };
  final Map<String, List<String>> comments = readComments(inventory);
  final List<String> current = readHashes(inventory);

  final List<String> body = <String>[];
  final Set<String> written = <String>{};
  for (final String hash in current) {
    if (!byHash.containsKey(hash)) continue;
    final List<String>? c = comments[hash];
    if (c != null) body.addAll(c);
    body.add("  '$hash',");
    written.add(hash);
  }
  for (final ClauseNote n in notes) {
    if (written.contains(n.hash)) continue;
    body.addAll(defaultComment(n));
    body.add("  '${n.hash}',");
    written.add(n.hash);
  }
  // The floor sits on the line above the set, written here and read back on the
  // next run: it only ever rises, and `main` refuses to write a smaller set.
  final RegExp floorPattern = RegExp('^' + kFloorLine + r' (\d+);$');
  int floor = 0;
  int floorAt = -1;
  for (int i = 0; i < lines.length; i++) {
    final RegExpMatch? m = floorPattern.firstMatch(lines[i]);
    if (m != null) {
      floor = int.parse(m.group(1)!);
      floorAt = i;
      break;
    }
  }
  if (notes.length > floor) floor = notes.length;
  final String floorLine = '$kFloorLine $floor;';
  final List<String> head = floorAt >= 0
      ? <String>[
          ...lines.sublist(0, floorAt),
          floorLine,
          ...lines.sublist(floorAt + 1, open),
          lines[open],
        ]
      : <String>[
          ...lines.sublist(0, open),
          floorLine,
          lines[open],
        ];

  return <String>[
    ...head,
    ...body,
    ...lines.sublist(close),
  ].join('\n');
}

/// What a run would change, in the words the person running it needs.
String report(String inventory, List<ClauseNote> notes, {required bool stale}) {
  final Set<String> held = readHashes(inventory).toSet();
  final Set<String> now = notes.map((ClauseNote n) => n.hash).toSet();
  final List<ClauseNote> added =
      notes.where((ClauseNote n) => !held.contains(n.hash)).toList();
  final List<String> removed =
      readHashes(inventory).where((String h) => !now.contains(h)).toList();
  final StringBuffer b = StringBuffer()
    ..writeln('${notes.length} clause-citing notes in the sources, '
        '${held.length} in the inventory');
  for (final ClauseNote n in added) {
    b.writeln('  + ${n.hash}  ${n.fileName}: '
        '${n.note.replaceAll(RegExp(r'\s+'), ' ').substring(0, n.note.length > 60 ? 60 : n.note.length)}');
  }
  for (final String h in removed) {
    b.writeln('  - $h  (no note in the sources produces it)');
  }
  if (!stale) b.writeln('the inventory is current');
  return b.toString().trimRight();
}

void main(List<String> args) {
  final String root = Directory.current.path;
  final File file = File('test/engine/clause_promise_inventory.dart');
  if (!file.existsSync()) {
    stderr.writeln('run this from deck/: '
        'test/engine/clause_promise_inventory.dart is not here');
    exit(2);
  }
  final List<ClauseNote> notes = scanClauseNotes(root);
  final String inventory = file.readAsStringSync();
  final String next = rewriteInventory(inventory, notes);
  final bool stale = next != inventory;
  final bool check = args.contains('--check');
  // A note that leaves the inventory leaves the debt identity balanced and
  // says nothing: the count falls on both sides. So the generator stops here
  // and names what left, and a shrink has to be asked for by hand.
  final Set<String> gone = readHashes(inventory).toSet()
    ..removeAll(<String>{for (final ClauseNote n in notes) n.hash});
  if (gone.isNotEmpty && !args.contains('--allow-shrink')) {
    stderr.writeln('${gone.length} note(s) left the inventory and would be '
        'dropped without being paid:');
    for (final String h in gone) {
      stderr.writeln('  $h  ${(readComments(inventory)[h] ?? const <String>[]).join(' ')}');
    }
    stderr.writeln('fix the sentence, or run with --allow-shrink and say why '
        'in the commit');
    exit(3);
  }
  stdout.writeln(report(inventory, notes, stale: stale));
  if (!stale) return;
  if (check) {
    stderr.writeln('the inventory is stale: run '
        '`dart run tool/clause_promise_inventory.dart`');
    exit(1);
  }
  file.writeAsStringSync(next);
  stdout.writeln('written: test/engine/clause_promise_inventory.dart');
}
