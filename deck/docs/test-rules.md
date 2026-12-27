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

## A reference keeps Latin digits; a value takes the reader's

«جدول 2-25» is a heading the reader finds by the shape printed in the code, so
its digits stay Latin and the run is isolated (`\u2066…\u2069`) so the dash
between two numbers cannot be reordered. «٢٥ مم» is a quantity and follows the
reader's digits. Build a reference with `ref()` in
`lib/engine/input/text/reference.dart`; the rule is enforced by
`test/l10n/reference_digits_guard_test.dart`, with the deck's 16 existing
offenders recorded in `test/l10n/reference_digits_baseline.txt` as a ratchet
that only comes down.
