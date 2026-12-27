# Test rules the deck learned the hard way

## A test that touches files or the network goes through `tester.runAsync`

`testWidgets` runs on a fake clock. Real file I/O awaited inside it never
completes, because the future is waiting for a clock that is not moving, and the
test hangs instead of failing.

`inputs_save_test` hung for exactly this: it awaits `store.flush(project)` and a
second store's `list()` inside the widget test. It looked like an RTL layout that
would not settle, because in Arabic the label expectation passed and the test
reached the I/O, while in English it failed on the label first. The difference
was where the test stopped, not whether the screen was stable.

The fix:

```dart
await tester.runAsync(() async {
  await store.flush(project);
  read = await ProjectStore(root: root).list();
});
```

## Diagnose a hang with `hasScheduledFrame` before forming a theory

Two theories were tried and were wrong: the caret blink
(`EditableText.debugDeterministicCursor`) and the field's decoration. What
settled it was a build counter that never printed and
`tester.binding.hasScheduledFrame == false` after one pump: no frames pending and
no rebuild loop means the wait is not in the frame pipeline at all.

## A guard that compares text normalises both sides

A guard that reads escaped source (`\'`, `\u200E`) and compares it with a decoded
dictionary key reports correct entries as missing. Decode first, then compare.
The same rule applies to Dart string concatenation: two adjacent literals are one
key, and a scanner that reads only the first line invents missing keys.

## Digits are Latin everywhere; Arabic is for words

One rule, no exceptions: **every number is Latin digits**, on the screen and on
the paper, in both languages. Arabic-Indic digits are not used for values, for
references, or for anything else. Arabic stays for the words around them.

A reference is also a run that must be isolated (`\u2066…\u2069`). `4-8` written
bare inside an Arabic line can come back as `8-4`, because the dash is a neutral
character and the right-to-left paragraph decides where it sits; the reader then
searches for a clause that does not exist. The results panel printed that.

Build a reference with `ref()` in `lib/engine/input/text/reference.dart`. Two
guards enforce the rule: `test/l10n/reference_digits_guard_test.dart` fails on a
reference in Arabic-Indic digits (baseline empty - no debt left) and on a
reference that is not isolated (`reference_isolation_baseline.txt`, 547 lines,
the dictionary's inline refs, to be wrapped and the baseline emptied).

## A digit conversion ships with its isolation, in the same change

Converting Arabic-Indic digits to Latin without isolating them does not fix the
line, it moves the defect: Arabic-Indic digits keep their dash in an Arabic
line, Latin digits flip it (`4-8` prints as `8-4`). So a conversion and the
`\u2066…\u2069` that makes it safe are one change, never two - and when the
number comes out of an engine as a finished line, the isolate belongs inside
the engine, not in the screen that prints it. `test/l10n/dash_order_render_test.dart`
is the picture that settled it; run it with `--tags diagnostic --run-skipped`.
