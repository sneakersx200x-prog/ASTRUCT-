# Not portable

Things the old app does that must not be carried into the deck, with where they
live so nobody ports them back by accident.

- **Anchorage does not set the footing's thickness.** `ar6`, commit `d8a32564`,
  `lib/footing_engine.dart:1281` puts `dowelCompressionMm + coverMm + barDepthMm`
  in the list the thickness is the maximum of. cl. 4-2-5-1 (ج) sizes the DOWEL;
  cl. 6-7-1 (p.6-69) sizes the pad on 300 mm, the column section, punching and
  shear, plus the cover and the bar. The pad is sized on 6-7-1 and only that,
  and a dowel that needs more embedment gets a bent tail, stated on the row -
  not a deeper pad. `test/engine/footing_anchorage_is_not_thickness_test.dart`
  holds it: the five-storey case is **550 mm**, and the 714 mm a dowel-sized pad
  would come out at is asserted not to be the thickness.
