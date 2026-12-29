# The Android shell

## The package id is temporary, and changing it is not a rename

`applicationId` is `com.example.rc_design_suite_app`, and it stays that way for
now on purpose.

Android updates an app by its package id: a build with a different id is not a
newer version of this app, it is a different app that happens to have the same
name. The installer refuses it over the existing one with "app not installed",
and the project files on the phone stay where they are, unreadable to the new
app. Anyone who has the app installed would have to remove it first.

`com.example` is not accepted on Google Play, so the id has to change before a
store upload - and at that moment the cost above is paid once, deliberately,
with a note to the people who have it installed.

TODO, before the first Play upload: change `applicationId` and `namespace` in
`app/build.gradle.kts` to `com.astruct.astruct`, move the Kotlin sources to the
matching directory, and change the `release_identity` the update check compares.
That is an identity change, not a rename: it needs a remove-and-reinstall, and
`test/release_identity_test.dart` fails until the two agree.

## The label

`android:label` in `app/src/main/AndroidManifest.xml` is what the phone shows
under the icon. It is `ASTRUCT`, and it may change freely: a label is not an
identity.
