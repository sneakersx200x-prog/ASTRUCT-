// The certificate the app is signed with, as an identity.
//
// An Android app is not updated by a package name and a version number: it is
// updated by the key that signed it. A file signed with a different key is not a
// newer version of this app, it is a different app with the same name, and the
// system installer refuses it with "app not installed" - on the phone, with no
// log and nothing on screen that says why.
//
// So the certificate is written down here, and the build workflow refuses to
// publish a file whose certificate is not this one. The value below is the
// SHA-256 fingerprint of the key made on 30 December 2026 for this build:
// CN=ASTRUCT, O=ASTRUCT, C=EG, RSA 2048, valid to 2054. It was read from the
// keystore with `keytool -list -v`, and the APK that shipped was signed with it
// and verified with `apksigner verify --print-certs`.
//
// It replaces 7E:F6:F8:5B:... which was written down as the certificate of the
// APK on his phone and never verified against a file. The release he actually
// downloaded (deck-shell-38, 27 December 2026) is signed AC:FA:E4:8B:... instead,
// so the old number was a claim, not a measurement. The key behind neither of
// those two is in this repository or in its history, which is why this build
// starts a new signing identity and needs one clean install.
//
// A change to this line is not a version bump. It means every install that
// already exists has to be removed and installed again by hand, and the update
// check will never reach those phones.
const String kReleaseCertSha256 =
    '29:A3:32:6E:FE:47:79:77:7A:34:A7:CA:65:F5:1C:24:'
    'B9:A3:F2:6C:0E:45:46:60:E8:F4:50:31:02:BF:D6:58';
