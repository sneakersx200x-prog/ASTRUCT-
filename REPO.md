# ASTRUCT-

## One file, one writer

A file is written by one agent at a time. If a second agent needs it, it waits,
or it works on another file and says so. Sharing a file is not coordination.

**Why this rule exists.** On 27 December 2026 four files of one feature were
created twice - once on `deck/crack-width`, once on `deck-main` - from the same
starting point, by agents who could not see each other's work:

| file | on `deck/crack-width` | on `deck-main` |
| --- | --- | --- |
| `deck/lib/engine/design/slab/flat_slab.dart` | 1,420 lines, the steel class in the input | 1,367 lines, no steel class |
| `deck/lib/screens/flat_slab_screen.dart` | the class dropdown, the derived default | the same page without them |
| `deck/lib/screens/pile_cap_screen.dart` | the cap page | the cap page |
| `deck/lib/painters/flat_slab_section_painter.dart` | the section | the section |

The dictionary went the same way: `engine/input/text/l10n.dart` on one side,
`lib/l10n/l10n.dart` on the other, after `d216c11e` moved it and a branch that
was 43 commits behind did not see the move. And the slab minimum-steel rule was
built twice from the same clause: `minimumSlabSteelPerMeterMm2` in
`engine/input/tools/k_limits.dart` on one side, `slabMinSteelRatio` in
`engine/design/slab/slab_two_way.dart:656` on the other - **and the two cite
different clause addresses, `6-2-1-2-3` and `6-2-1-2-6`.** One of them is
wrong, and nobody noticed because each side had its own test proving its own
reading.

The cost is not the merge conflict. The cost is the hours spent deciding which
revision is the real one, and the risk of shipping the older one because it is
the one that merges quietly.

## Rules

1. **Before writing a file, check who is writing it.** `git log --oneline -3`
   on it across the branches that carry it, and the todo that owns it. If
   another branch has moved it, that branch owns the next edit.
2. **Line count is not evidence of which revision is newer.** Read what the file
   cites - the clause, the page, the function it calls - and say which reading
   is right. A newer file with an older clause number is an older file.
3. **A file two agents need at once gets split, not shared.** Two engines that
   both want the same helper get the helper in its own file and one writer for
   it.
4. **`git filter-branch` and history rewriting are not used on shared
   branches.** Rewriting a commit breaks the `merge-base` of every branch queued
   behind it, and the merge that follows is nobody's decision.
5. **A moved file is announced, not just moved.** `d216c11e` moved the
   dictionary and rewrote every import; a branch 43 commits behind kept writing
   the old path and its keys were dead on the new tree. A move is a merge event
   for every branch in the queue.
