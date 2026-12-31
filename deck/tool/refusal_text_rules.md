# How a refusal travels

Three rules, each one learned from a reader who was shown something wrong.

## A key carries its values, and they travel together

A refusal is a dictionary key with `{0}`, `{1}` where the values go. The engine
returns the key and the values as two things a caller cannot separate by
accident: `FootingsDesign.refusal` / `refusalArgs`, `ColumnsDesign.refusal` /
`refusalArgs`, `FootingReason.key` / `args`.

A page with a dictionary prints the key through `trf(key, args)`. Never `tr(key)`
on a key with a slot in it: the reader gets the hole.

## A refusal under a picture carries its key, not only its sentence

`PadsFor3D` hands a page `refusalKey` and `refusalArgs` beside the filled
`refusal`. The filled sentence is for the places with no dictionary - tests and
diagnostics. A page that prints the filled sentence on an Arabic screen prints
the engine's English, which is the defect this rule exists for.

## A join of two keys is not translatable, so a page shows one and counts the rest

`refusal` joins several keys with `; `. No dictionary holds that join, so `tr`
returns it in English whatever the page's language. A page prints the first key
through `trf` and appends `· +N` for the rest. `FootingsDesign.refusalKeys`
gives them one each for exactly this.
