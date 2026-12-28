# Clauses the code is silent on

A row that cannot be computed has two different reasons, and they must not read
the same. "The code prints no limit for this" is an engineering decision already
made by the code; "the app has no field for this" is work not yet done. This
file records the first kind so it is never mistaken for the second.

## The strut and node stress at a pile cap

`deck/lib/engine/design/foundation/pile_cap_engine.dart`, the row
`STRUT AND NODE STRESS`.

cl 6-7-2-4 (item 3, printed p.6-73) permits the strut-and-tie model for footings
and caps under cl 6-1, and this edition prints **no strut or node stress limit**.
The model is permitted and its stresses are not specified, so the row cannot
compare anything against anything. It says so, with the clause and the page.

This is not a missing input and not a missing field: no number the engineer can
type makes the row computable. Inventing a limit from another code would be
inventing a clause, which is the one thing the app does not do.

Status: stated on the row, closed as a decision, not as debt.
