// Stailo's avatar, in one file and one function: the app's own icon.
//
// The user's decision: no new mark. Stailo is drawn with the ASTRUCT icon the
// launcher already uses - the same asset files, not a copy redrawn - and it
// follows the theme the way the icon does: white tile on dark, black tile on
// light.
//
// [BrandMark] is that picture, and it already carries the two assets and the
// fallback. This function is the one place a Stailo avatar is made, so a screen
// that shows Stailo never names an asset: if the icon changes, it changes here
// once, which is the rule the app's own name taught when it was printed two
// ways.
import 'package:flutter/material.dart';

import '../widgets/brand_mark.dart';

/// The sizes Stailo is drawn at in the chat. The avatar beside a message is
/// [kStailoAvatarSmall] or smaller; the head of the page is the large one.
const double kStailoAvatarSmall = 32;
const double kStailoAvatarMedium = 48;

/// Stailo's avatar at [size], from the app's own icon.
Widget stailoMark({double size = kStailoAvatarSmall}) =>
    BrandMark(size: size);
