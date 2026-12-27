// The deck's six KPI cards, fed by the engines and nothing else.
//
// The dashboard in the deck was drawn against `mock_data`: six numbers written
// into the code. A card that prints a sample number on a real project is worse
// than a card that prints nothing, because the reader has no way to tell them
// apart. So every value here comes from the takeoff's own board, and a value
// the board does not have is null - the card prints «—», never a guess.
import '../materials/quantity_board.dart';

/// One card: what it is called, and the number the engine produced for it.
class DeckKpi {
  const DeckKpi({
    required this.key,
    required this.labelEn,
    required this.labelAr,
    required this.value,
    required this.unitEn,
    required this.unitAr,
    this.noteEn,
    this.noteAr,
  });

  final String key;
  final String labelEn;
  final String labelAr;

  /// The number, already formatted, or null when no engine produced one.
  final String? value;
  final String unitEn;
  final String unitAr;
  final String? noteEn;
  final String? noteAr;

  bool get hasValue => value != null;
}

/// The six cards, in the deck's order, from one board.
///
/// The board is nullable on purpose: a project that has not been through the
/// takeoff yet has no numbers, and the screen has to be able to say so.
List<DeckKpi> deckKpis(QuantityBoard? board, {required bool isAr}) {
  String? n(num? v, {int decimals = 1}) =>
      v == null ? null : _num(v, decimals);

  final double? concrete = board?.concreteM3;
  final double? steel = board?.steelKg;
  final double? area = board?.builtAreaM2;

  return <DeckKpi>[
    DeckKpi(
      key: 'concrete',
      labelEn: 'RC concrete',
      labelAr: 'الخرسانة المسلحة',
      value: n(concrete),
      unitEn: 'm³',
      unitAr: 'م³',
      noteEn: concrete == null || area == null || area == 0
          ? null
          : '${_num(concrete / area, 3)} m³ per built m²',
      noteAr: concrete == null || area == null || area == 0
          ? null
          : '${_num(concrete / area, 3)} م³ لكل م² مبني',
    ),
    DeckKpi(
      key: 'steel',
      labelEn: 'Reinforcing steel',
      labelAr: 'حديد التسليح',
      value: n(steel == null ? null : steel / 1000, decimals: 2),
      unitEn: 't',
      unitAr: 'طن',
      noteEn: steel == null || concrete == null || concrete == 0
          ? null
          : '${_num(steel / concrete, 1)} kg/m³',
      noteAr: steel == null || concrete == null || concrete == 0
          ? null
          : '${_num(steel / concrete, 1)} كجم/م³',
    ),
    DeckKpi(
      key: 'cement',
      labelEn: 'Cement',
      labelAr: 'الأسمنت',
      value: n(board?.cementByUse.values.fold<double>(0, (double a, double b) => a + b)),
      unitEn: 't',
      unitAr: 'طن',
    ),
    DeckKpi(
      key: 'sand',
      labelEn: 'Sand',
      labelAr: 'الرمل',
      value: n(board?.sandByUse.values.fold<double>(0, (double a, double b) => a + b)),
      unitEn: 'm³',
      unitAr: 'م³',
    ),
    DeckKpi(
      key: 'gravel',
      labelEn: 'Gravel / dolomite',
      labelAr: 'الزلط / الدولوميت',
      value: n(board?.tile('gravel')?.value),
      unitEn: 'm³',
      unitAr: 'م³',
    ),
    DeckKpi(
      key: 'bricks',
      labelEn: 'Bricks',
      labelAr: 'الطوب',
      value: n(board?.tile('bricks')?.value, decimals: 0),
      unitEn: 'pcs',
      unitAr: 'طوبة',
    ),
  ];
}

/// Latin digits with a Latin thousands separator, in both languages: the
/// workbook and the code clauses are Latin, and a reader comparing the app to
/// the sheet must not have to convert in their head.
String _num(num value, int decimals) {
  final String raw = value.abs().toStringAsFixed(decimals);
  final int dot = raw.indexOf('.');
  final String whole = dot < 0 ? raw : raw.substring(0, dot);
  final String frac = dot < 0 ? '' : raw.substring(dot);
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
    out.write(whole[i]);
  }
  final String sign = value < 0 ? '-' : '';
  return '$sign$out$frac';
}

/// What a card prints when no engine produced its number.
const String kNoValue = '—';
