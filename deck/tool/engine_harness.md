# Running the engine tests without Flutter

The engines under `lib/engine/` import no Flutter package: no `material`, no
`widgets`, no `services`. What they need from `flutter_test` is `test`,
`group`, `expect`, `throwsA` and `closeTo` - all of them `package:test`'s own
API. So the 1300-odd engine tests run on a plain Dart SDK, with a stand-in for
`flutter_test` and nothing else.

This was measured on `deck-main` at `30c6355`, on a machine with no Flutter:

    dart test test/engine
    1305 passed, 1 skipped, 2 failed

Two failures were the harness, not the code, on that day:

| file | why it cannot run here |
| --- | --- |
| `test/engine/project_store_test.dart` | imports `project_files_io.dart`, which imports `package:path_provider` |
| `test/engine/_probe_locations_test.dart` | imports `lib/state/app_state.dart`, which imports `package:flutter/material.dart` |

### Read a run as three numbers, not one

That table is a snapshot, not a list. Any engine test that imports `flutter/*` or a
plugin fails to load here, and the number of them grows with every branch that adds a
test touching a screen. On `results-v22` there were three such files -
`checks_for_model_test`, `project_reading_test`, `seismic_fixture_test` - and folding
them into the failure count made six reds look like six defects when one was one.

So a branch's result is three numbers:

    passed  +  failed to load (flutter/plugin)  +  real reds

Only the third is a defect. The first two are the state of the tree, not its health.
Count them, subtract them, and report them apart. A file that fails to load for a
missing package is not evidence about the code, and calling it a red makes every later
number untrustworthy.

Those files still get run - with the real SDK:

    flutter test test/engine/<file>
    flutter test test/plate_kernel test/report

`test/plate_kernel` in particular is outside this harness and inside the product: 67
tests, about 21 seconds under `flutter test`, and it holds the guard that the PDF carries
every prim the plate drew.

Everything else - beams, columns, slabs, footings, stairs, walls, seismic,
wind, section, quantities, the clause registers - runs. Screen and widget
tests (`test/screens`, `test/widget_test.dart`) do **not**: they need the real
Flutter. This harness is for the engines only.

## What you need

- A Dart SDK 3.3 or newer. The stable Linux archive is one file:

      curl -o /tmp/dart.zip \
        https://storage.googleapis.com/dart-archive/channels/stable/release/latest/sdk/dartsdk-linux-x64-release.zip
      unzip -q /tmp/dart.zip -d /tmp/dart
      /tmp/dart/dart-sdk/bin/dart --version

  It is about 270 MB to download and 700 MB unpacked. Put it in `/tmp`, not in
  the workspace: the workspace has a 1 GB budget and the SDK eats most of it.

## Build the harness, once

The engines are imported as `package:astruct/engine/...`, so the harness has to
be a package called `astruct` whose `lib/` is the deck's `lib/`. A symlink does
that without copying 84,000 lines:

    mkdir -p /tmp/verify && cd /tmp/verify
    ln -sfn /path/to/astruct/deck/lib lib
    ln -sfn /path/to/astruct/deck/specs specs
    ln -sfn /path/to/astruct/deck/docs docs

    cat > pubspec.yaml <<'EOF'
    name: astruct
    publish_to: "none"
    version: 0.0.1
    environment:
      sdk: ">=3.3.0 <4.0.0"
    dev_dependencies:
      test: ^1.25.0
      flutter_test:
        path: /tmp/fake/flutter_test
    EOF

The `specs` and `docs` links matter: several tests read `specs/verification-rows.json`
and `docs/references/clause-state.tsv` **relative to the working directory**.
Without them those tests fail with `PathNotFoundException`, which looks like a
code failure and is not one. Run `dart test` from the directory that holds the
links.

The stand-in package:

    mkdir -p /tmp/fake/flutter_test/lib && cd /tmp/fake/flutter_test
    cat > pubspec.yaml <<'EOF'
    name: flutter_test
    publish_to: "none"
    version: 0.0.1
    environment:
      sdk: ">=3.3.0 <4.0.0"
    dependencies:
      test: ^1.25.0
    EOF
    cat > lib/flutter_test.dart <<'EOF'
    /// Stand-in for the Flutter test package: the engine tests are pure
    /// arithmetic and import only test/expect from it.
    export 'package:test/test.dart';
    EOF

Then:

    cd /tmp/verify
    /tmp/dart/dart-sdk/bin/dart pub get

## Run

    cd /tmp/verify
    /tmp/dart/dart-sdk/bin/dart test test/engine -r compact

To run the tests as they are written in the repo, copy them in - `test/engine`
is the only directory that works this way:

    cp -r /path/to/astruct/deck/test/engine /tmp/verify/test/

A new engine test written in `deck/test/engine/` is run the same way: copy it
over and run it by name.

    /tmp/dart/dart-sdk/bin/dart test test/engine/wind_path_absolute_test.dart -r expanded

## When a test passes here and you want to know whether it can fail

A test that pins a number is worth what it catches. Move the number it reads -
one factor in `wind_tables.dart`, one coefficient in a clause table - run the
file again, and read the failure. It must name the old value, the new value and
the difference. `wind_path_absolute_test.dart` does this through its `_pin`
helper: changing k at band 10-20 m from 1.00 to 1.05 prints

    source    : ECP 201 table (7-3) p. 7-88, band 10-20 m
    old value : 1.0
    new value : 1.05
    difference: 0.0500 (5.000%)

Put the file back afterwards (`git status` must be clean before you believe a
green run).

## What this does not prove

- **Nothing about the screens.** A number that is right in the engine and
  wrong on the plate is not covered here.
- **Nothing about `flutter analyze`.** The analyzer needs the Flutter SDK.
- **Nothing about a test that imports a widget.** It fails to compile, and the
  failure is the harness's, not the code's.
