#!/usr/bin/env bash
# Is this the file the phone will install, or a file that looks like it?
#
# Build 59 and build 60 were both sent as "ready" and both refused to install.
# The check that passed them was `unzip -l app.apk | grep -c META-INF`, which
# counted 32 entries - androidx.*.version, kotlinx_*.version,
# app-metadata.properties. Library metadata, not certificates. The count was 32
# on the signed file too, so the number could not tell the two apart.
#
# What can: the signature block, and the certificate inside it. This script
# asks the file, with the same tool Android asks it with.
#
#   deck/tool/apk_is_signed.sh app.apk
#   -> exit 0 and "signed by 29a3326e..." , or exit 1 and the reason.
#
# The expected certificate is the release key the app on his phone is signed
# with. A file signed by any other key does not install over it: it asks the
# user to remove the app first, which loses his projects. So the fingerprint is
# checked, not just the presence of a signature.
set -euo pipefail

APK="${1:?usage: apk_is_signed.sh app.apk [expected-sha256-prefix]}"
EXPECTED="${2:-29a3326e}"

[ -f "$APK" ] || { echo "no such file: $APK" >&2; exit 1; }

APKSIGNER="${APKSIGNER:-}"
if [ -z "$APKSIGNER" ]; then
  if command -v apksigner >/dev/null 2>&1; then
    APKSIGNER=$(command -v apksigner)
  elif [ -n "${ANDROID_HOME:-}" ]; then
    APKSIGNER=$(ls -d "$ANDROID_HOME"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -1 || true)
  fi
fi

if [ -n "$APKSIGNER" ] && [ -x "$APKSIGNER" ]; then
  CERTS=$("$APKSIGNER" verify --verbose --print-certs "$APK" 2>&1) || {
    echo "not signed: apksigner verify refused $APK" >&2
    echo "$CERTS" >&2
    exit 1
  }
  FP=$(printf '%s\n' "$CERTS" | sed -n 's/^Signer #1 certificate SHA-256 digest: //p' | head -1)
  V=$(printf '%s\n' "$CERTS" | sed -n 's/^Verified using v\([0-9.]*\) scheme.*: \(true\|false\)$/v\1=\2/p' | tr '\n' ' ')
  echo "certificate $FP"
  echo "schemes $V"
  case "$FP" in
    "$EXPECTED"*) ;;
    *) echo "signed by the wrong key: expected $EXPECTED..., got $FP" >&2; exit 1;;
  esac
  case "$V" in
    *v2=true*|*v3=true*) ;;
    *) echo "no v2 or v3 signature block: $V" >&2; exit 1;;
  esac
  echo "signed by $EXPECTED..."
  exit 0
fi

# No apksigner on this machine. The APK Signing Block is a literal string in
# every v2/v3 signed file, so its absence is proof of an unsigned file even
# when the certificate cannot be read. Its presence is not proof of the right
# key, so this path says so instead of claiming a pass.
if grep -qa 'APK Sig Block 42' "$APK"; then
  echo "apksigner is not on this machine: the signature block is present but the" >&2
  echo "certificate was not read, so this is not a pass. Run it where apksigner is." >&2
  exit 2
fi
echo "not signed: no APK Signing Block in $APK" >&2
exit 1
