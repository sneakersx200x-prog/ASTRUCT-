import 'package:material_ui/material_ui.dart';

/// Neutral interface inks from the ASTRUCT colour sheet. These are not element
/// colours. CAD's dedicated engineering drawing surface is separate.
abstract final class DeckDark {
  static const background = Color(0xFF09090B);
  static const surface = Color(0xFF111113);
  static const surfaceAlt = Color(0xFF17171A);
  static const hover = Color(0xFF1D1D21);
  static const border = Color(0xFF26262B);
  static const borderStrong = Color(0xFF34343B);
  static const faint = Color(0xFF80808A);
  static const muted = Color(0xFFA1A1AA);
  static const text = Color(0xFFFAFAFA);
  static const blue = Color(0xFF5B9CFF);
  static const violet = Color(0xFFA78BFA);
  static const pink = Color(0xFFF472B6);
  static const rose = Color(0xFFFB7185);
  static const orange = Color(0xFFFB923C);
  static const amber = Color(0xFFFBBF24);
  static const lime = Color(0xFFA3E635);
  static const green = Color(0xFF4ADE80);
  static const teal = Color(0xFF2DD4BF);
  static const cyan = Color(0xFF38BDF8);
  static const indigo = Color(0xFF818CF8);

  /// Not in the deck. Kept because a module glyph already uses it: the sheet
  /// names ten spectrum hues, the element cards need a few more, and removing a
  /// colour a screen draws in is a change to that screen, not to the palette.
  static const fuchsia = Color(0xFFE879F9);

  /// The deck's own inverse pair: the colour of a filled control and the ink
  /// that reads on it. In the deck the interface is neutral, so the "action"
  /// colour is the text colour turned into a ground - white on black, black on
  /// paper - never a blue.
  static const inverse = Color(0xFFFAFAFA);
  static const onInverse = Color(0xFF09090B);

  /// Amber that holds as text on this ground. The spectrum amber is a fill; a
  /// review word set in it is unreadable on the dark surface.
  static const warn = Color(0xFFFBBF24);
}

abstract final class DeckLight {
  static const background = Color(0xFFF6F6F4);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFFAFAF9);
  static const hover = Color(0xFFF1F1EF);
  static const border = Color(0xFFE4E4E0);
  static const borderStrong = Color(0xFFD0D0CA);
  static const faint = Color(0xFF74747C);
  static const muted = Color(0xFF5C5C63);
  static const text = Color(0xFF0A0A0B);
  static const blue = Color(0xFF2563EB);
  static const violet = Color(0xFF7C3AED);
  static const pink = Color(0xFFDB2777);
  static const rose = Color(0xFFE11D48);
  static const orange = Color(0xFFEA580C);
  static const amber = Color(0xFFD97706);
  static const lime = Color(0xFF65A30D);
  static const green = Color(0xFF16A34A);
  static const teal = Color(0xFF0D9488);
  static const cyan = Color(0xFF0284C7);
  // Two hues the sheet does not name, added for the wall and stair marks so the
  // eight element cards can each hold a different colour without borrowing one
  // of the three reserved for the verdict.
  static const indigo = Color(0xFF6366F1);

  /// See DeckDark.fuchsia: used by module_glyphs, not named by the deck.
  static const fuchsia = Color(0xFFC026D3);

  /// See DeckDark.inverse.
  static const inverse = Color(0xFF0A0A0B);
  static const onInverse = Color(0xFFFAFAFA);

  /// See DeckDark.warn: on paper the review word is the darker amber.
  static const warn = Color(0xFFB45309);
}
