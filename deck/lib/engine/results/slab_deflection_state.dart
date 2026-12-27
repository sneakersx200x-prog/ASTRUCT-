/// The three answers a slab's deflection can have.
///
/// A boolean cannot say them: "the deflection is within the limit", "the code
/// lets this panel skip the calculation because its thickness earns the table
/// 4-10 waiver", and "no calculation ran and no waiver applies" all collapse
/// into one `false`, and two of those three are not failures.
enum SlabDeflectionState {
  /// Thick enough that table 4-10 waives the calculation. Nothing was
  /// computed, and nothing needed to be.
  exempt,

  /// The deflection was calculated and is within the limit.
  computed,

  /// No calculation ran and no waiver applies. Not a pass: the number that
  /// would say whether it passes does not exist.
  notComputed,
}
