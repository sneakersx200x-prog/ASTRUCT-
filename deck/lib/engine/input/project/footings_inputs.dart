// The numbers the footings card writes, and the keys they live under.
//
// `kFootingsModule` lived in design/model/footings_for_3d.dart, and the readers
// of the module - the project reading, the 3D's config, the pile caps - had to
// import a design file to learn the name of a project block. The reader that
// computes the service ratio from the loads sits in results/, so importing the
// design file for one string would have made a cycle. The name lives here, with
// the keys of the numbers, and footings_for_3d re-exports it.

/// The project module the footing inputs live in.
const String kFootingsModule = 'footings';

/// The service-to-factored ratio the design divides the factored load by.
///
/// An **override** now, not the number the design runs on: the ratio is
/// computed from the project's own loads at read time (`serviceRatioReadOf`),
/// and this key is read only when [kServiceRatioOverrideKey] says the engineer
/// stated it himself. It used to be the only home, and it went stale the moment
/// a live load changed - the pad was then sized on a ratio from a building
/// nobody had any more.
const String kServiceRatioKey = 'serviceRatio';

/// The flag that makes [kServiceRatioKey] win over the loads.
///
/// A stored number that beats a computed one without a visible mark is the
/// defect, not the fix: the engineer has to be able to see that the design is
/// not on his loads. The card shows the flag, the number he typed, and the
/// number the loads give beside it.
const String kServiceRatioOverrideKey = 'serviceRatioOverride';
