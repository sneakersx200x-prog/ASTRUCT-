// Who owns the language: the state, the theme, or the words?
//
// Three things in this app answer to "is it Arabic", and they are three
// different values:
//
//   * the words - `currentLanguage` in lib/engine/input/text/language.dart,
//     which every tr() reads;
//   * the font - the `isAr` argument the theme is built with, which chooses
//     IBM Plex Sans Arabic or Inter;
//   * the direction - the Directionality in lib/app.dart, from `s.isAr`.
//
// In the app they all come from one AppState, so they agree. This file holds
// that: it measures what each one reads, so a change that makes one of them
// read something else fails here instead of showing up as a page that is half
// Arabic and half not.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  tearDown(clearLanguageOverride);

  test('the words read the state, and the state writes them', () {
    clearLanguageOverride();
    final AppState ar = AppState(isAr: true, webFonts: false);
    addTearDown(ar.dispose);
    expect(currentLanguage, 'ar',
        reason: 'the words did not follow the state that says Arabic');

    ar.setArabic(false);
    expect(currentLanguage, 'en',
        reason: 'setArabic moved the flag and left the words where they were');

    final AppState en = AppState(isAr: false, webFonts: false);
    addTearDown(en.dispose);
    expect(currentLanguage, 'en');
  });

  test('the theme chooses a face and does not touch the words', () {
    clearLanguageOverride();
    final AppState en = AppState(isAr: false, webFonts: false);
    addTearDown(en.dispose);
    expect(currentLanguage, 'en');

    // The theme is built for Arabic while the app holds English: the face
    // changes and the words do not. If this ever fails, the theme has become a
    // second owner of the language, and the two can disagree.
    final ThemeData arabic = AppTheme.build(Brightness.light,
        isAr: true, webFonts: false);
    expect(currentLanguage, 'en',
        reason: 'building a theme for Arabic changed the language the words '
            'are read in');
    expect(arabic.textTheme.bodyMedium?.fontFamily, 'IBM Plex Sans Arabic');
    final ThemeData latin = AppTheme.build(Brightness.light,
        isAr: false, webFonts: false);
    expect(latin.textTheme.bodyMedium?.fontFamily, 'Inter');
  });

  test('a second state is a second owner, and the last one written wins', () {
    clearLanguageOverride();
    final AppState ar = AppState(isAr: true, webFonts: false);
    addTearDown(ar.dispose);
    expect(currentLanguage, 'ar');

    // The hazard, measured rather than described: currentLanguage is one
    // global, so a second AppState silently re-reads every screen's words
    // while the first state still says Arabic - and the theme and the
    // direction still follow the first one.
    final AppState other = AppState(isAr: false, webFonts: false);
    addTearDown(other.dispose);
    expect(currentLanguage, 'en',
        reason: 'the second state did not take the words over');
    expect(ar.isAr, isTrue,
        reason: 'the first state still says Arabic while the words say English: '
            'this is the shape a page is half Arabic and half not');
  });
}
