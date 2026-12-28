// The reports page: the one place that makes the project's documents.
//
// The tree had every writer and no button: `ReportSet` could build a report and
// `DxfSet` could build the drawings, and no screen called either, so the app an
// engineer holds made no file at all. This page is the caller.
//
// Every card prints its state before it is pressed. A button that is grey with
// nothing beside it is a button the reader takes for a fault in the app; a
// button that says "the project holds no slab, and here is the key that is
// missing" is a button he can fix. The state comes from the same readiness the
// documents are built from, so the sentence on the card and the file that comes
// out cannot disagree.
import 'package:flutter/material.dart';

import '../../dxf/dxf_set.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_from_project.dart';
import '../../painters/model_3d_export.dart';
import '../../engine/input/project/project.dart';
import '../../report/readiness.dart';
import '../../report/report_action.dart';
import '../../report/report_inputs.dart';
import '../../report/report_set.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({Key? key}) : super(key: key);

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  /// Which export is running, or null. One at a time: two share sheets at once
  /// is one file the engineer never sees.
  String? _busy;

  /// What came of the last export, in the platform's own words when it failed.
  String? _said;
  bool _failed = false;

  String _lang(BuildContext context) => context.app.isAr ? 'ar' : 'en';

  Future<void> _save(
    String member,
    String projectName,
    Future<List<int>> Function() build,
    bool share,
  ) async {
    final ReportSaved saved = await ReportAction.save(
      fileName: ReportAction.fileName(member, projectName),
      build: build,
      share: share,
    );
    if (!mounted) return;
    setState(() {
      _said = saved.toString();
      _failed = false;
    });
  }

  Future<void> _exportPdf(Project project) async {
    final String lang = _lang(context);
    final String name = context.tr('Design report', 'تقرير التصميم');
    setState(() {
      _busy = 'pdf';
      _said = null;
    });
    try {
      await _save(
        name,
        project.name,
        () => ReportSet.build(project: project, lang: lang),
        true,
      );
    } on ReportFailure catch (e) {
      // The failure's own words: a report that did not come out is a thing he
      // will try again, and the second attempt is only better if the first said
      // where it stopped.
      if (mounted) setState(() => _said = e.toString());
      if (mounted) setState(() => _failed = true);
    } catch (e) {
      if (mounted) setState(() => _said = '$e');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _exportDxf(Project project) async {
    final String lang = _lang(context);
    setState(() {
      _busy = 'dxf';
      _said = null;
    });
    try {
      // The whole set the register holds, not one plate: the register is the
      // list of what a shop drawing set contains, and an export that walks it
      // cannot hand over a folder that is quietly short. A plate that cannot be
      // drawn is named and the export carries on - the sheet after it is not
      // the missing plate's fault.
      final PlateSetResult set = DxfSet.plateSet(project: project, lang: lang);
      // The words are taken before the first await: the loop writes files, and
      // a context read after an await is a context that may be gone.
      final String wroteWord = context.tr('wrote', 'اتكتبت');
      final String ofWord = context.tr('of', 'من');
      final String platesWord = context.tr('plates', 'لوحة');
      final String closedWord = context.tr('closed', 'مقفولة');
      final String drawingsWord =
          context.tr('building the drawings', 'بناء الرسومات');
      final String noPlate = context.tr(
        'the register holds no plate for this project',
        'السجل مفيهوش لوحة للمشروع ده',
      );
      final List<String> closed = <String>[
        for (final ClosedPlate c in set.closed) '$c',
      ];
      int written = 0;
      for (final DxfSheet sheet in set.sheets) {
        // A plate the composer refused is not written: it opens, it looks
        // right, and the drawing under the title block is at a ratio the block
        // denies. It is named, and the loop moves to the next plate.
        if (sheet.problems.isNotEmpty) {
          closed.add('${sheet.title}: ${sheet.problems.join(' · ')}');
          continue;
        }
        await _save(
          sheet.title,
          project.name,
          () async => sheet.dxf.codeUnits,
          // The first file opens the share sheet; the rest are written beside
          // it, because a share sheet per drawing is a screen the engineer has
          // to dismiss once per sheet.
          written == 0,
        );
        written++;
      }
      if (written == 0) {
        // Nothing was written at all: that is a failure of the export, not a
        // set with some plates closed, and it is said as one.
        throw ReportFailure(
          drawingsWord,
          '(none)',
          closed.isEmpty ? noPlate : closed.join(' · '),
        );
      }
      if (mounted) {
        setState(() {
          _said = '$wroteWord $written $ofWord ${set.accounted} $platesWord'
              '${closed.isEmpty ? '' : ' · $closedWord: ${closed.join(' · ')}'}';
          _failed = closed.isNotEmpty;
        });
      }
    } on ReportFailure catch (e) {
      if (mounted) setState(() => _said = e.toString());
      if (mounted) setState(() => _failed = true);
    } catch (e) {
      if (mounted) setState(() => _said = '$e');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _export3d(Project project, BuildingModel model) async {
    final String name = context.tr('3D view', 'الرسم ثلاثي الأبعاد');
    setState(() {
      _busy = '3d';
      _said = null;
    });
    try {
      final ReportSaved saved = await ReportAction.save(
        fileName: ReportAction.fileName(name, project.name, extension: 'png'),
        build: () => Model3DExport.png(model),
        mimeType: 'image/png',
      );
      if (!mounted) return;
      setState(() {
        _said = saved.toString();
        _failed = false;
      });
    } on ReportFailure catch (e) {
      if (mounted) setState(() => _said = e.toString());
      if (mounted) setState(() => _failed = true);
    } catch (e) {
      if (mounted) setState(() => _said = '$e');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final String lang = app.isAr ? 'ar' : 'en';
    final ReportInputs read =
        project == null ? const ReportInputs() : ReportInputs.of(project);
    // One readiness for both documents: they carry the same members from the
    // same reading of the project.
    final DocumentReadiness ready = ReportSet.readiness(read, lang: lang);
    final bool hasProject = project != null;
    // The 3D view's own reading of the project, the same one the 3D screen
    // draws: a model that is not the picture on the screen is a second building.
    final BuildingModel? model = modelFor3D(project);

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: <Widget>[
          Text(
            context.tr('Reports', 'التقارير'),
            style: ts(context, size: 22, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            hasProject
                ? project.name
                : context.tr('No project is open', 'مفيش مشروع مفتوح'),
            style: ts(context, size: 13, color: t.muted),
          ),
          const SizedBox(height: 16),
          if (_said != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _said!,
                key: const Key('reports-said'),
                style: ts(
                  context,
                  size: 12,
                  color: _failed ? t.rose : t.muted,
                ),
              ),
            ),
          SectionCard(
            title: context.tr('Project report', 'تقرير المشروع'),
            subtitle: context.tr(
              'One PDF: the cover, the index, and a sheet for every element the '
              'project can supply',
              'PDF واحد: الغلاف والفهرس وورقة لكل عنصر المشروع بيديه',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _State(
                  ready: ready,
                  enabled: hasProject && ready.canExport,
                  nothing: context.tr(
                    'Open a project and compute an element, and the report is '
                    'made from its own numbers',
                    'افتح مشروع واحسب عنصر، والتقرير يتعمل من أرقامه هو',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('export-pdf'),
                  onPressed: hasProject && ready.canExport && _busy == null
                      ? () => _exportPdf(project)
                      : null,
                  icon: _busy == 'pdf'
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(context.tr('Export the report', 'تصدير التقرير')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: context.tr('Shop drawings', 'الرسومات التنفيذية'),
            subtitle: context.tr(
              'One DXF per element, drawn from the same numbers the report '
              'prints',
              'DXF لكل عنصر، مرسوم من نفس الأرقام اللي التقرير بيطبعها',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _State(
                  ready: ready,
                  enabled: hasProject && ready.canExport,
                  nothing: context.tr(
                    'Open a project and compute an element, and its drawing is '
                    'made from its own numbers',
                    'افتح مشروع واحسب عنصر، ورسمته تتعمل من أرقامه هو',
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('export-dxf'),
                  onPressed: hasProject && ready.canExport && _busy == null
                      ? () => _exportDxf(project)
                      : null,
                  icon: _busy == 'dxf'
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.architecture_outlined, size: 18),
                  label: Text(context.tr('Export the drawings', 'تصدير الرسومات')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: context.tr('3D view', 'الرسم ثلاثي الأبعاد'),
            subtitle: context.tr(
              'The building as the model holds it, on the model screen',
              'المبنى زي ما الموديل شايله، في شاشة الموديل',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The reason is on the card and not only in the disabled button:
                // a grey button with nothing beside it reads as a fault.
                Text(
                  model == null
                      ? context.tr(
                          'the building needs its geometry before it can be drawn',
                          'المبنى محتاج هندسته قبل ما يترسم',
                        )
                      : context.tr(
                          'A4 landscape at 200 dpi, drawn by the same painter '
                          'the model screen draws with.',
                          'A4 عرضي على 200 dpi، بنفس الرسّام اللي شاشة الموديل '
                          'بترسم بيه.',
                        ),
                  key: const Key('export-3d-why'),
                  style: ts(
                    context,
                    size: 12,
                    color: model == null ? t.faint : t.muted,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('export-3d'),
                  onPressed: hasProject && model != null && _busy == null
                      ? () => _export3d(project, model)
                      : null,
                  icon: _busy == '3d'
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.view_in_ar_outlined, size: 18),
                  label: Text(context.tr('Export the 3D view', 'تصدير الرسم 3D')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What a card says before it is pressed: what the document will carry, and the
/// keys it is waiting for.
class _State extends StatelessWidget {
  const _State({
    required this.ready,
    required this.enabled,
    required this.nothing,
  });

  final DocumentReadiness ready;
  final bool enabled;
  final String nothing;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<String> lines = <String>[];
    if (enabled) {
      for (final String module in ready.ready) {
        lines.add(
          context.app.isAr
              ? 'بيشيل: ${_moduleArabic(module)}'
              : 'Carries: ${DocumentReadiness.moduleTitle(module)}',
        );
      }
      for (final MapEntry<String, String> e in ready.absent.entries) {
        if (e.value.isEmpty) continue;
        lines.add(e.value);
      }
    } else {
      lines.add(nothing);
      for (final MapEntry<String, String> e in ready.absent.entries) {
        if (e.value.isEmpty) continue;
        lines.add(e.value);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final String line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              line,
              style: ts(
                context,
                size: 12,
                color: enabled ? t.muted : t.faint,
              ),
            ),
          ),
      ],
    );
  }

  /// The module's name in Arabic, for the line that says what the document
  /// carries. The dictionary's own words, not a second spelling.
  static String _moduleArabic(String module) => switch (module) {
        'slab' => 'بلاطة',
        'beams' => 'كمرة',
        'columns' => 'عمود',
        'footings' => 'قاعدة',
        _ => module,
      };
}
