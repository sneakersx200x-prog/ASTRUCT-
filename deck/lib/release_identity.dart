// The certificate the app is signed with, as an identity.
//
// An Android app is not updated by a package name and a version number: it is
// updated by the key that signed it. A file signed with a different key is not a
// newer version of this app, it is a different app with the same name, and the
// system installer refuses it with "app not installed" - on the phone, with no
// log and nothing on screen that says why.
//
// So the certificate is written down here, and the build workflow refuses to
// publish a file whose certificate is not this one. The value is the SHA-256
// fingerprint of the release certificate, read from the APK that is installed on
// his phone (ASTRUCT-deck-1.0-41): CN=ASTRUCT, O=RC Design Suite, C=EG, RSA
// 4096, made 25 December 2026.
//
// A change to this line is not a version bump. It means every install that
// already exists has to be removed and installed again by hand, and the update
// check will never reach those phones.
const String kReleaseCertSha256 =
    'AC:FA:E4:8B:34:39:AF:6A:19:5A:55:29:48:54:45:01:'
    'DB:4D:36:98:95:CD:B1:39:ED:A6:67:23:EE:B9:A7:11';
