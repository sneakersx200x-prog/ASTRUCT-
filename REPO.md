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
