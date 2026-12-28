// The lateral cases the design is solved with, taken from the modules that own
// them - and nothing invented where a module does not reach.
//
// A lateral case is a force at every storey. The only honest source of one is
// the run that computed it: the seismic module distributes the base shear over
// the storeys by (8-18) p.138 and hands out a force, a shear and a torsion at
// each, so those numbers exist and are used as they stand.
//
// The wind module does not get that far: it returns the pressures on the faces
// and the total force on the building, and no force per storey. A distribution
// chosen here would be this file's assumption printed as the wind's result, so
// the wind contributes no case and says so. It arrives when the module
// distributes it.
//
// In `results` for the reason that file gives: it runs a design engine, and an
// input file may not import one.
import '../design/misc/frame3_for_model.dart';
import '../design/model/building_model.dart';
import '../design/seismic/seismic_engine.dart';
import '../input/project/project.dart';
import '../input/project/seismic_inputs.dart';
import '../input/project/seismic_project.dart';
import 'seismic_base_shear.dart';

/// The cases, and one line per module that could not supply one.
class LateralCases {
  const LateralCases({required this.cases, required this.notes});

  const LateralCases.none(this.notes) : cases = const <LateralCase>[];

  /// The cases the frame is to be solved with. Empty means the design keeps the
  /// plane frame's gravity moment, which is what it does today.
  final List<LateralCase> cases;

  /// Why a case is missing, in the words the screen prints. Never empty: a
  /// design with no lateral case has to be able to say which module it waited
  /// for.
  final List<String> notes;

  bool get isEmpty => cases.isEmpty;

  String get sourceNote => notes.join(' · ');
}

/// The lateral cases this project's own inputs produce.
///
/// Seismic gives two cases, one per horizontal direction, because the chapter
/// applies the design earthquake in both and the design takes the worse. Wind
/// gives none yet: see the note this returns.
LateralCases lateralCasesOf(Project project) {
  final List<LateralCase> cases = <LateralCase>[];
  final List<String> notes = <String>[];
  // The clause's own switch, read from the project's seismic input.
  final bool separateModels = decodeSeismicInput(
        project.value<String>(kSeismicModule, kSeismicInputKey),
      )?.separateModels ??
      false;

  final SeismicReport? report = seismicReportOf(project);
  if (report == null) {
    notes.add('الزلازل: المشروع ما فيهوش مدخلات زلازل، فمفيش حالة زلزالية — '
        'العزم العرضي مش محسوب، مش صفر.');
  } else if (report.refused) {
    notes.add('الزلازل: التشغيل وقف على ${report.gates.length} بوابة '
        '(${report.status.name})، فمفيش حالة زلزالية.');
  } else {
    final SeismicValues? v = report.values;
    final List<SeismicStoreyForce> forces =
        <SeismicStoreyForce>[...?v?.designForces]
          ..sort((SeismicStoreyForce a, SeismicStoreyForce b) =>
              a.level.compareTo(b.level));
    if (forces.isEmpty) {
      notes.add('الزلازل: التشغيل خلص من غير قوة في أي دور.');
    } else {
      // A torsion is carried only when every storey has one. Half a torsion
      // list is a case that twists on the floors that were asked and not on the
      // ones that were not, which is not the building.
      final bool everyTorsion =
          forces.every((SeismicStoreyForce f) => f.torsionKNm != null);
      final List<double> torsion = everyTorsion
          ? <double>[for (final SeismicStoreyForce f in forces) f.torsionKNm!]
          : const <double>[];
      if (!everyTorsion) {
        notes.add('الزلازل: اللامركزية e_ai مش مدخلة في كل دور، فالقص الالتوائي '
            'مش محمول في الحالة.');
      }
      // 8-7-3-2-4 p.138-139: the additional torsion's coefficient is 0.60, and
      // 1.20 when the analysis is two separate plane models - the clause's own
      // item, and it is read from the project rather than chosen here.
      final double k = separateModels ? 1.20 : 0.60;
      // Both signs of the eccentricity, as the clause writes it: the design
      // takes the worse of the two on each element, which is what makes the
      // amplification land on every side of the plan and not only on one.
      for (final String axis in const <String>['x', 'y']) {
        for (final int sign in const <int>[1, -1]) {
          cases.add(LateralCase(
            name: 'seismic $axis${sign < 0 ? " (e negative)" : ""}',
            axis: axis,
            storeyForcesKN: <double>[
              for (final SeismicStoreyForce f in forces) f.forceKN,
            ],
            storeyTorsionKNm: torsion,
            torsionAmplification: k,
            torsionSign: sign,
          ));
        }
      }
      if (separateModels) {
        notes.add('الزلازل: التحليل بموديلين مستويين، فمعامل الالتواء الإضافي '
            '1.20 مش 0.60 (8-7-3-2-4 ص.138-139).');
      }
      notes.add('الزلازل: ${forces.length} دور، قاعدة قص '
          '${v!.designBaseShearKN.toStringAsFixed(1)} kN من تشغيل الزلازل نفسه '
          '(8-18 ص.138)، والاتجاهين x و y.');
    }
  }

  notes.add('الرياح: محرك الرياح بيطلع الضغوط على الأوجه والقوة الكلية على '
      'المبنى، وما بيطلعش قوة لكل دور. فمفيش حالة رياح — التوزيع على الأدوار '
      'مش موجود في المحرك، ومش هخترعه هنا.');

  return LateralCases(cases: cases, notes: notes);
}

/// What one column's base carries from the lateral cases: the footing's own
/// horizontal force and the moment that overturns it.
class FootingLateral {
  const FootingLateral({
    required this.columnId,
    required this.caseName,
    required this.horizontalKN,
    required this.overturningKNm,
    required this.axialKN,
    this.horizontalXKN = 0,
    this.horizontalZKN = 0,
  });

  final String columnId;

  /// The case that produced it, so a card can say which one governs.
  final String caseName;

  final double horizontalKN;
  final double overturningKNm;
  final double axialKN;

  /// The signed components. The magnitude above is what a sliding check takes;
  /// these are what a sum takes - adding magnitudes across a floor counts the
  /// forces pushing in opposite directions as if they pushed together.
  final double horizontalXKN;
  final double horizontalZKN;
}

/// Per column, the case that puts the most horizontal force on its base.
///
/// The foundations checks that were "not computed" - sliding and overturning -
/// need a horizontal force and an overturning moment **per footing**, not the
/// building's base shear divided by a count. This is that number, read from the
/// frame's own base reactions under the lateral cases the seismic module
/// produced.
///
/// A column the frame never reached is absent from the map. It is not a zero:
/// a footing with no horizontal force computed is a footing nobody checked.
Map<String, FootingLateral> footingLateralFrom(Frame3Envelope envelope) {
  final Map<String, FootingLateral> out = <String, FootingLateral>{};
  envelope.footingByCase.forEach(
    (String columnId, Map<String, FootingLateralKN> cases) {
      String? worstCase;
      FootingLateralKN? worst;
      cases.forEach((String name, FootingLateralKN f) {
        if (worst == null || f.horizontalKN > worst!.horizontalKN) {
          worst = f;
          worstCase = name;
        }
      });
      if (worst == null || worstCase == null) return;
      out[columnId] = FootingLateral(
        columnId: columnId,
        caseName: worstCase!,
        horizontalKN: worst!.horizontalKN,
        overturningKNm: worst!.overturningKNm,
        axialKN: worst!.axialKN,
        horizontalXKN: worst!.horizontalXKN,
        horizontalZKN: worst!.horizontalZKN,
      );
    },
  );
  return out;
}

/// The same, from the project and the model: the lateral cases this project's
/// own inputs produce, solved, and each column's base read off it.
///
/// Null when the project produces no lateral case at all - no seismic input and
/// no wind case - because then there is no horizontal force to report and a
/// footing check that printed zero would be a check nobody ran.
Map<String, FootingLateral>? footingLateralOf(
  Project project,
  BuildingModel model, {
  required double fcuMpa,
}) {
  final LateralCases cases = lateralCasesOf(project);
  if (cases.isEmpty) return null;
  final Frame3Envelope envelope = frame3Envelope(
    model,
    fcuMpa: fcuMpa,
    lateralCases: cases.cases,
  );
  return footingLateralFrom(envelope);
}
