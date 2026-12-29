// The chat Stailo lives in: bubbles, a mark, and four kinds of answer.
//
// It is a chat in shape and not in freedom. The question is the reader's own,
// the answer is one of four, and every number in an answer came out of the
// design that is open. Nothing here composes a sentence: the replies are
// built in stailo.dart and stailo_router.dart, and this file draws them.
import 'package:flutter/material.dart';

import '../engine/results/checks_for_model.dart';
import '../state/app_state.dart';
import 'stailo.dart';
import 'stailo_mark.dart';
import 'stailo_router.dart';
import 'stailo_strings.dart';

/// One bubble.
class _Turn {
  _Turn.user(this.text) : reply = null, sheet = null;
  _Turn.stailo(this.reply)
      : text = '',
        sheet = null;
  _Turn.why(ElementCheck row)
      : text = '',
        reply = null,
        sheet = WhyNumberSheet.of(row);

  final String text;
  final StailoReply? reply;
  final WhyNumberSheet? sheet;

  bool get isUser => text.isNotEmpty && reply == null && sheet == null;
}

class StailoScreen extends StatefulWidget {
  const StailoScreen({super.key});

  @override
  State<StailoScreen> createState() => _StailoScreenState();
}

class _StailoScreenState extends State<StailoScreen> {
  final List<_Turn> _turns = <_Turn>[];
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  StailoWorld? _world;
  int? _key;

  /// The world this question is answered from: one reading per change of the
  /// project's values, not one per bubble.
  StailoWorld _worldFor(AppState app) {
    final int key = Object.hash(app.revision.value, app.valueRevision.value);
    if (_world != null && _key == key) return _world!;
    _key = key;
    _world = StailoWorld.read(
      project: app.project,
      model: app.model,
      modelGaps: app.modelGaps,
    );
    return _world!;
  }

  void _ask(String question) {
    final String q = question.trim();
    if (q.isEmpty) return;
    final AppState app = context.app;
    final StailoWorld world = _worldFor(app);
    final StailoReply reply = stailoAnswer(q, world);
    setState(() {
      _turns.add(_Turn.user(q));
      if (reply is WhyReply) {
        // The sheet is the answer to "why this number", and it opens in the
        // bubble as the sheet itself rather than as a sentence about it.
        final ElementCheck row = world.rows.firstWhere(
          (ElementCheck r) => r.elementId == reply.sheet.check.elementId &&
              r.check.nameKey == reply.sheet.check.nameKey,
          orElse: () => world.rows.first,
        );
        _turns.add(_Turn.why(row));
      } else {
        _turns.add(_Turn.stailo(reply));
      }
    });
    _input.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final StailoWorld world = _worldFor(app);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: <Widget>[
            stailoMark(size: kStailoAvatarSmall),
            const SizedBox(width: 10),
            Text(kStailoName),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              children: <Widget>[
                _Bubble(
                  child: Text(sTr("Stailo answers from the app's own numbers")),
                ),
                for (final _Turn turn in _turns) _turnView(turn),
              ],
            ),
          ),
          _Chips(onPick: _ask),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: sTr('type a question'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _ask(_input.text),
                    icon: const Icon(Icons.send),
                    tooltip: sTr('send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _turnView(_Turn turn) {
    if (turn.isUser) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: _Bubble(mine: true, child: Text(turn.text)),
        ),
      );
    }
    if (turn.sheet != null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: _Bubble(
            child: WhySheetBody(sheet: turn.sheet!),
          ),
        ),
      );
    }
    final StailoReply reply = turn.reply!;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: _Bubble(child: _ReplyBody(reply: reply, world: _world!)),
      ),
    );
  }
}

/// The three questions Stailo can be asked, as chips that fill the field.
class _Chips extends StatelessWidget {
  const _Chips({required this.onPick});

  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) {
    final List<String> labels = <String>[
      sTr('why this number'),
      sTr('what is missing'),
      sTr('what makes it pass'),
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: labels.length,
        separatorBuilder: (BuildContext c, int i) => const SizedBox(width: 8),
        itemBuilder: (BuildContext c, int i) => ActionChip(
          label: Text(labels[i]),
          onPressed: () => onPick(labels[i]),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, this.mine = false});

  final Widget child;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mine ? cs.primaryContainer : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }
}

/// One reply, drawn as the thing it is.
class _ReplyBody extends StatelessWidget {
  const _ReplyBody({required this.reply, required this.world});

  final StailoReply reply;
  final StailoWorld world;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    switch (reply) {
      case ClarifyReply(:final List<String> examples):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(reply.headline, style: text.bodyMedium),
            for (final String e in examples)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('· $e', style: text.bodySmall),
              ),
          ],
        );
      case NoDataReply():
        return Text(reply.headline, style: text.bodyMedium);
      case MissingReply(:final List<MissingItem> items):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(reply.headline, style: text.bodyMedium),
            for (final MissingItem item in items)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.name, style: text.bodyMedium),
                    Text(sTrf('where: {0}', <String>[item.where]),
                        style: text.bodySmall),
                    Text(
                      !item.named
                          ? sTr("the engine did not name the field: it says why in the row's own note")
                          : item.holdsTheDesign
                              ? sTr('it holds the whole design: no element is designed until it is entered')
                              : (item.opens == 1
                                  ? sTr('it opens one check')
                                  : sTrf('it opens {0} checks', <String>['${item.opens}'])),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        );
      case WhatIfReply(:final ElementCheck target, :final WhatIfAnswer answer):
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${target.elementLabel((String k, List<String> a) => k)} · ${target.check.name()}',
                style: text.bodyMedium),
            if (answer.nothing)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  target.check.ratio == null
                      ? sTr('I can only measure a row that was computed: this one holds no ratio to move')
                      : sTr('I cannot compute this: none of the values this app can vary moves this row, so I have no number to give'),
                  style: text.bodySmall,
                ),
              )
            else ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  sTrf('changing {0} from {1} to {2}: the ratio goes from {3} to {4}', <String>[
                    answer.best!.label,
                    '${answer.best!.from} ${answer.best!.unit}',
                    '${answer.best!.to} ${answer.best!.unit}',
                    answer.best!.ratioBefore!.toStringAsFixed(2),
                    answer.best!.ratioAfter!.toStringAsFixed(2),
                  ]),
                  style: text.bodyMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  answer.best!.passes
                      ? sTrf('and the row passes at {0}', <String>[
                          '${answer.best!.to} ${answer.best!.unit}',
                        ])
                      : sTrf('and the row is still over the limit at {0}', <String>[
                          '${answer.best!.to} ${answer.best!.unit}',
                        ]),
                  style: text.bodySmall,
                ),
              ),
            ],
          ],
        );
      case WhyReply(:final WhyNumberSheet sheet):
        return WhySheetBody(sheet: sheet);
    }
  }
}

/// The sheet itself: what the row is, the clause and its page, the arithmetic
/// with this project's numbers, and the verdict.
class WhySheetBody extends StatelessWidget {
  const WhySheetBody({super.key, required this.sheet});

  final WhyNumberSheet sheet;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            stailoMark(size: kStailoAvatarSmall),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                sheet.element,
                style: text.titleSmall,
                textAlign: TextAlign.start,
              ),
            ),
            Text(sheet.check.verdict.label(), style: text.labelLarge),
          ],
        ),
        const SizedBox(height: 8),
        for (final WhyLine line in sheet.lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(line.label, style: text.labelSmall),
                Text(line.value, style: text.bodyMedium),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(sTr('the substitution'), style: text.labelSmall),
        Text(sheet.substitution, style: text.bodyMedium),
      ],
    );
  }
}

/// Opens one row's sheet from anywhere a row is shown.
Future<void> showWhySheet(BuildContext context, ElementCheck row) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: WhySheetBody(sheet: WhyNumberSheet.of(row)),
      ),
    ),
  );
}
