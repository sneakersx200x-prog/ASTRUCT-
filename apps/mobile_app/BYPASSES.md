
## Goldens regenerated 2026-12-27, on a base that was already stale

`layout_screen_golden`, `plan_editor_golden` and `inputs_screen_golden` were
failing before any Arabic work landed on this branch. Measured on
`7db64aca2b7f2b3517f0ec0ff577810a912b5ff6` in a clean worktree, the same tests
report the same pixels: `layout_plan_inputs` 17.98% (73404px),
`plan_editor_empty` 20.52% (57608px), `inputs_covers_defaults` 31.66%
(205142px). The screens changed with the merge - a header with icons, the
«Fire-protective paint / not applied» row, «Beam continuity: from the line's
own spans» - and the images were never remade.

They are remade here with `flutter test --update-goldens`, so the reference is
the screen as it is today. Two things to know:

1. **They will be remade again** when the header unification lands. That is
   expected, not a regression.
2. **The images now record the Arabic screen**, because that is what the app
   renders by default. A golden that depends on the session's language is
   fragile: if a screen should be pinned to one language in its test, pin it
   there rather than relying on whatever the previous test left behind.
