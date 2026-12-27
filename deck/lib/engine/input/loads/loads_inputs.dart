import '../project/project.dart';

// What the areal load chain is given, and the code's own load factors.
//
// The engine reads this and nothing else: the project holds it, so the class it
// holds belongs with the inputs rather than inside the design that consumes it.
// The factors are not inputs - 1.4 and 1.6 are the same on every project
// designed to this code, and a box for them invites an accidental change - but
// they are what an input is multiplied by, so they travel with it.

/// The inputs his file takes for the areal loads, each with the cell it lives in.
/// The code's load factors, his Tables!C9 and C10.
///
/// They are constants of the design, not inputs: a factor is the same 1.4 and
/// 1.6 on every project that is designed to this code, and a box for it invites
/// a load factor to be changed by accident. They are printed on the screen with
/// the clause and are not editable.

const double kGammaDead = 1.4;
const double kGammaLive = 1.6;

class LoadsInputs {
  const LoadsInputs({
    required this.gConc,
    required this.tSlab,
    this.finishes,
    this.plaster,
    this.partitions,
    this.extra,
    this.roofFinishes,
    this.live,
    this.roofLive,
  });

  final double gConc; // kN/m3  Inputs!C30
  /// The slab's thickness in mm. It is not an input of this screen: the model
  /// holds the slab's thickness once, and this is that number. Two homes for
  /// one thickness is two answers to the same question.
  final double tSlab; // mm     Slabs!I11, read from the model

  /// The seven that are his facts about his building, each null until he
  /// enters it. A load that was never entered is not zero: zero is a claim that
  /// the floor carries nothing, and everything downstream would inherit it.
  final double? finishes; // kN/m2  Loads!C23
  final double? plaster; // kN/m2  Loads!C24
  final double? partitions; // kN/m2  Inputs!C76
  final double? extra; // kN/m2  Inputs!C77
  final double? roofFinishes; // kN/m2  Inputs!C78
  final double? live; // kN/m2  Inputs!C135
  final double? roofLive; // kN/m2  Inputs!C79

  static const Map<String, String> cells = {
    'gConc': 'C30',
    'tSlab': 'I11',
    'finishes': 'C23',
    'plaster': 'C24',
    'partitions': 'C76',
    'extra': 'C77',
    'roofFinishes': 'C78',
    'live': 'C135',
    'roofLive': 'C79',
  };

  /// The names of the inputs that have not been entered, in the order the
  /// screen prints them, so a screen can say what is missing instead of
  /// showing nothing.
  List<String> get missing => [
    if (finishes == null) 'finishes',
    if (plaster == null) 'soffit plaster',
    if (partitions == null) 'partitions',
    if (extra == null) 'extra dead',
    if (roofFinishes == null) 'roof finishes',
    if (live == null) 'live load, floor',
    if (roofLive == null) 'live load, roof',
  ];

  bool get complete => missing.isEmpty;
}

/// His sheet's own reference set: the numbers the Loads sheet is built on.
///
/// It is a fixture, not a default - a design that needs an input he has not
/// entered still refuses - and it lives with the inputs because that is what it
/// returns.
LoadsInputs referenceLoadsInputs() => const LoadsInputs(
  gConc: 25,
  tSlab: 140,
  finishes: 1.995,
  plaster: 0.4,
  partitions: 1,
  extra: 0,
  roofFinishes: 2,
  live: 2,
  roofLive: 2,
);

/// The loads the project holds, or null and the keys that are missing.
///
/// The keys are the field names of [LoadsInputs] under the project's `loads`
/// module, so the screen that writes them and the engine that reads them use
/// one spelling. The slab's thickness is not one of them: the model holds it
/// once, and it is read from there rather than typed a second time.
///
/// A key that is absent is named, never filled. A load that was never entered
/// is not zero: zero is a claim that the floor carries nothing, and every
/// element downstream would inherit it.
({LoadsInputs? inputs, List<String> missing}) loadsInputsFromProject(
  Project project, {
  required double slabThicknessMm,
}) {
  final missing = <String>[];
  double? read(String key) {
    final v = project.maybeNumber('loads', key);
    if (v == null) missing.add('loads.$key');
    return v;
  }

  final gConc = read('gConc');
  final finishes = read('finishes');
  final plaster = read('plaster');
  final partitions = read('partitions');
  final extra = read('extra');
  final roofFinishes = read('roofFinishes');
  final live = read('live');
  final roofLive = read('roofLive');
  if (slabThicknessMm <= 0) missing.add('model.slabThickness');
  if (missing.isNotEmpty) return (inputs: null, missing: missing);
  return (
    inputs: LoadsInputs(
      gConc: gConc!,
      tSlab: slabThicknessMm,
      finishes: finishes,
      plaster: plaster,
      partitions: partitions,
      extra: extra,
      roofFinishes: roofFinishes,
      live: live,
      roofLive: roofLive,
    ),
    missing: const <String>[],
  );
}
