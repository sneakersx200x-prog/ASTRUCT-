/// The pen weights a shop drawing is plotted with, in paper millimetres.
///
/// One table, not one per drawing: a bar that is 0.50 on the column sheet and
/// 0.35 on the slab sheet is the same bar drawn twice, and a man reading the
/// two sheets side by side reads two different things.
abstract final class SheetPen {
  /// Concrete: outlines, faces, the edge of a member.
  static const double outline = 0.35;

  /// The main bars.
  static const double bar = 0.50;

  /// Links, stirrups and secondary steel.
  static const double link = 0.25;

  /// Dimensions, notes and titles: light, because they are not the building.
  static const double dim = 0.18;

  /// A title, one step above a note.
  static const double title = 0.25;

  /// Nothing on a sheet is plotted thinner than this.
  static const double thinnest = dim;
}
