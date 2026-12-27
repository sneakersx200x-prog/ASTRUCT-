# ASTRUCT

Clean rebuild of the RC design suite: the engines, the exports and the
dictionary, on the ASTRUCT design deck.

## What is here

- `deck/lib/engine` — the design engines, the clause tables, the dictionary and
  the verdict shapes. This is the only copy: the carried-over tree that the
  engines were ported out of (`apps/mobile_app`) was deleted once nothing under
  `deck/` imported it, because two copies of a design engine with nothing
  comparing them is how a correct number on one screen and a wrong one on
  another ships.
- `deck/lib` — the interface, rebuilt on the ASTRUCT design deck.
- `packages/` — the workspace the app already declared: engineering_core,
  engineering_units and validation carry code; the rest are placeholders.

## What the carry-over actually cost

The engines do not stand alone. Taking the 20 design engines, the PDF/DXF
exporters and the dictionary pulled 372 of the previous tree's 429 library
files: the engines import project models, stores and screens, and those import
more. `flutter analyze` reports 0 errors on what is here.

## Gate

`.github/workflows/analyze.yml` runs `flutter pub get` and
`flutter analyze --no-fatal-infos`, then fails if any `error •` line appears.

## Releasing an APK

The APK is signed with the release key, and its certificate is the app's
identity: a file signed with another key is a different app with the same name,
and Android refuses to install it over the one already on the phone. So the
build reads the certificate of the alias, compares it with
`AC:FA:E4:8B:34:39:AF:6A:19:5A:55:29:48:54:45:01:DB:4D:36:98:95:CD:B1:39:ED:A6:67:23:EE:B9:A7:11`,
and stops if they differ.

The key is never a file in this repository. It reaches the build as two
repository secrets, and a run without them fails on purpose rather than
producing an unsigned file that looks like a build.

Two steps, once, by whoever owns the repository:

1. **Settings → Secrets and variables → Actions → New repository secret**
   - Name `RELEASE_KEYSTORE`, value = the `.jks` file encoded as base64
     (`base64 -w0 astruct-release.jks`), one line, no quotes.
   - Name `RELEASE_KEYSTORE_PASSWORD`, value = the keystore password.
2. Nothing else. `Deck APK` then builds, checks the certificate, signs, and
   publishes the release the app's update check reads.

To check the key before trusting it, without installing anything:

    keytool -list -v -keystore astruct-release.jks -alias astruct | grep SHA256

The line it prints must be the fingerprint above.
