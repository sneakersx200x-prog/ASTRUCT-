// The building's dimensions, each with one owner.
//
// Every number here was declared in more than one class with a default of its
// own, and the copies drifted: `columnSideM = 0.50` in the model against
// `columnLeastDimensionMm = 300` in the inputs and in the cover rule, so a
// project that had never sized a column was described with a 500 mm column on
// one path and a 300 mm column on another. The slab thickness was the same
// story, three times over, and it produced a slab designed at 140 mm carrying
// the weight of 180.
//
// The value lives here, the owners read it, and no class keeps a second copy.
// A code minimum is not one of these: the code says a column under 250 mm is
// refused, not that a column is 250 mm, and turning a limit into a default is
// how a slab ends up designed on a column nobody sized.

/// The slab's thickness in metres, the 140 mm the 3D summary block states.
const double kSlabThicknessM = 0.14;

/// The same thickness in millimetres, for the inputs that read millimetres.
const double kSlabThicknessMm = kSlabThicknessM * 1000;

/// The beam's width in metres: the 250 mm the app has always opened on.
const double kBeamWidthM = 0.25;

/// The same width in millimetres.
const double kBeamWidthMm = kBeamWidthM * 1000;

/// The column's least dimension in metres: the 500 mm his own building carries,
/// and the value every screen already designs on through the model.
const double kColumnSideM = 0.50;

/// The same dimension in millimetres.
const double kColumnLeastDimensionMm = kColumnSideM * 1000;
