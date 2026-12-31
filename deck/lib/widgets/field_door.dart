// The door a row presses: the screen opens, and the field it named is on the
// glass in front of the reader.
//
// The required-inputs card sets `AppState.pendingField` and moves to the page
// that holds the field. Without this, the reader lands at the top of a long
// page and scrolls, which is the chore the card was meant to end: a line that
// says «the exposure section» and then leaves him to find it has told him what
// is missing and not where it is.
//
// So the page is wrapped once, in the shell, and this widget walks to the field
// on the frame after the page is built: the first descendant whose key is the
// id the card carries, scrolled into view, with its own focus node asked for a
// cursor. The field is found by the key the screen already puts on it - no
// screen keeps a second list of its fields, and a field that is renamed loses
// its door in one place instead of two.
import 'package:flutter/material.dart';

import '../state/app_state.dart';

class FieldDoorScope extends StatefulWidget {
  const FieldDoorScope({super.key, required this.child});

  final Widget child;

  @override
  State<FieldDoorScope> createState() => _FieldDoorScopeState();
}

class _FieldDoorScopeState extends State<FieldDoorScope> {
  /// One walk per visit. A page that rebuilds does not jump again: the reader
  /// may have scrolled away on purpose.
  bool _walked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _walk());
  }

  Future<void> _walk() async {
    if (_walked || !mounted) return;
    _walked = true;
    final AppState app = context.app;
    final String? key = app.pendingField;
    if (key == null) return;

    // A long page builds its cards as they come into view, so the field may not
    // exist yet on the first frame. The walk is bounded: it tries, and where the
    // field is further down it steps the page along and tries again. A field
    // that is not on this page at all leaves the reader at the top of the page
    // the card named, which is where he was before - never at a guessed place.
    Element? found = _find(key);
    for (int attempt = 0; found == null && attempt < 10 && mounted; attempt++) {
      final ScrollableState? scroll = _firstScrollable();
      final ScrollPosition? position = scroll?.position;
      if (position == null || !position.hasContentDimensions) break;
      final double next = position.pixels + position.viewportDimension * 0.8;
      if (next >= position.maxScrollExtent) {
        if (position.pixels >= position.maxScrollExtent) break;
        position.jumpTo(position.maxScrollExtent);
      } else {
        position.jumpTo(next);
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (!mounted) return;
      found = _find(key);
    }

    if (!mounted) return;
    // Cleared whether or not it was found: a card pressed once must not move the
    // page the next time it is opened.
    app.pendingField = null;
    if (found == null) return;
    await Scrollable.ensureVisible(
      found,
      alignment: 0.2,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    _focus(found);
  }

  /// The first element on this page whose key is the field's id.
  Element? _find(String key) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      final Key? k = e.widget.key;
      if (k is ValueKey<String> && k.value == key) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    final Element root = context as Element;
    root.visitChildren(visit);
    return found;
  }

  ScrollableState? _firstScrollable() {
    ScrollableState? out;
    void visit(Element e) {
      if (out != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        out = e.state as ScrollableState;
        return;
      }
      e.visitChildren(visit);
    }

    final Element root = context as Element;
    root.visitChildren(visit);
    return out;
  }

  /// A field that takes typing gets the cursor. A chip or a dropdown has no
  /// text to type and is left alone: focusing it would put a caret nowhere.
  void _focus(Element field) {
    EditableText? editable;
    void visit(Element e) {
      if (editable != null) return;
      if (e.widget is EditableText) {
        editable = e.widget as EditableText;
        return;
      }
      e.visitChildren(visit);
    }

    field.visitChildren(visit);
    if (field.widget is EditableText) editable = field.widget as EditableText;
    editable?.focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
