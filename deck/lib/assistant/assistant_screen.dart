// The assistant, as a conversation.
//
// It is not a question box with a result under it: the questions and the answers
// stay on the page, the newest at the bottom, and the next question is read
// against the element the conversation is already about. "والحديد؟" after "ليه
// S1 فشل" is a question about S1, and when nothing is remembered and the
// question cannot be answered without an element, the assistant asks which one
// instead of picking.
//
// Every number in a reply is the app's own row: the same rows the verification
// page prints, the bar schedule the designs produced, and the clause each row
// states.

import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/results/check.dart';
import '../engine/results/check_text.dart';
import '../engine/results/checks_for_model.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/check_row.dart';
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

class _Msg {
  _Msg({required this.fromUser, required this.text, this.answer,
      this.context = const AssistantContext()});
  final bool fromUser;

  /// The question, for his own message; the answer's sentence once it has one.
  String text;
  AssistantAnswer? answer;

  /// What the conversation was about when this question was asked.
  ///
  /// A restored answer is computed later, and it has to be computed against the
  /// same element the question was asked about - not against whatever the last
  /// question left behind.
  final AssistantContext context;

  /// A restored question whose answer has not been computed yet.
  ///
  /// The conversation used to be re-asked in full on open, which is fifty
  /// engine runs before the page draws: the freeze he reports as the app
  /// hanging. The questions come back at once and each answer is computed when
  /// he asks for it.
  bool deferred = false;

  /// A proposal is answered once: the buttons go when the reader says update
  /// or no, and the message keeps the sentence it asked with.
  bool settled = false;
}

class _AssistantScreenState extends State<AssistantScreen> {
  /// Where the conversation is kept: on the project, not in this State.
  ///
  /// A conversation that dies with the page is a conversation he has to have
  /// again: he asks why S1 failed, goes to the drawings to fix it, comes back,
  /// and the answer he was reading is gone. It lives on the project because
  /// that is the thing it is about - another project's checks are not these
  /// checks - and it is written by the same writer the input screens use.
  static const String _threadModule = 'assistant';
  static const String _threadKey = 'thread';

  /// The context each saved question was asked in, one per question.
  static const String _threadContextKey = 'threadContext';

  /// How many questions are kept. The answers are re-read from the app on open,
  /// so what is stored is the questions: a stored answer would be a number from
  /// yesterday printed as today's.
  static const int _threadCap = 50;

  final List<_Msg> _messages = <_Msg>[];
  final List<String> _asked = <String>[];
  final List<AssistantContext> _contexts = <AssistantContext>[];
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  AssistantContext _context = const AssistantContext();
  AssistantIndex? _index;
  bool _opened = false;
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restored) {
      _restored = true;
      _restore(context.app);
    }
    final String? first = widget.initialQuestion;
    if (!_opened && first != null && first.trim().isNotEmpty) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _sendText(first));
    }
  }

  /// The conversation this project already had, back on the page uncomputed.
  ///
  /// The questions are what was saved, and the context each one was asked in is
  /// saved beside it, so a restored follow-up is read against the element it was
  /// about without asking the app anything. Each answer is computed when he taps
  /// it: fifty stored questions are fifty engine runs, and doing them on open is
  /// the page freezing before it draws.
  void _restore(AppState app) {
    final List<String> asked =
        app.project?.strings(_threadModule, _threadKey, const <String>[]) ??
            const <String>[];
    if (asked.isEmpty) return;
    final List<String> contexts =
        app.project?.strings(_threadModule, _threadContextKey, const <String>[]) ??
            const <String>[];
    for (int i = 0; i < asked.length; i++) {
      final AssistantContext before = i == 0
          ? const AssistantContext()
          : _decodeContext(i - 1 < contexts.length ? contexts[i - 1] : '');
      _messages.add(_Msg(fromUser: true, text: asked[i], context: before));
      _messages.add(_Msg(
        fromUser: false,
        text: asked[i],
        context: before,
      )..deferred = true);
      _asked.add(asked[i]);
      _contexts.add(i < contexts.length
          ? _decodeContext(contexts[i])
          : const AssistantContext());
    }
    _context = _contexts.isEmpty ? const AssistantContext() : _contexts.last;
  }

  /// Computes one restored answer, on his tap, and keeps it.
  void _compute(AppState app, _Msg msg) {
    final AssistantReply reply = askInContext(_indexFor(app), msg.text,
        arabic: isArabic, context: msg.context);
    if (!mounted) return;
    setState(() {
      msg
        ..deferred = false
        ..answer = reply.answer
        ..text = reply.answer.text;
    });
  }

  static String _encodeContext(AssistantContext c) =>
      '${c.elementId ?? ''}\u001F${c.kind ?? ''}\u001F${c.clause ?? ''}';

  static AssistantContext _decodeContext(String s) {
    if (s.isEmpty) return const AssistantContext();
    final List<String> parts = s.split('\u001F');
    String? at(int i) => i < parts.length && parts[i].isNotEmpty ? parts[i] : null;
    return AssistantContext(elementId: at(0), kind: at(1), clause: at(2));
  }

  void _saveThread(AppState app) {
    final int from = _asked.length <= _threadCap ? 0 : _asked.length - _threadCap;
    final List<String> kept = List<String>.of(_asked.sublist(from));
    final List<String> contexts = <String>[
      for (final AssistantContext c in _contexts.sublist(
          from < _contexts.length ? from : _contexts.length))
        _encodeContext(c),
    ];
    unawaited(app.writeValue(_threadModule, _threadKey, kept));
    unawaited(app.writeValue(_threadModule, _threadContextKey, contexts));
  }

  /// Starts a new conversation, and says so to the project.
  ///
  /// The old one is not archived: it is the app's record of what it answered,
  /// and a conversation he has finished with is not a document. The button asks
  /// once, because the questions are his own typing and cannot be retyped for
  /// him.
  Future<void> _newThread(AppState app) async {
    setState(() {
      _messages.clear();
      _asked.clear();
      _contexts.clear();
      _context = const AssistantContext();
    });
    await app.writeValue(_threadModule, _threadKey, const <String>[]);
    await app.writeValue(_threadModule, _threadContextKey, const <String>[]);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  AssistantIndex _indexFor(AppState app) {
    if (widget.index != null) return widget.index!;
    final AssistantIndex? kept = _index;
    if (kept != null && !kept.computing) return kept;
    final AssistantIndex built = AssistantIndex.of(app);
    if (!built.computing) _index = built;
    return built;
  }

  void _send(AppState app) => _sendText(_input.text);

  void _sendText(String raw) {
    final String q = raw.trim();
    if (q.isEmpty) return;
    final AppState app = context.app;
    final AssistantReply reply =
        askInContext(_indexFor(app), q, arabic: isArabic, context: _context);
    setState(() {
      _messages.add(_Msg(fromUser: true, text: q));
      _messages.add(_Msg(fromUser: false, text: reply.answer.text, answer: reply.answer));
      _context = reply.context;
      _asked.add(q);
      _contexts.add(reply.context);
      _input.clear();
    });
    _saveThread(app);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
      }
    });
  }

  /// Writes the proposal, or does not.
  ///
  /// The write goes through [AppState.writeValue], the writer the input screens
  /// use: the same `setValue` on the open project, the same revision bump so the
  /// pages that cache a design hear about it, and the same save. Nothing is
  /// written before this call, and the assistant never writes on its own.
  void _settle(AppState app, _Msg msg, bool write) {
    // The card that calls this is drawn only for a message that carries a
    // proposal, so the two are not null here by construction - but a `!` on a
    // stored message is a `!` on something a future path can write without one,
    // and the cost of reading it is two lines.
    final CorrectionProposal? proposal = msg.answer?.proposal;
    if (proposal == null) return;
    final CorrectionProposal p = proposal;
    if (write) {
      // The value lands on the project now and the file is written behind it,
      // which is how the input screens write too: a page that waited for the
      // disk printed the old number until the save came back.
      unawaited(app.writeValue(p.module, p.key, p.value));
      // The index was read off the old design. The next question is read off
      // the new one, which is the whole point of writing.
      if (widget.index == null) _index = null;
    }
    if (!mounted) return;
    setState(() {
      msg.settled = true;
      _messages.add(_Msg(
        fromUser: false,
        text: write
            ? (isArabic
                ? 'اتكتبت: ${p.fieldAr} ${p.toText} ${p.unitAr}. '
                    'الأرقام فوق من التصميم القديم؛ اسأل تاني وهتلاقيها من الجديد.'
                : 'Written: ${p.fieldEn} ${p.toText} ${p.unitEn}. '
                    'The numbers above are from the old design; ask again and they come from the new one.')
            : (isArabic ? 'مفيش حاجة اتكتبت.' : 'Nothing was written.'),
      ));
    });
  }

  /// The page an element belongs to, so a row opens where it came from.
  void _open(AppState app, String label) {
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
    if (nav.isNotEmpty) app.setNav(nav);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final AssistantIndex index = _indexFor(app);
    final AppTokens t = context.tokens;

    return Column(
      children: <Widget>[
        if (_messages.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: <Widget>[
                TextButton.icon(
                  key: const ValueKey<String>('assistant-new-thread'),
                  onPressed: () => _newThread(app),
                  icon: const Icon(Icons.add_comment_outlined, size: 15),
                  label: Text(tr('New conversation'), style: ts(context, size: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: t.muted,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: <Widget>[
              if (_messages.isEmpty) _Opening(index: index),
              for (final _Msg m in _messages) ...<Widget>[
                _Bubble(
                  fromUser: m.fromUser,
                  // A message the assistant says after a write carries no
                  // rows: it is a sentence, and it prints like one.
                  child: m.deferred
                      ? _Deferred(onCompute: () => _compute(app, m))
                      : m.fromUser || m.answer == null
                      ? Text(m.text, style: ts(context, size: 14, color: t.text))
                      : _Reply(
                          answer: m.answer!,
                          onOpen: (String label) => _open(app, label),
                          settled: m.settled,
                          onSettle: m.answer?.proposal == null
                              ? null
                              : (bool write) => _settle(app, m, write),
                        ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        _InputBar(controller: _input, onSend: () => _send(app)),
      ],
    );
  }
}

/// What the assistant says before the first question: what it can answer from,
/// and what the project is missing when it can answer nothing.
///
/// It is the first message of the conversation, not a form above it. The page
/// used to open with a card, a question field and a button; the conversation
/// took its place, and a card that stayed would be a second thing to read
/// before the first thing to do.
class _Opening extends StatelessWidget {
  const _Opening({required this.index});
  final AssistantIndex index;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return _Bubble(
      fromUser: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Assistant'), style: ts(context, size: 18, weight: FontWeight.w700, color: t.text)),
          const SizedBox(height: 6),
          if (index.computing)
            Text(
                tr(context.app.designFailed
                    ? 'the design stopped - the reason is in the log; open the '
                        'project again'
                    : 'computing the design - the answers arrive when it '
                        'lands'),
                style: ts(context, size: 12, color: t.muted))
          else
          Text(
            index.hasProject
                ? trf('{0} checks on this project · {1} bar rows · {2} clauses', <String>[
                    '${index.checks.length}',
                    '${index.steel.length}',
                    '${index.clauses.length}',
                  ])
                : tr('No project is open'),
            style: ts(context, size: 12, color: t.muted),
          ),
          if (index.gaps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(trf('The app is waiting for: {0}', <String>[index.gaps.join('، ')]),
                style: ts(context, size: 12, color: t.muted)),
          ],
          const SizedBox(height: 10),
          Text(
            tr('Ask about a check, a bar row or a clause. Answers come from what the app '
                'computed and from the clauses it cites; a question it cannot answer says so.'),
            style: ts(context, size: 12, color: t.muted),
          ),
        ],
      ),
    );
  }
}

/// A restored answer nobody has asked for yet.
///
/// The question is on the page from the moment it opens; the answer is one tap
/// away and costs one run of the engine, not fifty on open. The line says so
/// rather than showing an empty bubble, because an empty bubble reads as an
/// answer that came back blank.
class _Deferred extends StatelessWidget {
  const _Deferred({required this.onCompute});
  final VoidCallback onCompute;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Text(tr('The answer is not computed yet'),
              style: ts(context, size: 12, color: t.muted)),
        ),
        const SizedBox(width: 6),
        TextButton(
          key: const ValueKey<String>('assistant-compute'),
          onPressed: onCompute,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(0, 28),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(tr('Compute'), style: ts(context, size: 12)),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.fromUser, required this.child});
  final bool fromUser;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Align(
      alignment: fromUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: fromUser ? t.blue.withValues(alpha: 0.12) : t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fromUser ? t.blue.withValues(alpha: 0.35) : t.border),
        ),
        child: child,
      ),
    );
  }
}

class _Reply extends StatelessWidget {
  const _Reply({
    required this.answer,
    required this.onOpen,
    this.onSettle,
    this.settled = false,
  });
  final AssistantAnswer answer;
  final void Function(String label) onOpen;

  /// Null when the message has no proposal, or has already been answered.
  final void Function(bool write)? onSettle;
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(answer.text, style: ts(context, size: 14, color: t.text)),
        for (final ElementCheck c in answer.checks) ...<Widget>[
          const SizedBox(height: 8),
          InkWell(
            onTap: () => onOpen(c.elementName),
            child: CheckRow(
              name: '${c.elementId} · ${c.check.name()}',
              value: _cells(c.check),
              verdict: c.check.verdict.label(),
              // The citation is data; the isolation is the page's. A label
              // that now carries an Arabic word ("البند 2 من 6-2-1-2-3") has to
              // have its Latin fragments isolated one by one, which is what
              // ltrRefs does and what a whole-run isolate cannot.
              note: ltrRefs('${c.check.source.label}'
                  '${c.check.note().isEmpty ? '' : ' — ${c.check.note()}'}'),
            ),
          ),
        ],
        for (final SteelRow s in answer.steel) ...<Widget>[
          const SizedBox(height: 8),
          CheckRow(
            // The schedule's own words, in the page's language: "bottom,
            // short" is a dictionary key, and an Arabic row printed it in
            // English under an Arabic name.
            name: '${s.element} · ${tr(s.member)}',
            value: _barsInPageLanguage(s.bars),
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
        // The write waits for these two buttons. The assistant read a number
        // out of a sentence; the design is the reader's, and the field it
        // heard may not be the field he meant.
        if (answer.proposal != null && onSettle != null && !settled) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              FilledButton(
                onPressed: () => onSettle!(true),
                child: Text(tr('Update')),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => onSettle!(false),
                child: Text(tr('No')),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// The value and the limit in one cell, in the app's own formatting: the
  /// demand first, then what it was held to.
  static String _cells(Check c) {
    final CheckText text = CheckText.of(c);
    if (text.limit == kNoCell) return ltrRefs(text.value);
    return ltrRefs('${text.value} / ${text.limit}');
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.onSend});
  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: tr('Ask about a check, a bar row or a clause'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: onSend,
              icon: const Icon(Icons.send, size: 18),
              label: Text(tr('Ask')),
            ),
          ],
        ),
      ),
    );
  }
}

/// A schedule row's bars, with the position in front of them in the page's
/// language. The schedule writes `bottom, short: 35 × 10 @ 175`, and the
/// position is a dictionary key: an Arabic row printed the English one.
String _barsInPageLanguage(String bars) {
  final int cut = bars.indexOf(': ');
  if (cut <= 0) return ltrRefs(bars);
  return '${tr(bars.substring(0, cut))}: ${ltrRefs(bars.substring(cut + 2))}';
}
