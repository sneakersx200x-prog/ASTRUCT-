#!/usr/bin/env bash
# The one command that runs before an APK goes to the user.
#
# It does not decide whether to send: it decides whether the file is the one
# that will install, and prints the three facts that go in the message - size,
# sha256, and the certificate. A file that fails here is not sent, and the
# reason it failed is the first line of the report.
#
#   deck/tool/apk_ready_to_send.sh /downloads/astruct-<head>-signed.apk
#
# The build number is read from the file, not from the message: the two drifted
# before, and the phone was told a newer version existed that was itself.
set -euo pipefail

APK="${1:?usage: apk_ready_to_send.sh path/to/app.apk}"
HERE=$(cd "$(dirname "$0")" && pwd)

"$HERE/apk_is_signed.sh" "$APK"

BYTES=$(wc -c < "$APK" | tr -d ' ')
SHA=$(sha256sum "$APK" | cut -d' ' -f1)
echo
echo "file    $APK"
echo "bytes   $BYTES"
echo "sha256  $SHA"
echo "ready   1 (the signature was read, not counted)"
