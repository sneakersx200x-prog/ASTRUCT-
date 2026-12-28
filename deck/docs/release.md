# Releasing the deck

One command builds the APK and signs it with the release key:

```sh
sh deck/tool/release.sh
```

It reads the version from `deck/pubspec.yaml`, builds arm64 only, signs with the
key in the four secrets below, and reads the signature back off the file it just
produced. A green run prints the certificate it signed with and the SHA-256 of
the APK. A red one names the thing that is wrong before it spends six minutes
building.

The same file is what CI runs: `.github/workflows/deck-apk.yml` calls it, and so
does anyone signing a build on their own machine. There is no second copy of the
signing steps to drift from this one.

## The four secrets

They are repository secrets on `sneakersx200x-prog/ASTRUCT-`, added under
**Settings → Secrets and variables → Actions → New repository secret**. The
names are not free choices: `deck/tool/release.sh` reads them by these names.

| Secret | What it holds |
| --- | --- |
| `RELEASE_KEYSTORE` | the base64 of the `.jks` file itself — not a path to it, not the password |
| `RELEASE_KEYSTORE_PASSWORD` | the keystore's store password |
| `RELEASE_KEYSTORE_ALIAS` | the alias of the one key inside it: `astruct` |
| `RELEASE_KEY_PASSWORD` | that key's own password. It is a separate secret because a keystore can hold a key under a different password from the file's, and that difference only shows up at signing time |

The keystore is never a file in this repository. In CI it arrives base64, is
decoded into a temporary directory for one job, and is deleted by an `always()`
step; locally the script removes its own copy and `android/key.properties` on
every exit, including an interrupted one.

`RELEASE_KEYSTORE_FILE` is accepted instead of `RELEASE_KEYSTORE` for a local
run: it is a path to a keystore already on the machine, and it is not a secret.

## What happens when one is missing

Every check runs before anything is built, and each one names what is wrong:

| What is wrong | Exit | What it says |
| --- | --- | --- |
| any of the four is empty | 3 | `refusing to build, these are not set: RELEASE_KEY_PASSWORD` — all the missing ones, in one line |
| `RELEASE_KEYSTORE` is a path, or not base64 | 3 | `RELEASE_KEYSTORE is not valid base64 …; it must be the .jks itself, not a path` |
| the store password does not open the file | 4 | `RELEASE_KEYSTORE_PASSWORD does not open the keystore: …` |
| the alias is not in the keystore | 4 | `the keystore has no alias 'release'; the aliases it holds are: astruct` |
| the key password does not open the key | 4 | `RELEASE_KEY_PASSWORD does not open the key under alias 'astruct'` |
| the certificate is not the app's identity | 5 | both fingerprints, and why it matters |
| the pubspec and `lib/app_version.dart` disagree | 6 | both versions, and which file is the one to bump |
| the file came out unsigned, or the wrong version | 7 | what came out and what was asked for |

In CI, a missing `RELEASE_KEYSTORE` or `RELEASE_KEYSTORE_PASSWORD` is not a red
build by itself: the APK is built unsigned, uploaded, and the run is red on
`deck-main` only, because that branch's artifact is the one the phones install.
The other two are named and stop the run when the first two are present.

## The certificate is the app's identity

An Android app is updated by the key that signed it. A file signed with another
key is not a newer version of this app, it is a different app with the same
name, and the installer refuses it on the phone with `app not installed` — with
no log and nothing on screen that says why.

The certificate is written in one place, `deck/lib/release_identity.dart`, which
is also the line the app checks its own signature against at launch.
`deck/tool/release.sh` reads the expected certificate from that file, and
`test/release_identity_test.dart` fails if the script or the workflow starts
carrying a copy of the fingerprint.

Changing that line is not a version bump. It means every install that already
exists has to be removed and installed again by hand, and the update check will
never reach those phones.

## The version is written once

`deck/pubspec.yaml` is the only place a release's version is set:

```yaml
version: 1.0.0+47      # versionName + versionCode
```

The script reads it, refuses a version with no `+build`, and passes both halves
into the build as `--dart-define=ASTRUCT_VERSION` and
`--dart-define=ASTRUCT_BUILD`. `lib/app_version.dart` reads those, so the number
the app shows on the home screen is the number this build was given, not a copy
someone remembered to edit. Its fallbacks (used by a test or a debug run that
carries no define) are checked against the pubspec by
`test/version_guard_test.dart`.

After the build, the script reads the version back out of the APK with `aapt2`
and fails if it is not the version it was told to build.

A build number that has already been published is not a new release: the publish
step replaces that tag's asset, and the app's update check compares build
numbers, so a phone already running that build is not offered it again. Bump the
pubspec when the file has to reach a phone that already has the previous one.

## The other modes

```sh
sh deck/tool/release.sh --check           # the secrets, the key, the certificate, the version
sh deck/tool/release.sh --sign-only X.apk # sign an APK built elsewhere, then verify it
sh deck/tool/release.sh --verify-only X.apk # the signature of a file, against the app's identity
sh deck/tool/release.sh --unsigned        # build with no key; never published
```

`--check` is the one to run when a secret was just changed or a new machine was
set up: it answers "would a release build work" in about a second.

`--sign-only` is for an artifact that came from CI or from someone else's
machine, when the key is here and the build was not. It zipaligns, signs with
`apksigner` (the passwords reach it through the environment, never the command
line), and verifies the result against `release_identity.dart`.

`--verify-only` needs no secret at all: it answers "is this file signed by the
key the app expects" for any APK, which is the question to ask of a file that
was downloaded rather than built.

## What CI does

`.github/workflows/deck-apk.yml`, on a push to `deck-main` or by hand:

1. the index guard, the version from the pubspec, analyze, `flutter test`;
2. "is there a key in this repository" — the only secret question the workflow
   itself asks;
3. `deck/tool/release.sh` (or `--unsigned` when there is no key);
4. the artifact is uploaded either way, so a failed check still leaves a file to
   look at;
5. the file's version and ABI are read back, and `--verify-only` confirms the
   signature;
6. on `deck-main` with the key, the release `deck-<version>-<build>` is created
   or its asset replaced.

Signing key handling, the alias, the two passwords and the certificate check all
live in the script, so a run on a laptop and a run on a runner cannot disagree
about them.
