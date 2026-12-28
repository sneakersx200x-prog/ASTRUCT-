import re

p = '/workspace/ast/deck/lib/screens/results/quantities_screen_old.dart'
s = open(p).read()

start = s.index('List<Widget> _kpis(BuildContext context) {')
end = s.index('// -------------------------------------------------------------- title row')

new = '''List<Widget> _kpis(BuildContext context) {
  final AppTokens t = context.tokens;
  final bool ar = context.isAr;
  final ResultsSnapshot s = ResultsSnapshot.current;

  List<double> vals(List<Slice> v) => v.map((Slice e) => e.value).toList();

  // A figure the engine did not produce is the word, not a zero and not the
  // sample the card used to print.
  String figure(double? v, int d) =>
      v == null ? context.tr('not computed', 'مش محسوب') : fmtNum(v, d);
  String rate(double? v, int d, String en, String arText) => v == null
      ? context.tr('the rate needs a figure the engine did not produce',
          'النسبة محتاجة رقم المحرك مطلعوش')
      : (ar ? arText : en).replaceAll('{0}', v.toStringAsFixed(d));

  final double? gravelRatio = s.gravelM3 == null ||
          s.sandByUse.isEmpty ||
          s.sandByUse.first.value <= 0
      ? null
      : s.gravelM3! / s.sandByUse.first.value;
  final int? extPct = s.bricksSplit.isEmpty || s.bricks == null || s.bricks == 0
      ? null
      : (s.bricksSplit.first.value / s.bricks! * 100).round();
  final int? intPct = s.bricksSplit.isEmpty || s.bricks == null || s.bricks == 0
      ? null
      : (s.bricksSplit.last.value / s.bricks! * 100).round();

  return <Widget>[
    KpiCard(
      color: t.concrete,
      icon: Icons.view_in_ar_outlined,
      label: ar ? 'الخرسانة المسلحة' : 'RC concrete',
      value: figure(s.concreteM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: rate(s.concretePerM2, 3, '{0} m³ per built m²',
          '{0} م³ لكل م² مبني'),
      parts: vals(s.concreteByElement),
    ),
    KpiCard(
      color: t.steel,
      icon: Icons.grid_4x4,
      label: ar ? 'حديد التسليح' : 'Reinforcing steel',
      value: figure(s.steelT, 2),
      unit: ar ? 'طن' : 't',
      sub: s.steelPerM3 == null || s.steelPerM2 == null
          ? context.tr('the rate needs a figure the engine did not produce',
              'النسبة محتاجة رقم المحرك مطلعوش')
          : (ar
              ? '${s.steelPerM3!.toStringAsFixed(1)} كجم/م³ · ${s.steelPerM2!.toStringAsFixed(1)} كجم/م²'
              : '${s.steelPerM3!.toStringAsFixed(1)} kg/m³ · ${s.steelPerM2!.toStringAsFixed(1)} kg/m²'),
      parts: vals(s.steelByDiameter),
    ),
    KpiCard(
      color: t.cement,
      icon: Icons.inventory_2_outlined,
      label: ar ? 'الأسمنت' : 'Cement',
      value: figure(s.cementBags, 0),
      unit: ar ? 'شيكارة' : 'bags',
      sub: s.cementT == null
          ? context.tr('not computed', 'مش محسوب')
          : (ar
              ? '${s.cementT!.toStringAsFixed(1)} طن · شيكارة 50 كجم'
              : '${s.cementT!.toStringAsFixed(1)} t · 50 kg bags'),
      parts: vals(s.cementByUse),
    ),
    KpiCard(
      color: t.sand,
      icon: Icons.terrain,
      label: ar ? 'الرمل' : 'Sand',
      value: figure(s.sandM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: s.sandByUse.isEmpty
          ? context.tr('the engine does not split the sand by use',
              'المحرك مابيقسّمش الرمل حسب الاستخدام')
          : (ar
              ? '${s.sandByUse.first.value.toStringAsFixed(1)} م³ للخرسانة'
              : '${s.sandByUse.first.value.toStringAsFixed(1)} m³ in concrete'),
      parts: vals(s.sandByUse),
    ),
    KpiCard(
      color: t.gravel,
      icon: Icons.scatter_plot,
      label: ar ? 'الزلط / الدولوميت' : 'Gravel / dolomite',
      value: figure(s.gravelM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: gravelRatio == null
          ? context.tr('the ratio needs the sand split, which the engine does not produce',
              'النسبة محتاجة تقسيم الرمل، والمحرك مابيطلّعهوش')
          : (ar
              ? 'رمل : زلط = 1 : ${gravelRatio.toStringAsFixed(2)}'
              : 'Sand : gravel = 1 : ${gravelRatio.toStringAsFixed(2)}'),
      parts: vals(s.aggregates),
    ),
    KpiCard(
      color: t.bricks,
      icon: Icons.view_module_outlined,
      label: ar ? 'الطوب' : 'Bricks',
      value: figure(s.bricks, 0),
      unit: ar ? 'طوبة' : 'pcs',
      sub: extPct == null || intPct == null
          ? context.tr('the engine does not split the bricks by wall',
              'المحرك مابيقسّمش الطوب حسب الحيطان')
          : (ar ? '$extPct% خارجي · $intPct% قواطيع' : '$extPct% ext. · $intPct% int.'),
      parts: vals(s.bricksSplit),
    ),
  ];
}

'''
s = s[:start] + new + s[end:]

# the title row's date: nullable
s = s.replace('fmtDate(ResultsSnapshot.current.dateValue, isAr: ar)',
              'fmtDate(ResultsSnapshot.current.dateValue ?? DateTime(0), isAr: ar)')
open(p, 'w').write(s)
print('patched')
