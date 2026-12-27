// The deck's card shell: a title, a line under it, an optional corner tag, and
// a rule before the body.
//
// One shell for the five cards that are not the KPI tiles, so their padding,
// radius, title size and rule cannot drift apart. Colours come from the
// palette, never from a literal, so the same card is right in both themes.
import 'package:material_ui/material_ui.dart';

import 'deck_format.dart';
import 'system/tokens.dart';

class DeckPanel extends StatelessWidget {
  const DeckPanel({
    super.key,
    required this.title,
    this.subtitle,
    this.tag,
    this.trailing,
    required this.child,
  });

  final String title;
  final String? subtitle;

  /// The deck's corner tag: "N.T.S.", a limit, a count. A fact about the card,
  /// never a control - a tag that can be tapped reads as a button.
  final String? tag;

  /// A chip row at the card's head, for a card that carries a count.
  final Widget? trailing;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.title(p).copyWith(fontSize: 15),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Type.caption(p),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: Space.sm),
                trailing!,
              ],
              if (tag != null) ...<Widget>[
                const SizedBox(width: Space.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(Radii.control),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    tag!,
                    maxLines: 1,
                    style: Type.caption(p).copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.md),
          Container(height: 1, color: p.border),
          const SizedBox(height: Space.md),
          child,
        ],
      ),
    );
  }
}

/// One line under a drawing: the label at the start, the value at the end, and
/// the rule between them.
///
/// [value] is null when no engine produced it, and the row prints the dash. The
/// row never carries a default of its own: a figure that is not there is a
/// figure the card says it does not have.
class DeckFigureRow extends StatelessWidget {
  const DeckFigureRow({
    super.key,
    required this.label,
    required this.value,
    this.tone,
  });

  final String label;
  final String? value;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.caption(p),
            ),
          ),
          const SizedBox(width: Space.sm),
          Text(
            value ?? kDeckNoValue,
            maxLines: 1,
            style: Type.value(p).copyWith(
              fontSize: 12.5,
              color: value == null ? p.textSecondary : (tone ?? p.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// What a card prints in place of a drawing it cannot draw: one sentence, in
/// the reader's language, naming what is missing. Never an empty frame, which
/// reads as a drawing that failed to load.
class DeckEmptyBody extends StatelessWidget {
  const DeckEmptyBody({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.lg),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: p.border),
      ),
      child: Text(
        text,
        style: Type.caption(p).copyWith(height: 1.5),
      ),
    );
  }
}
