
## A test reads the language it runs in

A test that compares a string an engine hands over has to read the text of the
language the test runs in, not a fixed Arabic one. The engine hands over both
languages now, and a test looking for the Arabic half fails the moment the app
is set to English - and the failure says "the engine is broken" when what
happened is that the test asked the wrong language.

`expect(r.gates.single.message, contains('not permitted'))`, not
`contains('غير مسموح')`. The Arabic half is the guard's business
(`engine_language_guard`), not a widget test's.

- `conv.py` refuses a prefix that does not open the literal, but it does not
  check that the prefix is the *whole* literal: a prefix that opens a longer
  Arabic sentence gets the tail thrown away, and the pair then has no English
  half. Run `engine_language_guard_test` after every batch — its "a pair with no
  English half" case is what catches it — and open the literal before
  converting anything that looks like it continues past the prefix.
