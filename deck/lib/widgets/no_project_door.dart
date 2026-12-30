// The door a page shows when its reason is that no project is open.
//
// Three pages printed «no project is open» and, beside it, a line telling the
// reader to open one - and not one of them offered the door. A page that names
// the fix and does not hand it over sends the reader hunting through a menu for
// a screen the app itself just named, and the hunting is what reads as a broken
// app. The reason and the next step stay each page's own words; the button is
// this one, so the pages cannot drift into three different doors to one room.
//
// The door is the projects page, the same id the bottom bar's own tile opens -
// not a second route into it, and not a dialog that would make a second way of
// creating a project.
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class NoProjectDoor extends StatelessWidget {
  const NoProjectDoor({super.key, this.reason, this.next});

  /// The page's own sentence for why it has nothing to show. Null when the page
  /// has already printed the reason above this widget.
  final String? reason;

  /// What the reader does about it, in the page's own words.
  final String? next;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (reason != null)
          Text(reason!, style: ts(context, size: 12.5, color: t.warn)),
        if (next != null)
          Padding(
            padding: EdgeInsets.only(top: reason == null ? 0 : 4),
            child: Text(next!, style: ts(context, size: 12.5, color: t.muted)),
          ),
        const SizedBox(height: 8),
        // The shape is the stair page's own door (`stair-open-inputs`): one
        // idiom for "this card needs something from another page", rather than a
        // second one invented here. The key is the door's name in the tests, so
        // a test does not pass on a page whose label moved.
        TextButton.icon(
          key: const ValueKey<String>('no-project-door'),
          onPressed: () => context.app.setNav('projects'),
          icon: const Icon(Icons.folder_outlined, size: 18),
          label: Text(tr('Open a project')),
        ),
      ],
    );
  }
}
