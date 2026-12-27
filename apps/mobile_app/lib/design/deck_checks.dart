// The deck's design-checks table, fed by the checks the app actually runs.
//
// A row exists only when something computed it: a value, and a limit that comes
// from the code or from the project's own inputs. A check that has not run is
// not a row - a row that only says it cannot be computed is noise where the
// reader is looking for the finding - so the card carries the reason in one
// line instead, and the reason is the engine's own words.
import 'package:material_ui/material_ui.dart';

import '../footing_engine.dart';
import '../l10n.dart';
import 'deck_format.dart';
import 'deck_panel.dart';
import 'results_board.dart';
import 'system/tokens.dart';

class DeckChecks {
  const DeckChecks({required this.rows, this.whyEn, this.whyAr});

  final List<BoardCheck> rows;

  /// Why the table has no rows, in the engine's own words.
  final String? whyEn, whyAr;

  bool get any => rows.isNotEmpty;

  static const DeckChecks none = DeckChecks(rows: <BoardCheck>[]);

  String? why(bool isAr) => isAr ? whyAr : whyEn;

  /// Read from the engines.
  ///
  /// Every argument is an engine's own output and every one is nullable: a
  /// project with no cover entered has no slab minimum, a takeoff that did not
  /// run has no mix, and a footing design that refused has no pad. The row that
  /// would have needed it is absent, and the card says which input it is
  /// waiting for.
  static DeckChecks of({
    double? slabMm,
    double? slabMinMm,
    double? fireHours,
    double? cementKgM3,
    double? minCementKgM3,
    List<FootingResult>? footings,
    String? footingsRefusal,
  }) {
    final List<BoardCheck> rows = <BoardCheck>[];

    if (slabMm != null && slabMm > 0 && slabMinMm != null && slabMinMm > 0) {
      rows.add(
        BoardCheck(
          label: 'Slab thickness',
          note: fireHours == null
              ? null
              : trf('fire period {0} h', <String>[fireHours.toStringAsFixed(0)]),
          value: '${slabMm.round()} mm',
          minLimit: '${slabMinMm.round()} mm',
          utilisation: slabMinMm / slabMm,
        ),
      );
    }

    if (cementKgM3 != null && cementKgM3 > 0 && minCementKgM3 != null && minCementKgM3 > 0) {
      rows.add(
        BoardCheck(
          label: 'Cement in mix',
          note: 'the project\'s own minimum',
          value: '${cementKgM3.round()} kg/m³',
          minLimit: '${minCementKgM3.round()} kg/m³',
          utilisation: minCementKgM3 / cementKgM3,
        ),
      );
    }

    if (footings != null) {
      for (final FootingResult r in footings) {
        rows.add(
          BoardCheck(
            label: r.code,
            note: ltr('${r.puKN.toStringAsFixed(0)} kN · '
                '${(r.sizeBM * r.sizeLM).toStringAsFixed(2)} m²'),
            value: r.utilisation.toStringAsFixed(2),
            maxLimit: '1.00',
            utilisation: r.utilisation,
          ),
        );
      }
    }

    String? whyEn, whyAr;
    if (rows.isEmpty) {
      if (footings == null && footingsRefusal != null) {
        whyEn = footingsRefusal;
        whyAr = footingsRefusal;
      } else if (slabMinMm == null) {
        whyEn = 'no check has run: the project has no cover entered, so the slab minimum is unknown';
        whyAr = 'مفيش فحص اشتغل: المشروع مفيهوش تغطية، فالحد الأدنى للبلاطة مش معروف';
      } else {
        whyEn = 'no check has run on this project yet';
        whyAr = 'لسه مفيش فحص اشتغل على المشروع ده';
      }
    }

    return DeckChecks(rows: rows, whyEn: whyEn, whyAr: whyAr);
  }
}

class DeckChecksCard extends StatelessWidget {
  const DeckChecksCard({super.key, required this.checks, required this.isAr});

  final DeckChecks checks;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final bool ar = isAr;
    int review = 0;
    for (final BoardCheck c in checks.rows) {
      switch (c.resolved) {
        case BoardState.ok:
          break;
        case BoardState.review:
          review++;
        case BoardState.notComputed:
          review++;
      }
    }
    final int fail = checks.rows
        .where((BoardCheck c) => c.utilisation != null && c.utilisation! > 1.0)
        .length;

    return DeckPanel(
      title: ar ? 'فحوصات التصميم' : 'Design checks',
      subtitle: ar
          ? 'الكود المصري 203 / 2025 · مبدئي، مش اعتماد تنفيذي'
          : 'ECP 203 / 2025 · preliminary, not an execution approval',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Chip(
            text: '${ar ? 'مراجعة' : 'Review'} $review',
            colour: p.warning,
            icon: Icons.priority_high_rounded,
          ),
          const SizedBox(width: 5),
          _Chip(
            text: '$fail ${ar ? 'إخفاق' : 'failures'}',
            colour: fail == 0 ? p.success : p.error,
            icon: fail == 0 ? Icons.check_rounded : Icons.close_rounded,
          ),
        ],
      ),
      child: !checks.any
          ? DeckEmptyBody(
              text: checks.why(ar) ??
                  (ar ? 'مفيش فحص اشتغل' : 'no check has run'),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _Head(p: p, isAr: ar),
                Container(height: 1, color: p.border),
                for (final BoardCheck c in checks.rows)
                  _CheckRow(check: c, p: p, isAr: ar),
              ],
            ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.p, required this.isAr});

  final Palette p;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    final TextStyle s = Type.label(p).copyWith(fontSize: 9, letterSpacing: 0.6);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(flex: 5, child: Text(isAr ? 'الفحص' : 'CHECK', style: s)),
          Expanded(
            flex: 3,
            child: Text(
              isAr ? 'الاستخدام' : 'UTILISATION',
              style: s,
              textAlign: TextAlign.end,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 62,
            child: Text(
              isAr ? 'الحالة' : 'STATUS',
              style: s,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check, required this.p, required this.isAr});

  final BoardCheck check;
  final Palette p;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    final double? u = check.utilisation;
    final BoardState st = check.resolved;
    final Color colour = switch (st) {
      BoardState.ok => p.success,
      BoardState.review => p.warning,
      BoardState.notComputed => p.textSecondary,
    };
    // The limit as a word and a number, never as a sign: a "≤" turns over in an
    // Arabic row, and a flipped sign is a wrong answer on the screen.
    final String limit = check.maxLimit != null
        ? '${tr('up to')} ${ltr(check.maxLimit!)}'
        : (check.minLimit != null ? '${tr('at least')} ${ltr(check.minLimit!)}' : kDeckNoValue);
    final String stateWord = switch (st) {
      BoardState.ok => tr('OK'),
      BoardState.review => tr('Review'),
      BoardState.notComputed => tr('not computed'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      tr(check.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body(p).copyWith(fontSize: 12.5),
                    ),
                    if (check.note != null) ...<Widget>[
                      const SizedBox(height: 1),
                      Text(
                        tr(check.note!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Type.caption(p).copyWith(fontSize: 10),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                check.value == null ? kDeckNoValue : tr(check.value!),
                maxLines: 1,
                style: Type.value(p).copyWith(
                  fontSize: 12.5,
                  color: check.computed ? p.textPrimary : p.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 52,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: colour.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(Radii.pill),
                      border: Border.all(color: colour.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      stateWord,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.caption(p).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: colour,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  limit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.caption(p).copyWith(fontSize: 10.5),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 92,
                child: u == null
                    ? const SizedBox.shrink()
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: u.clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: p.border,
                          valueColor: AlwaysStoppedAnimation<Color>(colour),
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 34,
                child: Text(
                  u == null ? kDeckNoValue : '${(u * 100).round()}%',
                  textAlign: TextAlign.end,
                  style: Type.caption(p).copyWith(fontSize: 10.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.colour, required this.icon});

  final String text;
  final Color colour;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: colour.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 10, color: colour),
          const SizedBox(width: 3),
          Text(
            text,
            style: Type.caption(p).copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: colour,
            ),
          ),
        ],
      ),
    );
  }
}
