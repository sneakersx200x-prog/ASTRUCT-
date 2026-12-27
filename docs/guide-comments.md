# The reasons written beside the guide steps

`tools/gen_guides.py` writes the Dart from the guides JSON, and the JSON has
no field for a comment. These comments were written by hand in the generated
file and a regeneration removes them; they are kept here so the reasoning is
not lost while the schema gains a field for it.

## lib/footing_guide.dart

```dart
30:   /// The numbers this step prints, with their clause and page. Empty when the
31:   /// step prints none, which is most of them.
316:     // The printed title of 6-7-1 is «اعتبارات عامة», and the cap is
317:     // what its sub-clauses talk about: the card is titled with the clause and
318:     // says the cap in the line under it. A card titled with a description and
319:     // citing a clause whose title is something else reads as a quotation.
```
