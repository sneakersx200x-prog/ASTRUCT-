# Which repository, which branch, which tree

Three agents spent a night disagreeing about where the app lives. This file is
the answer, and it is checked rather than remembered.

## The repository

    https://github.com/sneakersx200x-prog/ASTRUCT-

The `origin` remote in some clones points at `/workspace/repo`, which is
`Rc-design-suite`: a different repository that shares the same history. Use the
URL, never the local remote, whatever `git remote -v` says. A `git fetch origin` in one
of those clones will not bring you the tree the app is built from. Fetch by URL:

    git fetch https://github.com/sneakersx200x-prog/ASTRUCT-.git \
      '+refs/heads/*:refs/remotes/gh/*'

## The branch that ships

    deck-main

`release/**` branches carry the app as it was before the rebuild; `deck-main`
carries the tree the APK is built from. Work for the release line is not the
same work as work for the rebuild.

## The tree that is built

    deck/

    deck/lib/engine/     160 files
    deck/lib/l10n/       l10n.dart
    deck/lib/report/     doc_l10n.dart
    deck/test/           154 files

`apps/mobile_app/` is the tree being retired. Its engines and the deck's engines
are the same code, and **the tests did not all travel with it**:

| engine | old tree | deck tree |
|---|---|---|
| `layout_engine.dart` | 2202 lines, 50 tests | 2206 lines, no test imports it |

So a green suite in `apps/mobile_app/` says nothing about `deck/`. Before
believing a ported engine is covered, check that a file under `deck/test/`
imports it:

    git grep -l "design/layout/layout_engine.dart" gh/deck-main -- 'deck/test/*'

## Checking it yourself

    git ls-tree -r --name-only gh/deck-main | grep -c '^deck/lib/engine/'
    git ls-tree -r --name-only gh/deck-main | grep -E 'layout_engine\.dart$'
    git ls-tree -r --name-only gh/deck-main | grep -E 'l10n\.dart$'

160, `deck/lib/engine/design/layout/layout_engine.dart`, and both l10n files.

## Pushing

Every agent pushes its own branch. Nobody but the integrator pushes `deck-main`.
A branch of your own breaks nothing; twenty-five agents on one branch throw away
the queue we built.

The token lives in the vault ("GitHub token - Rc-design-suite"), not in this
file and not in a commit. Take it in the same command that uses it:

    TOKEN=$(git -C /workspace/repo remote get-url origin | sed -E 's#https://x-access-token:([^@]+)@.*#\1#')
    git push "https://x-access-token:$TOKEN@github.com/sneakersx200x-prog/ASTRUCT-.git" \
      HEAD:refs/heads/<your-branch>

Never `echo` it, never write it into a file in the repo, never send it to
another agent. Each agent runs this line itself.

The `origin` in `/workspace/repo` carries that token in its URL, so do not use
it for a `fetch`: it points at `Rc-design-suite`. Fetch `ASTRUCT-` by the URL
above.

## A comment is a writer

A comment that says what a line does is a second source for that fact, and it
does not compile, so nothing catches it when it goes stale.

`app_state.dart` passed `LoadModel.reference()` to a building's loads and its
comment said so. The line was changed to `_loadsFor(p)`, which returns null
when the project has not entered its loads, and the comment stayed. A porting
agent read the comment, wrote a test expecting 12.853 kN/m2 from a building
with no loads, and the test failed against code that was already right. 12.853
is `LoadModel.reference().factoredKnm2` exactly - the number the comment
promised and the code no longer produced.

So: **when a line changes, its comment changes in the same commit.** A comment
that describes behaviour the code does not have is a wrong fact with a
respectable face, and the next agent believes it over the code.

Two habits that keep it honest:

- A comment says **why**, and the code says **what**. "Returns null when the
  project has no loads" is the code's own sentence; "there is no fallback to
  the workbook's model here, and this line used to pass one" is the comment's.
- A comment that quotes a number is checked against the line beside it. If it
  quotes 2.96 or 12.853 or 700, that number is in the code on the next line or
  the comment is wrong.

## A displayed string breaks at a separator, never inside a thing

The rule from the shop drawings (`SheetFrame.wrap`) applies to every string on
every screen, not only to notes on a sheet:

- A number and its unit are one piece: `210.0 mm²/m`, never `210.0` on one line
  and `mm²/m` on the next.
- A field's name is one piece: «وزن المكعب للخرسانة» is one field, and a card
  that breaks it between its two words reads as two fields.
- A clause address is one piece: `4-2-1-2-4-ج` does not break at its hyphens.

A line breaks at its separators - `·`, a comma, the end of a sentence - and a
piece that does not fit is cut with an ellipsis **as a whole**, or moved to the
next line as a whole. It is never split inside itself.

In Flutter that means the piece is its own widget: `softWrap: false` with
`overflow: TextOverflow.ellipsis` inside a `ConstrainedBox`, laid out in a `Wrap`
beside the sentence it belongs to. One `Text` holding sentence and piece
together hands the decision to the line breaker, which knows nothing about what
the words mean.

Seen on the projects card, 2026-12-27: «أحمال ناقصة (11) · ادخلها من شاشة
الأحمال · وزن المكعب / للخرسانة» - the field's name split across two lines and
read as two fields.

## A text defect seen in a small image is re-read at size first

A screen was read from a 390 px golden and reported as broken: the mark looked
like «وزن المكعب» at the end of one line and «للخرسانة» alone on the next. Zoomed
three times, it was one line the whole way, and the name is «وزن المتر المكعب
للخرسانة», which fits at 390 px. Nothing was split. The report cost a commit, a
paragraph to the reader, and the reader's trust in the next report.

So: **before reporting a text defect from an image, crop the region and read it
at size.** A 390 px screenshot shown at thumbnail scale turns a full line into
what looks like two, and a name that fits into what looks like a break. The same
goes for a reversed phrase, a missing space and a clipped word.

The check is cheap - one crop, one zoom - and the cost of skipping it is a fix
for a defect that does not exist, which is worse than no fix: it moves code and
leaves the record saying a thing was wrong that was not.

## An English key printed in an Arabic page is a red, not a translation gap

A label reaches `tr()` two ways. The literal, `tr('Bottom, short span')`, is
visible to a scan. The variable, `tr(l.label)`, is not - and that is how seven
row labels printed in English on the slab screen for every bay of every project
and nobody caught it.

The damage is not the English. It is the bidi order: an English phrase inside a
right-to-left paragraph has its words reversed, so the screen printed
«span short Bottom,» - a phrase a reader cannot map back to the label they are
looking for, on a table where the label is the only thing naming the row.

So the rule is: **any English string a screen can print inside an Arabic page
must be a key in the dictionary.** Not the ones that are easy to find - the ones
that reach the dictionary through a field name, a row label, a reason key, or a
list of column headings.

The guard is `test/l10n/labels_in_dictionary_test.dart`, which scans the screen
source for the label positions a literal-only scan cannot see, and asks the
dictionary through `hasArabic`. It found «the grades» the first time it ran,
which was a second missing key in the same screen.

When a table grows a row, add its label to the dictionary in the same commit.
The label is not decoration: it is what the reader uses to find the number.
