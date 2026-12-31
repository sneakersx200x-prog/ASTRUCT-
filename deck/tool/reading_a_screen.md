# Reading a screen

Rules earned by getting them wrong. Each one is here because it cost a false
report that somebody had to correct out loud.

## 1. A picture at 360 is evidence of shape, not of text

Reading text out of a phone-sized screenshot produced four false findings in one
day:

| read as | actually | why |
| --- | --- | --- |
| «المشروع ليس من غير شبكة» | «المشروع **لسه** من غير شبكة» | two letters at 12 px |
| «السلام» | «السلالم» | the lam-alef ligature closes up |
| «X الطول في اتجاه» | «الطول في اتجاه **X**» | read left to right in an RTL line |
| «f_y ناقص:» as a refusal in a value slot | a list of missing keys with its reason | the row is a summary, not a field |

So: **zoom the pixels first, or read the string from the dictionary**. A
screenshot that has not been zoomed is not evidence about words.

## 2. Then start at the right

Arabic runs right to left, so the first word of a line is the rightmost thing on
it. Reading the crop left to right is how a correct label gets reported as
broken. Zoom, then start at the right edge.

## 3. A number is not a picture, and a picture is not a number

A golden compared byte for byte measures whether two machines rasterise alike.
The journey screenshot differed by 0.08 % / 3855 px between two boxes on the
same commit. A path is proven by what the run prints - steps, values, sizes,
bytes - and a picture is proven by a person looking at it.

## 4. A guard that has never failed has an unknown shape

`expect(noisy, isEmpty)` after a loop that collects what a page threw is a guard.
`log('exception: ${t.takeException()}')` is a log. The first fails; the second
prints and the file stays green.

## 5. A string in a branch that does not run is not a string

The sentence naming the missing design load existed for months inside the
results card - and that card is not built when the design cannot run, which is
the only state the sentence is for. `grep` finds it and it looks shipped. The
guard is running the state, not searching the source.

## 6. `git stash` is shared between worktrees

`git stash push` from one worktree can fail on a bad pathspec, and the next
`git stash pop` then takes **another agent's** entry and merges it into your
tree. To measure the base of a change, do not stash:

    git diff > /tmp/mine.patch
    git checkout HEAD -- <files>
    ... measure ...
    git apply /tmp/mine.patch

## 7. A picture is not evidence until its fonts are loaded

A harness without the icon font draws a square where every icon goes, and one
without the Arabic font draws boxes where the letters go. Both pictures look
ordinary. A square where a chevron belongs was reported as a checkbox on a row,
and boxes were reported as broken Arabic; both were the harness, not the page.

Load the faces before the first shot, and let the shot refuse rather than lie:
`test/support/shot_fonts.dart`.
