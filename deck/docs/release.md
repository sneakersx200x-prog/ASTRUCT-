# Releasing the deck

The release is built here and signed here. The key is not in the repository.
GitHub has no key either, so its APK workflow stops before it builds anything:
four secrets, all four or none, and the run fails naming the ones it is missing.
An unsigned APK is not a smaller release — it installs over nothing, and a run
that produced one and went green said the build worked when the file that
reaches a phone did not exist. The steps below are the whole release.

```sh
# 1. the keystore, out of the private File, into a directory only you can read
mkdir -p ~/.signing && chmod 700 ~/.signing
base64 -d keystore.b64 > ~/.signing/astruct-release.jks
chmod 600 ~/.signing/astruct-release.jks

# 2. an APK built from the green commit (CI artifact, or a local build)
# 3. sign it and read the signature back
RELEASE_KEYSTORE_FILE=~/.signing/astruct-release.jks \
RELEASE_KEYSTORE_PASSWORD=… RELEASE_KEYSTORE_ALIAS=astruct RELEASE_KEY_PASSWORD=… \
sh deck/tool/release.sh --sign-only app-release.apk

# 4. publish the file it printed
gh release create v1.0.0-48 ASTRUCT-v1.0.0-48-signed.apk \
  --title "ASTRUCT v1.0.0-48" --notes "Signed with the release key."
```

`--sign-only` prints the certificate it signed with. It must be
`7E:F6:F8:5B:…:11:3E`; if it is anything else the script stops, because a file
signed with another key is a different app with the same name and the phone
refuses it with `app not installed`.

The keystore is one file, 2229 bytes, alias `astruct`. Its only durable copy is
the private File in Instinct — that File expires on **4 January 2027**, and
after that this identity cannot sign anything again. Keep a copy somewhere that
outlives it.

On this keystore the key's password is the same as the store password; the
script still asks for both, because a keystore can hold a key under its own
password and that difference only appears at signing time.

## The script

`deck/tool/release.sh` is the one release path. The workflow calls it too, so a
run on a laptop and a run on a runner cannot disagree about the alias, the
password or the certificate.

```sh
sh deck/tool/release.sh                  # build here and sign (needs the Android SDK)
sh deck/tool/release.sh --check          # the key, the alias, the certificate, the version
sh deck/tool/release.sh --sign-only X.apk # sign a file built elsewhere, then verify it
sh deck/tool/release.sh --verify-only X.apk # the signature of a file, against the app's identity
sh deck/tool/release.sh --unsigned       # build with no key
```

`--check` answers "would a release work" in about a second, and it is what to run
after a key was copied to a new machine.

`--verify-only` needs no secret at all: it answers "is this file signed by the
key the app expects" for any APK, which is the question to ask of a file that was
downloaded rather than built.

## Where the key comes from

| Variable | What it holds |
| --- | --- |
| `RELEASE_KEYSTORE_FILE` | the path to the `.jks` on this machine — the normal way here |
| `RELEASE_KEYSTORE` | the base64 of the `.jks` itself, instead of a path |
| `RELEASE_KEYSTORE_PASSWORD` | the store password |
| `RELEASE_KEYSTORE_ALIAS` | the alias of the one key inside it: `astruct` |
| `RELEASE_KEY_PASSWORD` | that key's own password |

The keystore is never a file in this repository: a key anyone can download is a
key anyone can sign a fake update with. The script decodes its copy into a
temporary directory, removes it and `android/key.properties` on every exit, and
the workflow deletes its own copy in an `always()` step.

## What happens when something is wrong

Every check runs before anything is built, and each one names what is wrong.

| What is wrong | Exit | What it says |
| --- | --- | --- |
| a variable is empty | 3 | `refusing to build, these are not set: RELEASE_KEY_PASSWORD` — all the missing ones, in one line |
| `RELEASE_KEYSTORE` is a path, or not base64 | 3 | `RELEASE_KEYSTORE is not valid base64 …; it must be the .jks itself, not a path` |
| the store password does not open the file | 4 | `RELEASE_KEYSTORE_PASSWORD does not open the keystore: …` |
| the alias is not in the keystore | 4 | `the keystore has no alias 'release'; the aliases it holds are: astruct` |
| the key password does not open the key | 4 | `RELEASE_KEY_PASSWORD does not open the key under alias 'astruct'` |
| the certificate is not the app's identity | 5 | both fingerprints, and why it matters |
| the pubspec and `lib/app_version.dart` disagree | 6 | both versions, and which file is the one to bump |
| the file came out unsigned, or the wrong version | 7 | what came out and what was asked for |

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
version: 1.0.0+48      # versionName + versionCode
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

A build number that has already been published is not a new release: the release
of that tag would have its asset replaced, and the app's update check compares
build numbers, so a phone already running that build is not offered it again.
Bump the pubspec when the file has to reach a phone that already has the
previous one.

## GitHub as the second path

`.github/workflows/deck-apk.yml`, on a push to `deck-main` or by hand: the index
guard, analyze, `flutter test`, then `deck/tool/release.sh`. It needs all four
secrets; with any one missing the run stops at the key step, names what is
missing, and builds nothing. The tests have already run by then, so the count is
in the log whether the key is there or not. Nothing is uploaded before the
signature is read back, and nothing is published without it.

If the four variables above are ever added as repository secrets
(`RELEASE_KEYSTORE`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEYSTORE_ALIAS`,
`RELEASE_KEY_PASSWORD`, under Settings → Secrets and variables → Actions), the
same workflow signs and publishes on its own, and the local steps become
optional. That path is not in use: the release is the local one.
