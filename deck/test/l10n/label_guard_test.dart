import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/models.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// A label is a word, and the shell's labels are the dictionary's.
///
/// The sidebar, the rail, the bottom bar and the modules page all print a
/// label from [Nav]: the group's name and the item's title. Three ways a label
/// goes wrong, and the third one shipped: the item carried its Arabic beside
/// its English, so the word was one no translator saw and the Arabic guard had
/// to baseline it.
///
/// * a label that is not a key, so it prints English on an Arabic screen;
/// * a label whose Arabic is the English again, which is the same failure with
///   a dictionary entry on top of it;
/// * a label that is a sentence, or that still carries Latin letters: a label
///   is read at a glance in a 76-wide rail, and a phrase there is not a label.
///
/// The nav is where this is checked because it is the one list of labels the
/// app keeps: a page that adds a label adds it here, and this walks whatever is
/// here rather than a count written down in the test.
final RegExp _latin = RegExp(r'[A-Za-z]');

void main() {
  final List<String> labels = <String>[
    for (final NavGroup g in Nav.groups) g.en,
    for (final NavItem i in Nav.all) i.en,
  ];

  test('every label in the nav is a key with Arabic of its own', () {
    final List<String> offenders = <String>[];
    for (final String label in labels) {
      final String? ar = translations[label];
      if (ar == null) {
        offenders.add('$label: no entry');
      } else if (ar == label) {
        offenders.add('$label: the Arabic is the English');
      }
    }
    expect(offenders, isEmpty,
        reason: 'a label prints English on an Arabic screen:\n${offenders.join('\n')}');
  });

  test('no label carries a Latin letter or a sentence', () {
    final List<String> offenders = <String>[];
    for (final String label in labels) {
      final String ar = translations[label] ?? label;
      if (_latin.hasMatch(ar)) offenders.add('$label -> $ar (Latin)');
      if (ar.split(RegExp(r'\s+')).length > 3) {
        offenders.add('$label -> $ar (${ar.split(RegExp(r'\s+')).length} words)');
      }
    }
    expect(offenders, isEmpty,
        reason: 'a label is a word, not a phrase:\n${offenders.join('\n')}');
  });

  test('every bottom-bar shortcut names an item that exists', () {
    final Set<String> ids = <String>{for (final NavItem i in Nav.all) i.id};
    final List<String> missing = <String>[
      for (final String id in Nav.mobileIds)
        if (!ids.contains(id)) id,
    ];
    expect(missing, isEmpty,
        reason: 'a shortcut points at nothing, so the bar prints the first item instead:\n${missing.join('\n')}');
  });

  test('the label the shell prints is the dictionary\'s, in both languages', () {
    for (final NavItem i in Nav.all) {
      expect(i.label(false), i.en);
      expect(i.label(true), translations[i.en]);
    }
  });
}
