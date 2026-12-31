// The card a project opens with: what it is waiting for, and what each number
// opens once it is typed.
//
// It reads the model and nothing else. The rows come from the checks that say
// "not computed" and carry `needsInput`, so an input appears here the moment a
// row waits on it and leaves the moment that row computes - there is no second
// list of "missing things" that could disagree with the board two cards down.
//
// A row with no place to type it is not printed. A refusal with no exit is a
// dead screen, and the reader cannot tell a defect from a number he has not
// found yet; those ids are reported by `requiredInputsWithoutDoor` instead.
import 'package:flutter/material.dart';

import '../engine/results/required_inputs.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';
import '../widgets/section_card.dart';

class RequiredInputsCard extends StatelessWidget {
  const RequiredInputsCard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    // Three sources, one list: the building's own gaps, the loads the design
    // cannot start without, and the inputs the rows themselves say they wait
    // on. The last one is the engine's own answer and the only one that can
    // name a count.
    final List<RequiredInput> inputs = requiredInputsFor(
      app.checkRows(),
      modelGaps: app.modelGaps,
      designGaps: <String>[for (final String key in app.loadGaps) 'loads.$key'],
    );
    // Nothing missing: no card at all. A card that says "all good" is a card
    // that says nothing, and it takes the room the reader's building needs.
    if (inputs.isEmpty) return const SizedBox.shrink();

    final int checks = inputs.fold<int>(0, (int a, RequiredInput b) => a + b.opens);

    return ValueListenableBuilder<bool>(
      valueListenable: app.requiredCollapsed,
      builder: (BuildContext context, bool collapsed, _) {
        if (collapsed) {
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pressable(
              onTap: () => app.requiredCollapsed.value = false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.keyboard_arrow_down, size: 18, color: t.amber),
                    const SizedBox(width: 4),
                    Text(
                      trf('{0} waiting', <String>['${inputs.length}']),
                      style: ts(context,
                          size: 13, weight: FontWeight.w700, color: t.amber),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: SectionCard(
          title: tr('What the project needs'),
          subtitle: checks == 0
              ? trf('{0} inputs waiting', <String>['${inputs.length}'])
              : trf('{0} inputs waiting · {1} checks waiting on them',
                  <String>['${inputs.length}', '$checks']),
          trailing: IconButton(
            tooltip: tr('Hide'),
            icon: Icon(Icons.keyboard_arrow_up, size: 20, color: t.muted),
            onPressed: () => app.requiredCollapsed.value = true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < inputs.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 18, color: t.border),
                _Row(input: inputs[i]),
              ],
            ],
          ),
        ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.input});

  final RequiredInput input;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;

    // What entering it opens, in the model's own count. A gap in the building
    // itself has no rows to count yet, and says so rather than printing a zero.
    final String opens;
    if (input.blocksBuilding) {
      opens = tr('no check can run without it: the building is not built yet');
    } else if (input.blocksDesign) {
      // A gap that stops the design before it makes a row: there is no count to
      // give it, and the line says so rather than printing a zero.
      opens = tr('no element is designed until it is entered: the beams, the '
          'slabs, the columns and the footings all wait on it');
    } else if (!input.hasDoor) {
      // Named, and no button: the app knows this is missing and knows it has no
      // screen to enter it on. A line that hid that would be a card claiming a
      // project is complete while the design is still refused.
      opens = tr('no screen holds this field yet: the app can name it and '
          'cannot fix it');
    } else if (input.checks.isEmpty) {
      opens = trf('opens {0} checks', <String>['${input.opens}']);
    } else {
      // Which check, and how many. The names are the board's own names for the
      // rows this input holds, so the line reads «Deflection · 7 checks» and
      // the reader knows what he is buying before he types the number.
      final String names = input.checks.length <= 2
          ? input.checks.join(' · ')
          : '${input.checks.take(2).join(' · ')} '
              '+${input.checks.length - 2}';
      opens = trf('{0} · {1} checks', <String>[names, '${input.opens}']);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(input.label,
                  style: ts(context, size: 13.5, weight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(opens, style: ts(context, size: 11.5, color: t.muted, height: 1.35)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // The door. A row is only printed when this exists, so the button is
        // never a button to nowhere.
        if (input.hasDoor)
          TextButton(
            onPressed: () => app.openRequiredInput(input),
            style: TextButton.styleFrom(
              foregroundColor: t.blue,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(tr('Enter'),
                style: ts(context,
                    size: 12.5, weight: FontWeight.w700, color: t.blue)),
          ),
      ],
    );
  }
}
