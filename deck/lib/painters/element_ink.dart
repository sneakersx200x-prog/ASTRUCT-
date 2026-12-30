// One colour per structural element, in one place.
//
// The same column is drawn on the plan, in the 3D and on the sheet. A colour
// that is blue on one screen and amber on the next is a colour the eye has to
// learn twice, and a drawing where every member is the same ink is a drawing
// where the reader finds the column by counting lines. The colours are taken
// from the theme so they follow the light and the dark page, and they are named
// here so no screen invents a fifth one.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The structural members the app draws.
enum StructuralElement { slab, beam, column, footing, wall, opening }

/// The ink an element is drawn in, on the page's own theme.
Color inkFor(StructuralElement e, AppTokens t) {
  switch (e) {
    case StructuralElement.slab:
      return t.violet;
    case StructuralElement.beam:
      return t.blue;
    case StructuralElement.column:
      return t.amber;
    case StructuralElement.footing:
      return t.green;
    case StructuralElement.wall:
      return t.text;
    case StructuralElement.opening:
      return t.cyan;
  }
}

/// The element a label or a legend names, in the same order everywhere.
String keyOf(StructuralElement e) {
  switch (e) {
    case StructuralElement.slab:
      return 'Slab';
    case StructuralElement.beam:
      return 'Beam';
    case StructuralElement.column:
      return 'Column';
    case StructuralElement.footing:
      return 'Footing';
    case StructuralElement.wall:
      return 'Wall';
    case StructuralElement.opening:
      return 'Opening';
  }
}
