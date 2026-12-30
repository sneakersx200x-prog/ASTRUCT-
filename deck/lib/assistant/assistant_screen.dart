// The assistant: one question, answered from the rows the app already made.
//
// It is not a second calculation and it is not a model. The answer is assembled
// from `checksForModel` - the same rows the verification page prints - from the
// bar schedule the designs produced, and from the clause each row states. A
// question the app cannot answer says so, and names what it does hold.

import 'package:flutter/material.dart';

import '../engine/results/check.dart';
import '../engine/results/check_text.dart';
import '../engine/results/checks_for_model.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../widgets/check_row.dart';
import '../widgets/section_card.dart';
import 'assistant_answer.dart';
import 'assistant_index.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, this.index, this.initialQuestion});

  /// Built by a test; the app builds its own from the open project.
  final AssistantIndex? index;
  final String? initialQuestion;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final TextEditingController _q = TextEditingController();
  AssistantIndex? _index;
  AssistantAnswer? _answer;

  @override
  void initState() {
    super.initState();
    _q.text = widget.initialQuestion ?? '';
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  AssistantIndex _indexFor(AppState app) =>
      widget.index ?? (_index ??= AssistantIndex.build(app));

  void _ask(AppState app) {
    final String q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() => _answer = ask(_indexFor(app), q, arabic: isArabic));
  }

  /// The page an element belongs to, so a row can be opened where it came from.
  void _open(AppState app, String elementId, String label) {
    final String l = label.toLowerCase();
    final String nav = l.contains('footing')
        ? 'footings'
        : l.contains('column')
            ? 'columns'
            : l.contains('beam')
                ? 'beams'
                : l.contains('slab')
                    ? 'slab'
                    : '';
    if (nav.isEmpty) return;
    app.setNav(nav);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final AssistantIndex index = _indexFor(app);
    final AssistantAnswer? answer = _answer;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('Assistant'),
          subtitle: tr('Answers from the app\'s own checks, bars and clauses'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _ask(app),
                decoration: InputDecoration(
                  hintText: tr('Ask about a check, a bar row or a clause'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _ask(app),
                icon: const Icon(Icons.search, size: 18),
                label: Text(tr('Ask')),
              ),
              const SizedBox(height: 10),
              Text(
                index.hasProject
                    ? trf('{0} checks · {1} bar rows · {2} clauses cited',
                        <String>[
                          '${index.checks.length}',
                          '${index.steel.length}',
                          '${index.clauses.length}',
                        ])
                    : tr('No project is open'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (index.gaps.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  trf('The app is waiting for: {0}',
                      <String>[index.gaps.join('، ')]),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        if (answer != null) ...<Widget>[
          const SizedBox(height: 14),
          SectionCard(
            title: answer.found ? tr('Answer') : tr('Not in the app'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(answer.text, style: Theme.of(context).textTheme.bodyMedium),
                for (final ElementCheck c in answer.checks) ...<Widget>[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _open(app, c.elementId, c.elementName),
                    child: CheckRow(
                      name: '${c.elementId} · ${c.check.name()}',
                      value: _cells(c.check),
                      verdict: c.check.verdict.label(),
                      note: '${c.check.source.label}'
                          '${c.check.note().isEmpty ? '' : ' — ${c.check.note()}'}',
                    ),
                  ),
                ],
                for (final SteelRow s in answer.steel) ...<Widget>[
                  const SizedBox(height: 8),
                  CheckRow(
                    name: '${s.element} · ${s.member}',
                    value: ltrRefs(s.bars),
                    verdict: s.status,
                  ),
                ],
                for (final MissingRow m in answer.missing) ...<Widget>[
                  const SizedBox(height: 8),
                  CheckRow(
                    name: '${m.element} · ${m.what}',
                    value: m.needsInput.isEmpty ? '' : ltrRefs(m.needsInput),
                    verdict: tr('Missing'),
                    note: m.why,
                  ),
                ],
                for (final ClauseEntry c in answer.clauses) ...<Widget>[
                  const SizedBox(height: 8),
                  CheckRow(
                    name: ltrRefs(c.reference),
                    value: c.page.isEmpty ? '' : ltrRefs(c.page),
                    verdict: trf('{0} rows', <String>['${c.count}']),
                    note: c.sample,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// The value and the limit in one cell, in the app's own formatting: the
  /// demand first, then what it was held to.
  static String _cells(Check c) {
    final CheckText t = CheckText.of(c);
    if (t.limit == kNoCell) return ltrRefs(t.value);
    return ltrRefs('${t.value} / ${t.limit}');
  }
}
