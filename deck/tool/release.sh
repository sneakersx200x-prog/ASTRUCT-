#!/bin/sh
# One release: the APK the phones install, built and signed by one command.
#
# Why one file. The workflow used to carry this logic inline, and a second copy
# of a signing path is a second place for the alias, the key password or the
# certificate check to be right in one copy and wrong in the other. The workflow
# now calls this script, and a machine without CI calls the same script.
#
# The four secrets, named exactly as the repository secrets are:
#
#   RELEASE_KEYSTORE           base64 of the .jks itself, not a path to one
#   RELEASE_KEYSTORE_PASSWORD  the store password
#   RELEASE_KEYSTORE_ALIAS     the alias of the one key inside it (astruct)
#   RELEASE_KEY_PASSWORD       the password of that key
#
# A missing one is named before anything is built. The failure this replaces is
# the expensive one: six minutes of build, then "Cannot recover key" or
# "app not installed" on the phone, neither of which names the secret.
#
#   deck/tool/release.sh                 build the deck and sign it
#   deck/tool/release.sh --check         the four secrets and the key, nothing built
#   deck/tool/release.sh --sign-only F   sign an APK built elsewhere, then verify
#   deck/tool/release.sh --verify-only F the signature of an APK, against the app's own identity
#   deck/tool/release.sh --unsigned      build with no key (never published)
#
# Exit codes: 2 bad usage, 3 a missing or unreadable secret, 4 a key that does
# not open, 5 a certificate that is not the release certificate, 6 a version the
# pubspec and the app disagree about, 7 a file that came out unsigned.
set -eu

MODE=build
IN_APK=""
case "${1:-}" in
  "") ;;
  --check) MODE=check ;;
  --unsigned) MODE=unsigned ;;
  --sign-only|--verify-only)
    [ $# -ge 2 ] || { echo "release: $1 needs the path of an APK" >&2; exit 2; }
    [ -f "$2" ] || { echo "release: no such file: $2" >&2; exit 2; }
    if [ "$1" = "--sign-only" ]; then MODE=sign; else MODE=verify; fi
    IN_APK="$2"
    ;;
  *) echo "release: unknown argument '$1' (try --check, --sign-only FILE, --verify-only FILE, --unsigned)" >&2; exit 2 ;;
esac

REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || true)
if [ -z "$REPO_ROOT" ] || [ ! -d "$REPO_ROOT/deck" ]; then
  echo "release: run this from inside the repository (no deck/ above $PWD)" >&2
  exit 2
fi
DECK="$REPO_ROOT/deck"
IDENTITY="$DECK/lib/release_identity.dart"
APP_VERSION_FILE="$DECK/lib/app_version.dart"
PUBSPEC="$DECK/pubspec.yaml"

TMP=$(mktemp -d)
cleanup() {
  rm -rf "$TMP"
  # key.properties is a plaintext key password on disk. It lives for the length
  # of this run and not one second longer, including when the run is interrupted.
  rm -f "$DECK/android/key.properties"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

say() { printf '%s\n' "$*"; }
fail() { printf 'release: %s\n' "$*" >&2; exit "${2:-1}"; }

find_tool() {
  # $1 is the tool's name inside build-tools; the newest build-tools wins, the
  # same way the workflow picks it. Empty output when there is no SDK here.
  if [ -n "${ANDROID_HOME:-}${ANDROID_SDK_ROOT:-}" ]; then
    for root in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}"; do
      [ -n "$root" ] || continue
      # Two layouts: an SDK keeps the tools under build-tools/<version>/, and
      # the standalone build-tools zip unpacks them under <api level>/.
      for f in "$root"/build-tools/*/"$1" "$root"/*/"$1"; do
        [ -x "$f" ] && printf '%s\n' "$f"
      done
    done | sort -V | tail -1
  fi
}

APKSIGNER_BIN="${APKSIGNER:-$(find_tool apksigner)}"
[ -n "$APKSIGNER_BIN" ] || APKSIGNER_BIN=$(command -v apksigner 2>/dev/null || true)

# --- the certificate, from the one line the app checks itself against --------

# Not repeated here as a second constant: deck/lib/release_identity.dart is the
# identity the app verifies its own signature against at launch, so a copy of
# the fingerprint in a build script is a copy that can disagree with the file on
# the phone and say nothing.
EXPECTED=$(sed -n '/kReleaseCertSha256/,/;/p' "$IDENTITY" | tr -d '\n' | tr -d ' ' \
             | sed "s/.*kReleaseCertSha256=//; s/;.*//; s/'//g" | tr 'a-f' 'A-F')
[ -n "$EXPECTED" ] || fail "could not read kReleaseCertSha256 from deck/lib/release_identity.dart" 5

verify_signed() {
  # $1 is the APK. Prints the certificate and refuses anything but the release
  # certificate, because that is the only thing that makes the file installable
  # over the app already on the phone.
  [ -n "$APKSIGNER_BIN" ] || fail "no apksigner: set APKSIGNER to it, or ANDROID_HOME to an SDK with build-tools" 4
  _apk="$1"
  if ! "$APKSIGNER_BIN" verify --print-certs "$_apk" > "$TMP/certs.txt" 2>&1; then
    say "$(cat "$TMP/certs.txt")"
    fail "the APK is not signed" 7
  fi
  _got=$(sed -n 's/^Signer #1 certificate SHA-256 digest: *//p' "$TMP/certs.txt" | head -1 \
           | tr 'a-f' 'A-F' | sed 's/../&:/g; s/:$//')
  say "Signer #1 certificate SHA-256: $_got"
  [ "$_got" = "$EXPECTED" ] || fail "the APK is signed, but by $_got and not by the release certificate $EXPECTED" 5
}

if [ "$MODE" = "verify" ]; then
  verify_signed "$IN_APK"
  say "release: $IN_APK is signed by the release certificate"
  exit 0
fi

# --- the version, from the pubspec, which is the only place it is written ----

V=$(sed -n 's/^version: *//p' "$PUBSPEC" | head -1 | tr -d '[:space:]')
case "$V" in
  *+*) ;;
  *) fail "deck/pubspec.yaml version '$V' carries no '+build'; the update check compares build numbers and cannot work without one" 6 ;;
esac
NAME=${V%%+*}
NUM=${V##*+}
case "$NAME" in ''|*[!0-9.]*) fail "deck/pubspec.yaml version name '$NAME' is not dotted numbers" 6 ;; esac
case "$NUM" in ''|*[!0-9]*) fail "deck/pubspec.yaml build number '$NUM' is not a number" 6 ;; esac

# The app reads its own version from these two constants. They carry the
# pubspec's value as a fallback and are overwritten at build time with
# --dart-define, so the number inside the APK is the number this run built, not
# a copy someone remembered to edit.
# The two constants are read from the file with its newlines folded, so the
# parser does not care how the formatter wrapped them.
DART_FLAT=$(tr '\n' ' ' < "$APP_VERSION_FILE")
DART_NAME=$(printf '%s\n' "$DART_FLAT" | sed -n "s/.*String\.fromEnvironment( *'ASTRUCT_VERSION', *defaultValue: *'\([^']*\)'[,) ].*/\1/p")
DART_BUILD=$(printf '%s\n' "$DART_FLAT" | sed -n "s/.*int\.fromEnvironment( *'ASTRUCT_BUILD', *defaultValue: *\([0-9][0-9]*\)[,) ].*/\1/p")
[ -n "$DART_NAME" ] || fail "could not read kAppVersion from lib/app_version.dart; the build would not know what version it is" 6
[ -n "$DART_BUILD" ] || fail "could not read kAppBuild from lib/app_version.dart" 6
if [ "$DART_NAME" != "$NAME" ] || [ "$DART_BUILD" != "$NUM" ]; then
  fail "deck/pubspec.yaml says $NAME+$NUM and lib/app_version.dart falls back to $DART_NAME+$DART_BUILD. Bump the pubspec (that is the one place a release is set) and run test/version_guard_test.dart, which is what catches this drift" 6
fi
say "version: $NAME build $NUM (from deck/pubspec.yaml)"

if [ "$MODE" = "unsigned" ]; then
  say "release: building UNSIGNED on purpose - the file cannot install over the app on the phone and is never published"
  cd "$DECK"
  flutter build apk --release --target-platform android-arm64 \
    --build-name "$NAME" --build-number "$NUM" \
    --dart-define=ASTRUCT_VERSION="$NAME" --dart-define=ASTRUCT_BUILD="$NUM"
  say "release: unsigned APK at $DECK/build/app/outputs/flutter-apk/app-release.apk"
  exit 0
fi

# --- the four secrets, all of them named at once -----------------------------

MISSING=""
[ -n "${RELEASE_KEYSTORE:-}" ] || [ -n "${RELEASE_KEYSTORE_FILE:-}" ] || MISSING="$MISSING RELEASE_KEYSTORE"
[ -n "${RELEASE_KEYSTORE_PASSWORD:-}" ] || MISSING="$MISSING RELEASE_KEYSTORE_PASSWORD"
[ -n "${RELEASE_KEYSTORE_ALIAS:-}" ] || MISSING="$MISSING RELEASE_KEYSTORE_ALIAS"
[ -n "${RELEASE_KEY_PASSWORD:-}" ] || MISSING="$MISSING RELEASE_KEY_PASSWORD"
if [ -n "$MISSING" ]; then
  printf 'release: refusing to build, these are not set:%s\n' "$MISSING" >&2
  say "release: they are the repository secrets of the same names (Settings, Secrets and variables, Actions); deck/docs/release.md lists what each one holds."
  say "release: RELEASE_KEYSTORE is the base64 of the .jks itself. RELEASE_KEYSTORE_FILE is accepted instead, as a path to a keystore already on this machine."
  exit 3
fi

if [ -n "${RELEASE_KEYSTORE_FILE:-}" ]; then
  KS="$RELEASE_KEYSTORE_FILE"
  [ -f "$KS" ] || fail "RELEASE_KEYSTORE_FILE points at $KS, which is not a file" 3
else
  KS="$TMP/release-keystore.jks"
  printf '%s' "$RELEASE_KEYSTORE" | base64 -d > "$KS" 2>"$TMP/b64.err" \
    || fail "RELEASE_KEYSTORE is not valid base64 ($(head -1 "$TMP/b64.err")); it must be the .jks itself, not a path" 3
fi
chmod 600 "$KS" 2>/dev/null || true
[ -s "$KS" ] || fail "the keystore is empty - RELEASE_KEYSTORE must be the base64 of the .jks, not a path" 3

# --- the key: the right alias, the right passwords, the right certificate ----

if ! keytool -list -keystore "$KS" -storepass "$RELEASE_KEYSTORE_PASSWORD" > "$TMP/aliases.txt" 2> "$TMP/store.err"; then
  fail "RELEASE_KEYSTORE_PASSWORD does not open the keystore: $(head -1 "$TMP/store.err")" 4
fi
grep -q "^${RELEASE_KEYSTORE_ALIAS}," "$TMP/aliases.txt" || fail "the keystore has no alias '${RELEASE_KEYSTORE_ALIAS}'; the aliases it holds are: $(sed -n 's/^\([^,]*\),.*/\1/p' "$TMP/aliases.txt" | tr '\n' ' ')" 4

# The store password opening the file says nothing about the key inside it: a
# keystore can hold a key under a different password, and that difference shows
# up only at signing time, as "Cannot recover key" after the build.
if ! keytool -certreq -alias "$RELEASE_KEYSTORE_ALIAS" -keystore "$KS" \
        -storepass "$RELEASE_KEYSTORE_PASSWORD" -keypass "$RELEASE_KEY_PASSWORD" \
        > /dev/null 2> "$TMP/key.err"; then
  fail "RELEASE_KEY_PASSWORD does not open the key under alias '${RELEASE_KEYSTORE_ALIAS}' (keytool said: $(tr '\n' ' ' < "$TMP/key.err" | cut -c1-160)). The store password opened the keystore, so the file is the right one and this is the key's own password: if the two were made the same, they still have to be given separately here" 4
fi

CERT=$(keytool -list -v -alias "$RELEASE_KEYSTORE_ALIAS" -keystore "$KS" \
          -storepass "$RELEASE_KEYSTORE_PASSWORD" 2>/dev/null \
        | sed -n 's/^[[:space:]]*SHA256: *//p' | head -1 | tr 'a-f' 'A-F')
[ -n "$CERT" ] || fail "could not read the certificate of alias '${RELEASE_KEYSTORE_ALIAS}'" 4
say "certificate of alias $RELEASE_KEYSTORE_ALIAS: $CERT"
if [ "$CERT" != "$EXPECTED" ]; then
  fail "the certificate under alias '$RELEASE_KEYSTORE_ALIAS' is $CERT, and deck/lib/release_identity.dart says $EXPECTED. A file signed with another key is not a newer version of this app, it is a different app with the same name, and the installer refuses it on the phone with 'app not installed'" 5
fi

# --- sign a file that was built elsewhere ------------------------------------

if [ "$MODE" = "sign" ]; then
  OUT="${IN_APK%.apk}-signed.apk"
  ZIPALIGN_BIN="${ZIPALIGN:-$(find_tool zipalign)}"
  if [ -n "$ZIPALIGN_BIN" ]; then
    "$ZIPALIGN_BIN" -f -p 4 "$IN_APK" "$TMP/aligned.apk" || fail "zipalign failed on $IN_APK" 7
    TO_SIGN="$TMP/aligned.apk"
  else
    say "release: no zipalign found; signing $IN_APK as it is"
    TO_SIGN="$IN_APK"
  fi
  [ -n "$APKSIGNER_BIN" ] || fail "no apksigner: set APKSIGNER to it, or ANDROID_HOME to an SDK with build-tools" 4
  # The passwords reach apksigner through the environment, not the command line:
  # a password in argv is readable by every process on the machine.
  "$APKSIGNER_BIN" sign \
    --ks "$KS" --ks-key-alias "$RELEASE_KEYSTORE_ALIAS" \
    --ks-pass env:RELEASE_KEYSTORE_PASSWORD \
    --key-pass env:RELEASE_KEY_PASSWORD \
    --out "$OUT" "$TO_SIGN" || fail "apksigner sign failed" 7
  verify_signed "$OUT"
  say "signed: $OUT ($(wc -c < "$OUT") bytes)"
  exit 0
fi

# --- the build ---------------------------------------------------------------

cat > "$DECK/android/key.properties" <<EOF
storeFile=$KS
storePassword=$RELEASE_KEYSTORE_PASSWORD
keyAlias=$RELEASE_KEYSTORE_ALIAS
keyPassword=$RELEASE_KEY_PASSWORD
EOF
chmod 600 "$DECK/android/key.properties"

if [ "$MODE" = "check" ]; then
  say "release: --check passed. The key, the alias, the certificate and the version agree; nothing was built."
  exit 0
fi

cd "$DECK"
say "release: building $NAME+$NUM, arm64 only"
# Three attempts, because a runner that drops a dependency fetch is not a defect
# in this tree; everything after the build runs once, so a signature that is
# wrong is reported instead of retried.
attempt=0
until flutter build apk --release --target-platform android-arm64 \
        --build-name "$NAME" --build-number "$NUM" \
        --dart-define=ASTRUCT_VERSION="$NAME" --dart-define=ASTRUCT_BUILD="$NUM"; do
  attempt=$((attempt + 1))
  [ "$attempt" -lt 3 ] || fail "the APK build failed $attempt times" 7
  say "release: the build failed (attempt $attempt of 3); retrying in $((attempt * 45))s"
  sleep $((attempt * 45))
done

APK="$DECK/build/app/outputs/flutter-apk/app-release.apk"
[ -f "$APK" ] || fail "the build finished and there is no APK at $APK" 7
rm -f "$DECK/android/key.properties"

verify_signed "$APK"

AAPT2=$(find_tool aapt2)
if [ -n "$AAPT2" ]; then
  "$AAPT2" dump badging "$APK" > "$TMP/badging.txt" 2>/dev/null || true
  CODE=$(sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" "$TMP/badging.txt" | head -1)
  VNAME=$(sed -n "s/.*versionName='\([^']*\)'.*/\1/p" "$TMP/badging.txt" | head -1)
  [ "$CODE" = "$NUM" ] || fail "the APK's versionCode is '$CODE' and the pubspec asks for $NUM" 7
  [ "$VNAME" = "$NAME" ] || fail "the APK's versionName is '$VNAME' and the pubspec asks for $NAME" 7
  say "badging: versionName=$VNAME versionCode=$CODE"
else
  say "release: no aapt2 found, so the version inside the file was not read back (the build flags carried $NAME+$NUM)"
fi

say "release: $APK"
say "release: $(wc -c < "$APK") bytes, sha256 $(sha256sum "$APK" | cut -d' ' -f1)"
