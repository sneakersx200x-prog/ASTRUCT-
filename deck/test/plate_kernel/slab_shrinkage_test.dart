// The shrinkage and temperature mesh, on the drawing and on the model.
//
// The mesh is a second layer of bars, not a fifth bar field: it lies at a
// different depth from the steel it covers, so on a plan it has to read apart
// from it. The numbers are the clause's own row - the area it asks for over a
// metre, and the bar that places that area at the spacing ceiling - so what is
// held here is that the plate draws what the engine computed, that the schedule
// counts it, and that the sentence beside it names both areas. A mesh drawn
// without its area is a mesh that cannot be told apart from one that fell short.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

SlabPlateInput panel({bool withMesh = true}) => SlabPlateInput(
      mark: 'S1',
      shortSpanMm: 4000,
      longSpanMm: 6000,
      thicknessMm: 140,
      coverMm: 20,
      bars: <SlabBarLine>[
        const SlabBarLine(
            mark: '1',
            diameterMm: 12,
            spacingMm: 150,
            direction: 'x',
            role: 'bottom main'),
        const SlabBarLine(
            mark: '2',
            diameterMm: 12,
            spacingMm: 200,
            direction: 'y',
            role: 'bottom distribution'),
        if (withMesh) ...<SlabBarLine>[
          const SlabBarLine(
            mark: 'B5',
            diameterMm: 8,
            spacingMm: 200,
            direction: 'x',
            role: 'shrinkage',
            providedMm2PerMetre: 251.3,
            requiredMm2PerMetre: 210,
          ),
          const SlabBarLine(
            mark: 'B6',
            diameterMm: 8,
            spacingMm: 200,
            direction: 'y',
            role: 'shrinkage',
            providedMm2PerMetre: 251.3,
            requiredMm2PerMetre: 210,
          ),
        ],
      ],
      fcu: 30,
      fy: 420,
    );

void main() {
  group('the plan draws the mesh as a layer of its own', () {
    test('one line per bar, at the spacing the row gives, both ways', () {
      final PlateView plan = SlabPlate(input: panel()).plan();
      final List<Seg> mesh = plan.view.entities
          .whereType<Seg>()
          .where((Seg s) => s.layer == LayerCatalog.shrinkage)
          .toList();
      expect(mesh, isNotEmpty);
      const double from = 20;
      // A bar is spaced across its own direction: x bars run the long span and
      // are spaced over the short one, and the other way round.
      final int across = ((6000 - from - from) / 200).floor() + 1;
      final int along = ((4000 - from - from) / 200).floor() + 1;
      final int horizontal = mesh.where((Seg s) => (s.a.y - s.b.y).abs() < 1e-9).length;
      final int vertical = mesh.where((Seg s) => (s.a.x - s.b.x).abs() < 1e-9).length;
      expect(horizontal, across);
      expect(vertical, along);
    });

    test('the mesh is not drawn on the main steel\'s layer', () {
      final PlateView plan = SlabPlate(input: panel()).plan();
      // The two fields of main steel are still the only lines on the layers
      // they were on: the mesh added a layer, it did not thicken theirs.
      final List<Seg> main = plan.view.entities
          .whereType<Seg>()
          .where((Seg s) => s.layer == LayerCatalog.mainSteel)
          .toList();
      final int mainLines = ((6000 - 40) / 150).floor() + 1;
      expect(main.length, mainLines);
    });

    test('its layer is in the set the sheet plots, dashed', () {
      final Layer layer = LayerCatalog.standard[LayerCatalog.shrinkage];
      expect(layer.lineType, LineType.dashed);
      expect(LineWeight.isAllowed(layer.weightMm), isTrue);
      expect(LayerCatalog.names, contains(LayerCatalog.shrinkage));
    });

    test('each mesh field carries a mark, and no two marks land on one point', () {
      final PlateView plan = SlabPlate(input: panel()).plan();
      final List<BarMarkE> marks =
          plan.view.entities.whereType<BarMarkE>().toList();
      for (final String tag in <String>['1', '2', 'B5', 'B6']) {
        expect(marks.where((BarMarkE m) => m.barTag == tag).length, 1,
            reason: 'mark $tag');
      }
      for (var i = 0; i < marks.length; i++) {
        for (var j = i + 1; j < marks.length; j++) {
          expect(
            (marks[i].center.x - marks[j].center.x).abs() < 1e-6 &&
                (marks[i].center.y - marks[j].center.y).abs() < 1e-6,
            isFalse,
            reason: 'marks ${marks[i].barTag} and ${marks[j].barTag} '
                'are set on the same point',
          );
        }
      }
    });

    test('a mark in the right margin is off the section cut', () {
      final PlateView plan = SlabPlate(input: panel()).plan();
      final SectionCutE cut =
          plan.view.entities.whereType<SectionCutE>().first;
      for (final BarMarkE m in plan.view.entities.whereType<BarMarkE>()) {
        // The cut is taken across the middle of the long span; a mark set on it
        // is a word on a line, and the sheet check refuses the plate for it.
        if (m.center.x < 4000) continue;
        expect((m.center.y - cut.a.y).abs(), greaterThan(m.radiusMm),
            reason: 'mark ${m.barTag} sits on the cut line');
      }
    });
  });

  group('the mesh is counted and named', () {
    test('the bar schedule carries it as its own rows', () {
      final PlateView schedule = SlabPlate(input: panel()).schedule();
      final List<String> words = schedule.view.entities
          .whereType<Txt>()
          .map((Txt t) => t.text)
          .toList();
      for (final String tag in <String>['B5', 'B6']) {
        expect(words, contains(tag));
      }
      expect(words.where((String w) => w == '\u00D88').length, 2,
          reason: 'the two mesh rows are 8 mm bars');
      expect(words.where((String w) => w == '200').length, greaterThanOrEqualTo(2));
    });

    test('the note names both areas, the placed and the asked', () {
      final PlateView plan = SlabPlate(input: panel()).plan();
      final String notes = plan.notes.join(' ');
      expect(notes, contains('251'));
      expect(notes, contains('210'));
      expect(notes.toLowerCase(), contains('plan'));
    });

    test('a panel with no mesh draws none, and does not pretend it has one', () {
      final PlateView plan =
          SlabPlate(input: panel(withMesh: false)).plan();
      expect(
        plan.view.entities.whereType<Seg>().where(
            (Seg s) => s.layer == LayerCatalog.shrinkage),
        isEmpty,
      );
      expect(plan.notes.join(' ').toLowerCase(), isNot(contains('shrinkage')));
    });
  });

  group('the model gives every panel the mesh', () {
    test('both ways, Ø8 at 200, and the area the clause asks for is met', () {
      final Project project = referenceProject();
      final BuildingModel model = referenceBuilding(project);
      final List<String> refusals = <String>[];
      final List<SlabRow> rows = slabRowsFromModel(model, refusals: refusals);
      expect(rows, isNotEmpty, reason: refusals.join('\n'));
      for (final SlabRow row in rows) {
        final List<SlabBarLine> mesh =
            row.bars.where((SlabBarLine b) => b.isShrinkage).toList();
        expect(mesh.length, 2, reason: 'panel ${row.mark}');
        expect(mesh.map((SlabBarLine b) => b.direction).toSet(),
            <String>{'x', 'y'});
        for (final SlabBarLine b in mesh) {
          expect(b.diameterMm, 8);
          expect(b.spacingMm, 200);
          // The area is the bar's own: 50.27 mm2 at 200 mm is 251.3 a metre.
          expect(b.providedMm2PerMetre, closeTo(251.33, 0.05));
          final double? required = b.requiredMm2PerMetre;
          expect(required, isNotNull);
          // 6-2-1-2-6 asks 0.15 per cent of the gross section at f_cu 30, and
          // 0.6/f_y of it, whichever is greater. The mesh has to meet it.
          expect(b.providedMm2PerMetre!,
              greaterThanOrEqualTo(required! - 1e-9),
              reason: 'panel ${row.mark}');
        }
      }
    });
  });
}
