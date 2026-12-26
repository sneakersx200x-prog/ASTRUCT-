// The reports page: what the engineers sent, in the order they sent it.
//
// It is the one place a batch leaves the app. The export is two files of the
// same batch - one JSON a program reads, one text a person reads - because the
// work list is made from the JSON and the argument about it is had over the
// text. Both carry the same schema line, so a report found on its own can still
// say which version wrote it.
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../design/sheet_scaffold.dart';
import '../guide_steps.dart' show guideText;
import '../report/report_action.dart';
import 'feedback_entry.dart';
import 'feedback_store.dart';

/// The reports a delete may take: exactly the ones the last export carried.
///
/// A report written while the export was running is not in the file the
/// engineer sent, so it is not his to lose. Pure and separate, because this is
/// the rule that decides whether his data survives.
List<FeedbackEntry> reportsToDelete(
  List<FeedbackEntry> reports,
  Set<String> exported,
) => [
  for (final r in reports)
    if (exported.contains(r.id)) r,
];

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, this.store});

  final FeedbackStore? store;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  late final FeedbackStore _store = widget.store ?? FeedbackStore();
  List<FeedbackEntry>? _reports;
  String? _error;
  bool _exporting = false;

  /// The ids that were on the page when the batch was last exported. The delete
  /// button removes exactly those: a report written while the export was
  /// running is not in the file the engineer sent, so it is not his to lose.
  Set<String>? _exported;

  /// How many reports are worth a word to the engineer.
  ///
  /// Not a cap: nothing is deleted here. His reports are the product's own
  /// data, and a silent cut loses them. Past this number the page says the
  /// count, offers the export, and offers to delete what was exported - and he
  /// decides.
  ///
  /// Measured, not guessed: one report with forty lines of the screen and
  /// thirty log lines is 4.8 KB of JSON, so two hundred of them are under a
  /// megabyte. The picture is what makes the folder grow: a screenshot is
  /// 150-360 KB once encoded, so two hundred reports with pictures are 30-45
  /// megabytes - which is the reason the word is worth saying at all.
  static const int manyReports = 200;

  @override
  void initState() {
    super.initState();
    // After the first frame: the page opens at once and the list arrives, which
    // is the difference between a screen and a screen that looks stuck.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final list = await _store.all();
      if (!mounted) return;
      setState(() => _reports = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  Future<void> _export(List<FeedbackEntry> reports) async {
    setState(() => _exporting = true);
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(RegExp(r'[^0-9]'), '')
        .substring(0, 12);
    String? jsonPath, textPath, failure;
    try {
      final json = await ReportAction.save(
        fileName: 'ASTRUCT-feedback-$stamp.json',
        build: () async => utf8.encode(FeedbackEntry.batchJson(reports)),
        share: false,
        requireProject: false,
      );
      jsonPath = json.path;
      final text = await ReportAction.save(
        fileName: 'ASTRUCT-feedback-$stamp.txt',
        build: () async => utf8.encode(FeedbackEntry.batchText(reports)),
        requireProject: false,
      );
      textPath = text.path;
      _exported = {for (final r in reports) r.id};
    } catch (e) {
      failure = '$e';
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    final ar = AppState.instance.language == 'ar';
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          failure != null
              ? (ar ? 'التصدير وقف: $failure' : 'The export stopped: $failure')
              : (ar ? 'اتصدّر: $jsonPath' : 'Exported: $jsonPath\n$textPath'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppState.instance.language == 'ar';
    String t(String en, String arText) => ar ? arText : en;
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.62);
    const arabic = ['NotoSansArabic'];
    TextStyle style(double size, Color colour, {FontWeight? weight}) =>
        TextStyle(
          fontFamily: 'Manrope',
          fontFamilyFallback: arabic,
          fontSize: size,
          height: 1.45,
          color: colour,
          fontWeight: weight,
        );
    final reports = _reports;
    return SheetScaffold(
      title: t('Reports', 'البلاغات'),
      subtitle: t(
        'REPORTS / WHAT THE ENGINEERS SENT',
        'البلاغات / اللي المهندسين بعتوه',
      ),
      stateWord: reports == null ? null : '${reports.length}',
      stateColor: scheme.primary,
      tabs: const [],
      tabIndex: 0,
      onTab: (_) {},
      children: [
        Text(
          t(
            'A report is a file on this phone. Nothing was sent anywhere, and '
                'nothing will be: export the batch and send it yourself.',
            'البلاغ ملف على الموبايل. مفيش حاجة اتبعتت ولا هتتبعت: صدّر الدفعة '
                'وابعتها بنفسك.',
          ),
          style: style(10.5, muted),
        ),
        const SizedBox(height: 10),
        if (reports != null && reports.length > manyReports) ...[
          _manyReportsBanner(reports, t, style, scheme),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            // One export button on the page, not two: past the threshold the
            // banner carries it, and a second one under it is the same action
            // asking twice.
            if (reports == null || reports.length <= manyReports) ...[
              FilledButton.icon(
                onPressed: reports == null || reports.isEmpty || _exporting
                    ? null
                    : () => _export(reports),
                icon: const Icon(Icons.ios_share, size: 16),
                label: Text(
                  _exporting
                      ? t('Exporting…', 'بيصدّر…')
                      : t('Export all', 'صدّر الكل'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(kFeedbackSchema, style: style(9, muted)),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Text(
            t('The list did not load: $_error', 'القائمة مفتحتش: $_error'),
            style: style(10.5, scheme.error),
          ),
        if (reports != null && reports.isEmpty)
          Text(
            t(
              'No reports yet. The flag in the top bar of any screen makes one.',
              'مفيش بلاغات لسه. علم في شريط أي شاشة بيعمل واحد.',
            ),
            style: style(11, muted),
          ),
        for (final r in reports ?? const <FeedbackEntry>[])
          _reportCard(r, t, style, muted, scheme),
      ],
    );
  }

  /// The page when it holds more reports than a person reads. It says the
  /// number, offers the export and offers to delete what the export carried.
  /// The app never deletes on its own.
  Widget _manyReportsBanner(
    List<FeedbackEntry> reports,
    String Function(String, String) t,
    TextStyle Function(double, Color, {FontWeight? weight}) style,
    ColorScheme scheme,
  ) {
    final exported = _exported;
    final canDelete = exported != null && exported.isNotEmpty && !_exporting;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, size: 14, color: scheme.error),
              const SizedBox(width: 6),
              Expanded(
                child: guideText(
                  t(
                    'You have ${reports.length} reports. Export them and '
                        'delete the old ones.',
                    'عندك ${reports.length} بلاغ. صدّرهم وامسح القديم.',
                  ),
                  style(11, scheme.error, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          guideText(
            t(
              'Nothing is deleted by itself: the delete button removes only the '
                  'reports the last export carried.',
              'مفيش حاجة بتتمسح لوحدها: زرار المسح بيشيل البلاغات اللي كانت '
                  'في آخر تصدير بس.',
            ),
            style(9.5, scheme.onSurface.withValues(alpha: 0.62)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _exporting ? null : () => _export(reports),
                icon: const Icon(Icons.ios_share, size: 15),
                label: Text(t('Export all', 'صدّر الكل')),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: canDelete ? () => _deleteExported(reports, t) : null,
                icon: const Icon(Icons.delete_outline, size: 15),
                label: Text(t('Delete exported', 'امسح اللي اتصدّر')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Deletes the reports the last export carried, after asking.
  Future<void> _deleteExported(
    List<FeedbackEntry> reports,
    String Function(String, String) t,
  ) async {
    final ids = _exported;
    if (ids == null || ids.isEmpty) return;
    final doomed = reportsToDelete(reports, ids);
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          t('Delete the exported reports?', 'تمسح البلاغات المصدَّرة؟'),
        ),
        content: Text(
          t(
            '${doomed.length} reports leave this phone. The exported files are '
                'not touched, and this cannot be undone.',
            '${doomed.length} بلاغ هيمشوا من الموبايل. ملفات التصدير مش بتتلمس، '
                'وده مش بيترجع.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t('Keep them', 'سيبهم')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t('Delete', 'امسح')),
          ),
        ],
      ),
    );
    if (agreed != true) return;
    for (final r in doomed) {
      await _store.remove(r);
    }
    if (!mounted) return;
    setState(() => _exported = null);
    await _load();
  }

  Widget _reportCard(
    FeedbackEntry r,
    String Function(String, String) t,
    TextStyle Function(double, Color, {FontWeight? weight}) style,
    Color muted,
    ColorScheme scheme,
  ) {
    final note = r.note;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.onSurface.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.screen.isEmpty ? '(no screen)' : r.screen,
                  style: style(12, scheme.onSurface, weight: FontWeight.w700),
                ),
              ),
              // Through guideText: a date and a time beside an Arabic label
              // are exactly the mixed run that reads backwards without it.
              guideText(
                '${r.at.year}-${r.at.month.toString().padLeft(2, '0')}-'
                '${r.at.day.toString().padLeft(2, '0')} '
                '${r.at.hour.toString().padLeft(2, '0')}:'
                '${r.at.minute.toString().padLeft(2, '0')}',
                style(9.5, muted),
              ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: guideText(note, style(11, scheme.onSurface)),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: guideText(
              'v${r.version} (build ${r.build}) · ${r.language} · '
              '${r.shown.length} ${t('lines', 'سطر')}'
              '${r.shot == null ? '' : ' · ${t('picture', 'صورة')}'}',
              style(9.5, muted),
            ),
          ),
        ],
      ),
    );
  }
}
