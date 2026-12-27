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
