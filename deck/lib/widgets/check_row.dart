import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// One check on a page: the name, the number, and the verdict, in three cells.
///
/// The row is not one line of prose. A name that expands to the number's edge
/// puts the number inside the Arabic title on a wide page, and a value left to
/// the page's direction prints a demand/capacity pair backwards: "15960.0 /
/// 31810.0 kN.m" on a row that is within its limit reads as a row that is over
/// it. So each cell is its own text, isolated, and the value is left to right
/// because a number, a slash and a unit read that way in every language.
///
/// The order is fixed and it is the reader's: [what is asked for] / [what is
/// available]. A comparison whose order has to be remembered is a comparison
/// read wrong.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.name,
    required this.value,
    required this.verdict,
    this.verdictColor,
    this.note,
  });

  /// The check's own name, already in the page's language.
  final String name;

  /// The number and its unit, already formatted. Demand first, then capacity.
  final String value;

  /// The verdict's word, already in the page's language.
  final String verdict;

  final Color? verdictColor;

  /// The sentence under the row: the clause it applies and what it compared.
  final String? note;

  /// One direction, one cell: the isolate keeps a Latin clause number or a unit
  /// from reordering into the Arabic beside it.
  static String _iso(String s) => '\u2068$s\u2069';

  /// How wide a line of this text is at the page's own size.
  static double _widthOf(BuildContext context, String text) {
    final tp = TextPainter(
      text: TextSpan(text: _iso(text), style: DefaultTextStyle.of(context).style),
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return tp.width;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme theme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // A phone is 360 wide: the verdict column and the gaps shrink with the
        // page, because a row that overflows on the narrow screen is a row that
        // prints an error stripe where the number should be.
        final bool narrow = c.maxWidth < 420;
        final double gap = narrow ? 8 : 16;
        final double verdictWidth = narrow ? 76 : 104;
        final double noteIndent = narrow ? 10 : 24;
        // A verdict longer than its column is not a column: «مش محسوب» at 1.5
        // on a 360 page broke into one word per line at the far edge, and the
        // row read as a name on the right and a smear on the left. It takes a
        // line of its own under the name instead, and so does a value that is
        // words rather than a number.
        final bool stackVerdict =
            _widthOf(context, verdict) > verdictWidth - 2;
        final bool stackValue = _widthOf(context, value) > c.maxWidth * 0.34;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: stackVerdict ? 8 : 6,
                    child: Text(ltrRefs(name)),
                  ),
                  if (!stackValue) ...<Widget>[
                    SizedBox(width: gap),
                    Expanded(
                      flex: 4,
                      child: Text(
                        _iso(value),
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontFeatures: <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (!stackVerdict) ...<Widget>[
                    SizedBox(width: gap),
                    SizedBox(
                      width: verdictWidth,
                      child: Text(
                        _iso(verdict),
                        textAlign: TextAlign.end,
                        style: verdictColor == null
                            ? null
                            : TextStyle(color: verdictColor),
                      ),
                    ),
                  ],
                ],
              ),
              if (stackValue || stackVerdict)
                Padding(
                  padding: EdgeInsets.only(top: 2, right: noteIndent),
                  // A wrap and not a row: a long number and a long verdict
                  // together are wider than a narrow page, and a row cut the
                  // verdict off at the edge. Wrapping keeps both, and the
                  // number is never elided - a truncated demand is a wrong one.
                  child: Wrap(
                    // The page's own direction, not the card body's: the body
                    // lays numbers out left to right, and a stacked line
                    // starting at the left of an Arabic card reads as a
                    // stray word rather than as the row's answer.
                    //
                    // A Wrap, not a Row: a value and a verdict that together
                    // are wider than the line overflowed by 13 px on the pile
                    // cap's rows, and an overflow stripe is a defect wherever
                    // it lands.
                    textDirection: Directionality.of(context),
                    // Three separate properties, not alternatives: the
                    // alignment orders the main axis, the cross alignment
                    // centres a value against a verdict of a different height,
                    // and the run spacing keeps two stacked lines apart.
                    alignment: WrapAlignment.start,
                    spacing: gap,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (stackValue)
                        Text(
                          _iso(value),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontFeatures: <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      if (stackVerdict)
                        Text(
                          _iso(verdict),
                          style: verdictColor == null
                              ? null
                              : TextStyle(color: verdictColor),
                        ),
                    ],
                  ),
                ),
              if (note != null)
                Padding(
                  padding: EdgeInsets.only(
                    top: 4,
                    right: noteIndent,
                    left: noteIndent,
                  ),
                  // `ltrRefs`, not one isolate around the whole sentence: a
                  // note like «(حد L/360، معادلة 4-76)» wrapped whole takes the
                  // paragraph's right-to-left direction, and inside it `L/360`
                  // printed `360/L` - a ratio the reader takes as its inverse.
                  // `ltrRefs` isolates each Latin run on its own and leaves the
                  // Arabic between them in the paragraph.
                  child: Text(
                    ltrRefs(note!),
                    textAlign: TextAlign.right,
                    style: theme.bodySmall,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
