// The wind page survives a save and a load, number for number.
//
// wind_project (160 lines) encodes the page into one blob and decodes it back;
// it computes nothing, so what a test can hold it to is that nothing is lost,
// that a value it cannot read becomes null rather than a zero, and that a blob
// it cannot read becomes null rather than an empty page - a project that never
// opened the wind page has no wind design, and the page has to open on its
// refusals rather than on a set of zeroes.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/wind_inputs.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

void main() {
  final page = WindPage(
    inputs: WindInputs(
      route: WindRoute.values.last,
      site: WindSite.values.last,
      terrain: WindTerrain.values.last,
      exposure: WindExposure.values.last,
      heightM: 12.5,
      lengthM: 30,
      widthM: 18,
      direction: WindDirection.values.last,
      buildingKind: WindBuildingKind.values.last,
      roofSlopeDeg: 7.5,
      roofBays: WindRoofBays.values.last,
      openings: WindOpenings.values.last,
      csEntered: 0.85,
      material: WindStructureMaterial.values.last,
      separatedStoreys: true,
      latticeTower: false,
      internalHeightM: 3.2,
    ),
    caseName: 'chimney',
    fenceSupport: WindFenceSupport.values.last,
    chimneyShape: WindChimneyShape.values.last,
    chimneyState: WindChimneyState.values.last,
    vaultPosition: WindVaultPosition.values.last,
    domeZone: WindDomeZone.values.last,
    canopyPosition: WindCanopyPosition.values.last,
    towerShape: WindTowerShape.values.last,
    frameShape: WindFrameShape.values.last,
    caseNumbers: const {'q': 0.62, 'cf': 1.3, 'hd': 12.5},
  );

  group('a page goes out and comes back the same', () {
    final back = decodeWindPage(encodeWindPage(page))!;

    test('every number survives the round trip exactly', () {
      expect(back.inputs.heightM, 12.5);
      expect(back.inputs.lengthM, 30);
      expect(back.inputs.widthM, 18);
      expect(back.inputs.roofSlopeDeg, 7.5);
      expect(back.inputs.csEntered, 0.85);
      expect(back.inputs.internalHeightM, 3.2);
    });

    test('the enums come back as the same values, not as their indices', () {
      expect(back.inputs.route, page.inputs.route);
      expect(back.inputs.terrain, page.inputs.terrain);
      expect(back.inputs.buildingKind, page.inputs.buildingKind);
      expect(back.chimneyShape, page.chimneyShape);
      expect(back.frameShape, page.frameShape);
      expect(back.caseName, 'chimney');
    });

    test('the two flags keep their two different values', () {
      expect(back.inputs.separatedStoreys, isTrue);
      expect(back.inputs.latticeTower, isFalse);
    });

    test('the special case keeps its own numbers', () {
      expect(back.caseNumbers, {'q': 0.62, 'cf': 1.3, 'hd': 12.5});
      expect(back.caseNumbers['cf'], 1.3);
    });

    test('the blob carries the documented module and key names', () {
      expect(kWindModule, 'wind');
      expect(kWindInputKey, 'input');
      final m = jsonDecode(encodeWindPage(page)) as Map<String, dynamic>;
      // The page's own field names, which the project file is read by hand.
      expect(m['height'], 12.5);
      expect(m['cs'], 0.85);
      expect(m['case'], 'chimney');
      expect(m['separated'], isTrue);
    });
  });

  group('a blob it cannot read is null, not an empty page', () {
    test('no blob at all, an empty one, and one that is not json', () {
      expect(decodeWindPage(null), isNull);
      expect(decodeWindPage(''), isNull);
      expect(decodeWindPage('   '), isNull);
      expect(decodeWindPage('{not json'), isNull);
    });

    test('json that is not an object is not a page', () {
      expect(decodeWindPage('[1, 2, 3]'), isNull);
      expect(decodeWindPage('42'), isNull);
    });
  });

  group('one unreadable field is null, and the rest still load', () {
    test('an enum name the code does not know', () {
      final back = decodeWindPage('{"route":"nonsense","height":9.5}')!;
      expect(back.inputs.route, isNull);
      expect(back.inputs.heightM, 9.5);
    });

    test('a number written as a word is not a zero', () {
      final back = decodeWindPage('{"height":"tall","width":18}')!;
      expect(back.inputs.heightM, isNull);
      expect(back.inputs.widthM, 18);
    });

    test('a flag that is not true is false', () {
      expect(decodeWindPage('{"separated":1}')!.inputs.separatedStoreys,
          isFalse);
      expect(decodeWindPage('{"separated":true}')!.inputs.separatedStoreys,
          isTrue);
    });

    test('a case number that is not a number is dropped, not set to zero', () {
      final back = decodeWindPage(
        '{"caseNumbers":{"q":0.62,"cf":"big","hd":null}}',
      )!;
      expect(back.caseNumbers.keys, ['q']);
      expect(back.caseNumbers['q'], 0.62);
    });

    test('a case number written as an integer comes back as a double', () {
      final back = decodeWindPage('{"caseNumbers":{"n":3}}')!;
      expect(back.caseNumbers['n'], 3.0);
    });
  });

  // The two questions table (4-1)'s roof row asks beside the slope. They live
  // in this same blob because they are asked on the same page, and they have to
  // come back null when nobody answered - "not stated" is not "no", and the row
  // is a different row for each answer.
  group('the two roof questions sit beside the slope', () {
    test('both answers go out by name and come back as the same values', () {
      const p = WindPage(
        inputs: WindInputs(
          roofSlopeDeg: 12,
          roofAccess: RoofAccess.unreachable,
          roofRigidity: RoofRigidity.flexible,
        ),
      );
      final m = jsonDecode(encodeWindPage(p)) as Map<String, dynamic>;
      expect(m['roofAccess'], 'unreachable');
      expect(m['roofRigidity'], 'flexible');
      final back = decodeWindPage(encodeWindPage(p))!;
      expect(back.inputs.roofAccess, RoofAccess.unreachable);
      expect(back.inputs.roofRigidity, RoofRigidity.flexible);
    });

    test('a page that never answered them reads back null, not a value', () {
      final back = decodeWindPage('{"slope":5}')!;
      expect(back.inputs.roofSlopeDeg, 5);
      expect(back.inputs.roofAccess, isNull);
      expect(back.inputs.roofRigidity, isNull);
    });

    test('a name the code does not know is null, not a guess', () {
      final back = decodeWindPage('{"roofAccess":"sometimes"}')!;
      expect(back.inputs.roofAccess, isNull);
    });
  });

  group('an empty page is still a page', () {
    test('nothing set encodes to an object and decodes to nulls', () {
      final back = decodeWindPage(encodeWindPage(const WindPage()))!;
      expect(back.inputs.heightM, isNull);
      expect(back.inputs.route, isNull);
      expect(back.caseName, isNull);
      expect(back.caseNumbers, isEmpty);
      // The booleans are the exception: an absent flag reads as false, which is
      // what a page that never set it means.
      expect(back.inputs.separatedStoreys, isFalse);
      expect(back.inputs.latticeTower, isFalse);
    });
  });
}
