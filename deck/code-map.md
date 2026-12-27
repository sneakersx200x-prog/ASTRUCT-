# Code map: the rules the engine layer holds itself to

One page of rules, each with the case that produced it. A rule without a case is
an opinion; a case without a rule is a bug that will come back.

## 1. A method's conditions are checked before its number, not after

A design method applies inside conditions the code prints. A method applied
outside them does not produce a number that is slightly off: it produces a number
that is wrong and looks computed, and the reader has no way to tell.

So, in the engine:

- every applicability condition is its own row, with its own limit and its own
  clause, and it is checked before the method computes anything;
- when a condition fails the method returns nothing for that panel, and the row
  that would have carried the number says `not computed` with the reason;
- the refusal names the condition that failed, not "one of its conditions".

Case: the flat slab's empirical method, 6-2-5-5 (`lib/engine/design/slab/
flat_slab.dart`). Condition 2 alone carries three limits - a tenth between
neighbouring bays, a fifth between bays that are not adjacent, and an edge bay
that may be shorter than an interior one but never longer - and each is a row.
A project outside any of them gets no static moment, no strip moments and no
steel, and the page says which one stopped it.

## 2. A number the engineer typed is labelled as his

The engine's own numbers and the engineer's entries travel in the same tables and
the same drawings. The one that came from a person says so, in the screen's state
word and in the drawing's text, because a computed number gets checked and a
typed one gets trusted.

Case: the length of the span-middle top bars in a flat slab. Clause 6-19 gives
the moment and not the length, so the length is the engineer's; the row reads
"entered by the engineer" and the DXF prints "(entered by the engineer, not
computed by the clause)".
