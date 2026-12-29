// The slab's design, off the values the input layer read.
//
// The values live in `input/project/slab_from_project.dart` and the design
// lives here, because an input that imports a design is an input that cannot be
// handed to a test on its own - and the layer guard says so at the file it
// happens in. This is the same shape the project's other conveniences took: an
// extension on the design side, so `input/` keeps holding values and nothing
// else.
import '../../input/project/slab_from_project.dart';
import 'slab_two_way.dart';

/// The panel's design, or null with `missing` saying why.
///
/// [shortContinuity] and [longContinuity] let a caller that can read the
/// panel's edges off the floor design on those instead of the stored count. The
/// stored count is the fallback, not a default: a panel with no continuous edge
/// is a real panel and 0 is its number.
extension SlabProjectDesign on SlabFromProject {
  /// The panel's spans and its design load are the building's, so a caller
  /// that has a panel design does not read them off the project: this takes
  /// them as parameters. They used to be two project keys that a screen wrote
  /// and nothing refreshed - a second source for a number the model already
  /// held.
  TwoWayDesign? design({
    required double spanM,
    required double otherSpanM,
    required double wuKnm2,
    int? shortContinuity,
    int? longContinuity,
  }) {
    // Read once into locals so the compiler can see the null checks below: a
    // `!` on each field would say the same thing without proving it.
    final double? s = spanM;
    final double? l = otherSpanM;
    final double? wu = wuKnm2;
    final double? wd = wDeadKnm2;
    final double? wl = wLiveKnm2;
    final double? fc = fcu;
    final double? fySteel = fy;
    final double? c = coverMm;
    final double? bar = barMm;
    if (s == null || l == null || wu == null || wd == null || wl == null) {
      return null;
    }
    if (fc == null || fySteel == null || c == null || bar == null) return null;
    return designTwoWaySolid(
      shortSpan: s,
      longSpan: l,
      wuKnm2: wu,
      wDeadKnm2: wd,
      wLiveKnm2: wl,
      fcu: fc,
      fy: fySteel,
      coverMm: c,
      barMm: bar,
      shortContinuity: shortContinuity ?? this.shortContinuity,
      longContinuity: longContinuity ?? this.longContinuity,
      thicknessOverrideMm: thicknessMm,
    );
  }
}
