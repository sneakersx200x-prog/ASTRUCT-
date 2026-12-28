import 'package:flutter/material.dart';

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
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 6, child: Text(_iso(name))),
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
              ),
              if (note != null)
                Padding(
                  padding: EdgeInsets.only(
                    top: 4,
                    right: noteIndent,
                    left: noteIndent,
                  ),
                  child: Text(
                    _iso(note!),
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
