/// عربة أحمال متحركة: أكتر من حمل بيمشي مع بعض بمسافات ثابتة.
///
/// الطريقة: خط التأثير هو استجابة حمل وحدة واحد. عربة فيها محاور P₁..Pₙ
/// بمسافات s₁..sₙ₋₁، وموضعها بيتحدد بمحورها الأول t. استجابة العربية عند
/// موضع t = Σ Pᵢ · IL(t + المسافة التراكمية). ده **تركيب خطي** — صح لأنه
/// مبني على خط تأثير محسوب من تحليل خطي، وطريقة التحقق مكتوبة مع الرقم.
library;

import './influence_line.dart';

/// The sweep's method, as the dictionary's key. The screen fills the slots with
/// [trainSweep]'s own numbers and prints it in the reader's language.
const String kTrainSweepMethod =
    'linear superposition on the influence line: {0} axles of {1} kN at {2} m, '
    'over {3} positions';

/// The key for a train that does not fit on the span, so there is nothing to
/// sweep and no number to invent.
const String kTrainLongerThanSpan =
    'the train is longer than the span, so there is no position to sweep';

/// نتيجة مسح العربية على طول البحر.
({
  List<double> positions,
  List<double> values,
  double maxValue,
  double maxAtM,
  double minValue,
  double minAtM,
  double trainLengthM,

  /// The method, as the dictionary's key and the slots it takes.
  ///
  /// The engine used to return the sentence itself, in Arabic. That is a
  /// sentence no other language can print, and it put the words of the page
  /// inside the arithmetic: a caller with an English page had an Arabic method
  /// line and no way to ask for the other one. The key goes to the screen, which
  /// translates it at print time.
  String methodKey,
  List<String> methodArgs,
})
trainSweep({
  required InfluenceLine il,
  required double spanM,
  required int axles,
  required double spacingM,
  required double axleKN,
  int steps = 240,
}) {
  final n = axles < 1 ? 1 : axles;
  final trainLength = (n - 1) * spacingM;
  final positions = <double>[];
  final values = <double>[];
  // The extremes start at the first value the sweep actually computes, not at
  // zero: a line that is negative everywhere has a negative maximum, and a
  // zero start reported it as 0.000 - a number the line never takes.
  var maxValue = double.negativeInfinity, maxAt = 0.0;
  var minValue = double.infinity, minAt = 0.0;
  final last = spanM - trainLength;
  final count = last <= 0 ? 0 : steps;
  for (var k = 0; k <= count; k++) {
    final t = last <= 0 ? 0.0 : last * k / count;
    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      sum += axleKN * il.at(t + i * spacingM);
    }
    positions.add(t);
    values.add(sum);
    if (sum > maxValue) {
      maxValue = sum;
      maxAt = t;
    }
    if (sum < minValue) {
      minValue = sum;
      minAt = t;
    }
  }
  return (
    positions: positions,
    values: values,
    maxValue: maxValue,
    maxAtM: maxAt,
    minValue: minValue,
    minAtM: minAt,
    trainLengthM: trainLength,
    methodKey: last <= 0 ? kTrainLongerThanSpan : kTrainSweepMethod,
    methodArgs: last <= 0
        ? const <String>[]
        : <String>[
            '$n',
            axleKN.toStringAsFixed(1),
            spacingM.toStringAsFixed(2),
            '${count + 1}',
          ],
  );
}

/// استجابة عربية في موضع واحد (للعرض على الرسمة).
double trainResponseAt({
  required InfluenceLine il,
  required int axles,
  required double spacingM,
  required double axleKN,
  required double firstAxleAtM,
}) {
  var sum = 0.0;
  for (var i = 0; i < (axles < 1 ? 1 : axles); i++) {
    sum += axleKN * il.at(firstAxleAtM + i * spacingM);
  }
  return sum;
}
