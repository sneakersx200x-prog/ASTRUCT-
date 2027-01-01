# Work rules

Derived from one day of work. Each line below cost a wrong report, a
retracted claim, or a fix that had to be undone. They are not style
preferences.

## Measuring

1. Measure the source, not a representation of it.
   A `Text` widget keeps its hint in the tree next to the value.
   `EditableText.controller.text` has the value. A golden rendered without
   fonts draws every character as a box — the box is the font, not the
   character. A sha from a local branch is not the remote head.
   Every measurement states WHAT it read and FROM WHERE.
   _31 Dec: a card shot in a fontless test was all boxes; it proved the font
   was missing, nothing about the text._

2. A claim about the code is verified in the code.
   A screenshot says where to look. It never says the defect exists.
   _31 Dec: "the isolate marks print as boxes" came from a render that had no
   Arabic face at all — 277 other lines carry the same marks._

3. "It landed" is not evidence.
   `git rev-parse` / `git ls-remote` / `git cat-file -e` in the same
   command as the claim. A head quoted from memory is a guess.
   _31 Dec: `dcb6baeeb` was cited as the head; `git cat-file -t` said it is not
   an object in the repository at all._

4. A test that cannot fail is not a measurement.
   Every guard gets one run where it fails on purpose, and the failure is
   quoted. A guard that passes on everything looks exactly like a working
   guard.
   _31 Dec: `walls_inputs_finite_test` asked whether a file `contains` a
   function name — it passed on wrong code and failed on right code in another
   file._

5. A test must do what the user does.
   Type, then leave the field. A field that writes on focus loss is not
   tested by typing into it.
   _31 Dec: `combined_footing_screen_test` looked for a card below the fold; the
   user scrolls to it, and the test had to scroll too._

6. A test never picks a value the project supplies.
   If the number comes from the project, the test reads it from the
   project. A test that hardcodes 420 when the project says 400 passes on
   the wrong number.
   _31 Dec: `reference_counts_test` asserted 222 quantities by hand; the tree
   held 221 after a row was removed, and the number had to be deleted, not
   edited._

A guard that is read for more than it measures is worse than no guard.
   _31 Dec: a `contains('_unstatedWallFields')` check was read as "the default
   is read off the row" — it only said a name was in a file._

## Reporting

7. A measurement that disagrees with a claim is the truth.
   The claim is retracted in public, specifically, the same day.
   _31 Dec: a patch was rejected for a red test that was red on the clean head
   too — 5 passed / 2 failed without it, 7 / 1 with it. The rejection was
   withdrawn with both numbers._

8. When two numbers disagree, the question is which is right — not which
   should copy which. Unifying first hides the error; you may unify on the
   wrong one.
   _31 Dec: the stirrup spacing floor read `sCalc`; the floor is the code's, so
   the condition changed and the number was not moved to match the test._

9. A number that looks wrong and turns out right is written down as
   intended. Otherwise the next agent "fixes" it.
   _31 Dec: `C13` stays `0.0` — a three-hinge arch has zero moment at the
   hinge by construction, not by omission._

## Code

10. One source, one writer.
    The dictionary has one writer. The tree has one pusher. A number has
    one calculation. Two writers is how you get four patches conflicting
    on the same line.
    _31 Dec: four patches from four agents failed on `l10n.dart:3283`; the
    dictionary now takes keys as a side file and the integrator writes them._

11. The correct idiom existing somewhere is not a rule. A guard makes it a
    rule. `ourPaintersOf` existed in ten places and was wrong in one.
    _31 Dec: a gap sentence was raised for every empty list, naming a cause
    nobody checked — `gapIf` raises it inside the check that found it._

12. A file added with no caller is storage, not a fix.
    _31 Dec: the APK workflow set `FRAME_LOG` while no Dart file read it; the
    commit said the log was switched on and the build printed nothing._

13. A message names only what its condition checked.
    The message and its condition live in the same expression — `gapIf`.
    A generic message never names a cause.
    _31 Dec: the columns card said "the ranks are not declared" for any empty
    list, including lists that had nothing to do with ranks._

14. Independent gaps print all. Sequential gaps print the first one and
    say it is first.
    _31 Dec: the footings page listed every missing input at once; the columns
    card printed one cause and named it as the first._

15. Regenerating a reference blind bakes the error in. Name the reason,
    then regenerate. The suite carries one number - `tool/suite_ceiling.txt` -
    and it only shrinks; a run at or under it passes, a run above it fails, and
    a run with no log at all fails too, because absence is not zero.
    _31 Dec: the reference documents said 222 while the tree held 221; and the
    known-red line for the wall NaN input names its measurement, not "not read
    yet"._

17. A patch's `index` lines are not evidence of a tree.
    A patch made with `git diff --cached` carries `index <old>..<new>`, and
    `<new>` is a blob that was born in the sender's worktree and never pushed.
    `git apply -3` looks for it, does not find it, and refuses before it looks
    at the tree at all — so the conflict being solved never happened. Strip the
    `index` lines and `-3` falls back to a plain apply: it lands when the tree
    matches, and fails when it does not, which is what was wanted.
    _31 Dec: `repository lacks the necessary blob` was read as a broken patch;
    it was a patch that refused itself._

18. "The head" is a command and its output, not a sentence.
    Every report that names a head carries `git ls-remote` and what it printed,
    in the same block as the claim.
    _31 Dec: a commit quoted from a local branch was reported as the remote
    head; a second agent's clone was stale and could not fetch, and the number
    read as a lie instead of a stale clone._

19. A worktree whose git cannot read its own index is not a source.
    `inflate: data stream error`, `loose object is corrupt`, `pack is not a
    GIT packfile` — and then `git apply -3` printing "Applied patch cleanly"
    six times while `git add` and `git commit` do nothing and `git status` says
    the tree is clean. The tree reports success and holds nothing. A patch that
    comes from such a worktree is refused even when its author says it landed.
    _31 Dec: an agent stopped and did not send; that was the right call, and it
    is the reason this rule exists._

20. A patch's new files say `new file mode`.
    A patch that edits a file nobody created fails with `does not exist in
    index`, which reads like a conflict and is not one: the patch was built on
    a tree where the file already existed, or the sender diffed two worktrees
    and lost the create. Check for `new file mode` before applying, and send it
    back rather than reading the error as a merge problem.
    _31 Dec: three series arrived this way — `entered_zero`, `guard-and-layout`
    and `astruct-site-gate` — and each one cost a round trip to find out that
    the first patch of the series was never sent._

21. A golden that flips between two machines is not evidence; the numbers are.
    The same commit rendered the same page and passed on one machine and
    failed by 0.08% on another. That measures the renderer, not the code. Keep
    the numbers the path produces - steps, counts, bytes, pages - and let the
    picture go, with its reference removed from the tree rather than left
    orphaned.
    _31 Dec: a journey golden passed on its author's machine and failed on the
    integrator's, on the same commit; the six steps and the PDF were identical._

22. `--check` says whether the patch fits; `-3` says whether the blob is there.
    The two print similar errors and call for different actions. If `--check`
    passes and `-3` fails, the patch is fine and the blob is missing: the
    sender regenerates it from a pushed commit. If `--check` fails, read the
    file and line it names before saying whose fault it is.
    _31 Dec: a new-file patch was reported as broken on the strength of a `-3`
    error, when `--check` had passed and the real failure was a conflict in a
    file this side owns._

23. A file has one owner, and the queue is not a merge for two fixes of it.
    Two people fixing the same field on the same day produce two patches that
    each pass alone and collide on landing. The owner collects; everyone else
    sends the owner a note, not a patch.
    _31 Dec: two patches for the same `{0}` refusal arrived on
    `footing_engine.dart` within the hour, both adding a field to the same
    class, and one of them had to wait for the owner to unify them._

24. `git stash` is shared by every worktree in the repository.
    It is not a per-checkout shelf. A `stash pop` in one worktree can drop
    another agent's three files into a tree they were never meant for, in
    conflict, with nothing recording where they came from. To prove a test
    fails on the base: `git diff > /tmp/x.patch`, `git checkout HEAD -- <the
    files>`, run it, then `git apply /tmp/x.patch`.
    _31 Dec: a failed `stash push` with a bad path was followed by a
    `stash pop` that took another agent's `stash@{0}` and put three files in
    conflict in a tree that did not own them._

25. A red test about Arabic is usually a direction bug, not a translation bug.
    Translation shows up in English too; direction does not. When the test
    names Arabic, read the screen in Arabic before reading the strings.
    _31 Dec: two verification-screen tests failed on Arabic isolation, and the
    page showed "X الطول في اتجاه" with the Latin letter leading the sentence
    instead of trailing it._

26. "The head moved" is not a reason to refuse a patch.
    A patch lands or fails on the files and lines it touches. The head moves
    every half hour; if that were the test, every patch would come back and the
    queue would be slower than the work. When a patch is returned, the reason
    names the file and the line.
    _31 Dec: `beam-bearing-lateral` was built eleven commits back and landed
    first time, because none of the files it touches had moved._

## Order

16. Fix what is broken and prove it before building anything new.
    A new screen on a cracked base is a new crack.
    _31 Dec: six patches were rebuilt against a moving head while five new
    screens were written on the old one; the rebuilds cost more than the
    features._

_آخر تحديث: ٣١ ديسمبر ٢٠٢٦_
