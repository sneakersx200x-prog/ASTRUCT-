// One rule over every family that prints a badge.
//
// The stair's rows wore CODE-VERIFIED for a limit that came out of another
// code, and the test that should have caught it had been changed with the code:
// it asserted the badge the rows carried, so it followed them wherever they
// went. A test that follows the code is a signature, not a guard.
//
// This one does not name a row. It applies one rule to every row of every
// family: CODE-VERIFIED is a claim that the rule was read on a printed page, so
// the row's own source has to name a clause **and** that page. A clause number
// with no page is a number that was written down, not one that was read.
//
// The rule is written here, not imported from the code. A guard that reads the
// engine's own rule cannot catch the engine's own rule being wrong.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/torsion/torsion_engine.dart';

import 'stair_project_test_support.dart';

/// A clause number and a printed page, in the three ways this tree writes them:
/// `printed 4-63`, `(4-50)` after an equation number, `pp 2-38` / `PDF 145`,
/// and the Arabic `ص.٢-٣٩`.
bool namesClauseAndPage(String source) {
  final clause = RegExp(r'\d-\d');
  final page = RegExp(
    r'(printed\s+\d-\d)|(\(\d-\d+\))|(pp?\.?\s*\d)|(PDF\s+\d)'
    r'|(ص\.\s*[\u0660-\u0669])',
  );
  return clause.hasMatch(source) && page.hasMatch(source);
}

void main() {
  test('a stair row wears CODE-VERIFIED only with a clause and a page', () {
    final space = StairSpaceSolver.solve(
      const StairSpaceInput(),
      project: stairProjectAtStoreyHeightMm(3000),
    );
    final detail = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: const StairInput(
        landingSupport: LandingSupport.beam,
        fy: 400,
        fcu: 25,
        coverMm: 20,
      ),
      space: space,
    );
    for (final c in detail.checks) {
      if (c.tag != StairTag.codeVerified) continue;
      expect(
        namesClauseAndPage(c.source),
        isTrue,
        reason: '${c.name}: CODE-VERIFIED without a clause and a page: '
            '${c.source}',
      );
    }
  });

  test('a slab row wears CODE-VERIFIED only with a clause and a page', () {
    final rows = const SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 25,
      barDiameter: 12,
      thickness: 140,
      durabilityCoverMm: 30,
    ).results;
    for (final r in rows) {
      if (r.state != Verification.codeVerified) continue;
      expect(
        namesClauseAndPage(r.note),
        isTrue,
        reason: '${r.label}: CODE-VERIFIED without a clause and a page: '
            '${r.note}',
      );
    }
  });

  test('a torsion row wears codeVerified only with a clause and a page', () {
    final design = designTorsion(
      const TorsionInputs(
        widthMm: 300,
        depthMm: 600,
        effectiveDepthMm: 540,
        coverMm: 40,
        stirrupMm: 8,
        fcu: 30,
        fy: 400,
        fys: 240,
        torsionKNm: 40,
        shearStressMpa: 1.0,
        shearConcreteMpa: 0.9,
      ),
    );
    for (final q in design.quantities) {
      if (q.source.kind != TorsionSourceKind.codeVerified) continue;
      expect(
        q.source.page.trim(),
        isNotEmpty,
        reason: '${q.name}: codeVerified with no page, reference '
            '"${q.source.reference}"',
      );
      // This family keeps the clause and the page in two fields, so the rule
      // is applied to each of them: the reference names a clause, the page
      // field is filled.
      expect(
        RegExp(r'\d-\d').hasMatch(q.source.reference),
        isTrue,
        reason: '${q.name}: codeVerified with no clause number in the '
            'reference "${q.source.reference}"',
      );
    }
  });

  test('the portal frame badge is declared and unused', () {
    // It is the fourth family and it is inert: the enum exists and nothing
    // assigns it, so no row can wear a badge it never earns. If it is ever
    // wired, this test fails and whoever wires it brings the rule with it.
    final source = File('lib/engine/design/frame/portal_frame_engine.dart')
        .readAsStringSync();
    final uses = 'PortalSourceKind.'.allMatches(source).length;
    expect(
      uses,
      0,
      reason: 'PortalSourceKind is used $uses times: wire it through the badge '
          'rule before it prints anything',
    );
  });
}
