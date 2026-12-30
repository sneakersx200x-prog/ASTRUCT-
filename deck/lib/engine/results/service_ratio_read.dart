// The service-to-factored ratio: one home, and it is the loads.
//
// The ratio is what the footing design divides a factored load by to get the
// service load it checks the soil against:
//
//   footing_engine.dart   service = a.n / c.serviceRatio
//   pile_cap_from_model   factoredKN / config.serviceRatio
//
// It lived in `footings/serviceRatio`, typed by hand on the footings card and
// read by five different readers. The loads screen computed the same number and
// wrote it nowhere. So a live load changed `a.n` - the factored load the columns
// hand down - while the ratio stayed at the value of a building that no longer
// existed: the service load was wrong, the net pressure was wrong, and the pad
// size and the bearing check went with them.
//
// The ratio is computed here, from the project's own loads, every time it is
// read. A project that has not entered its loads has **no** ratio - not a zero,
// not the last number it stored - and the design refuses by name, which is the
// rule the rest of this tree follows.
//
// The engineer may still state the ratio himself. That is an explicit override:
// `footings/serviceRatioOverride` has to be set, the card shows it, and the
// number the loads give is printed beside his so the two can be compared.
import '../design/loads/loads_engine.dart';
import '../input/loads/loads_inputs.dart';
import '../input/project/footings_inputs.dart';
import '../input/project/project.dart';
import '../../engine/input/project/storage_keys.dart';

/// Where the ratio the design divides by came from.
enum ServiceRatioSource {
  /// Computed from the project's loads. The one home.
  fromLoads,

  /// Stated by the engineer, with the override flag on.
  override,

  /// Neither: the loads are not all entered and nobody overrode it.
  missing,
}

/// The ratio, the number the loads give, and which of the two decided.
class ServiceRatioRead {
  const ServiceRatioRead({
    required this.ratio,
    required this.computed,
    required this.source,
    this.capped = false,
  });

  /// The number the design divides by, or null when there is none.
  final double? ratio;

  /// What the loads give, whenever they give anything - even when the override
  /// is what [ratio] holds. Null when a load is missing, and then the screen
  /// says the ratio is not computed rather than showing a stored number.
  final double? computed;

  final ServiceRatioSource source;

  /// True when `Tables!C101`'s 1.5 is what set [computed], not the loads.
  final bool capped;

  bool get known => ratio != null;

  /// True when the engineer's own number is what the design uses.
  bool get isOverride => source == ServiceRatioSource.override;

  /// True when the two numbers are both known and differ by more than a
  /// rounding step: the case the card has to show, because it is the case where
  /// the override is costing something.
  bool get differs =>
      ratio != null && computed != null && (ratio! - computed!).abs() > 1e-6;
}

/// The loads the project holds, as the chain takes them, or null when one of
/// the two numbers the chain cannot start without is missing.
///
/// The slab's thickness is not a load input: the model holds it once, and this
/// is that number. A project with no thickness has no loads, not a thickness of
/// zero - a slab of zero thickness carries nothing and would quietly make every
/// live load look generous.
LoadsInputs? loadsInputsOf(Project? p) {
  if (p == null) return null;
  final double? gConc = p.numberAt(StorageKey.loadsGConc);
  final double? slabThicknessM = p.numberAt(StorageKey.modelSlabThicknessM);
  if (gConc == null || slabThicknessM == null || slabThicknessM <= 0) {
    return null;
  }
  return LoadsInputs(
    gConc: gConc,
    tSlab: slabThicknessM * 1000,
    finishes: p.numberAt(StorageKey.loadsFinishes),
    plaster: p.numberAt(StorageKey.loadsPlaster),
    partitions: p.numberAt(StorageKey.loadsPartitions),
    extra: p.numberAt(StorageKey.loadsExtra),
    roofFinishes: p.numberAt(StorageKey.loadsRoofFinishes),
    live: p.numberAt(StorageKey.loadsLive),
    roofLive: p.numberAt(StorageKey.loadsRoofLive),
  );
}

/// The ratio the project's loads give, or null while one of them is missing.
ServiceRatio? serviceRatioFromLoads(Project? p) {
  final LoadsInputs? inputs = loadsInputsOf(p);
  if (inputs == null) return null;
  final LoadsResult? loads = computeLoads(inputs);
  if (loads == null) return null;
  return serviceRatioOf(loads);
}

/// The ratio the footing design divides by, and where it came from.
ServiceRatioRead serviceRatioReadOf(Project? p) {
  final ServiceRatio? loads = serviceRatioFromLoads(p);
  final double? computed = loads?.ratio;
  final bool overrideOn =
      p?.value<bool>(kFootingsModule, kServiceRatioOverrideKey) ?? false;
  final double? typed = p?.maybeNumber(kFootingsModule, kServiceRatioKey);
  if (overrideOn && typed != null && typed > 0) {
    return ServiceRatioRead(
      ratio: typed,
      computed: computed,
      source: ServiceRatioSource.override,
      capped: loads?.capped ?? false,
    );
  }
  if (computed != null) {
    return ServiceRatioRead(
      ratio: computed,
      computed: computed,
      source: ServiceRatioSource.fromLoads,
      capped: loads!.capped,
    );
  }
  // No loads to divide by, and the engineer typed a ratio: that number is the
  // design's ratio. The override flag decides who wins when a computed ratio
  // exists - it is not a condition on using the typed number when nothing is
  // computed. Without this a project holding a typed ratio and no loads reads
  // "no ratio", which is the state for a number nobody entered.
  if (typed != null && typed > 0) {
    return ServiceRatioRead(
      ratio: typed,
      computed: null,
      source: ServiceRatioSource.override,
      capped: false,
    );
  }
  return const ServiceRatioRead(
    ratio: null,
    computed: null,
    source: ServiceRatioSource.missing,
  );
}
