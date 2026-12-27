import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

/// One editable number on a sheet: its label, the field, and its unit.
///
/// The field and the unit are two widgets laid out in the paragraph's own
/// direction, so the number sits on the right of its unit in Arabic and on the
/// left in English. Forcing them into a left-to-right group, as the app did,
/// put the unit first for an Arabic reader.
///
/// The unit comes from the unit map, and an empty field carries none: the hint
/// in an empty field is a refusal - 'not stated' - and a refusal is not a
/// quantity, so 'not stated %' does not read as a measured zero per cent.
/// True when the text carries an Arabic letter: a caption in Arabic is placed by
/// the paragraph, and one that is not needs its own direction or its words come
/// out in the wrong order.
bool _hasArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

class SheetField extends StatelessWidget {
  const SheetField({
    super.key,
    required this.label,
    required this.controller,
    this.unit = '',
    this.hint,
    this.source,
    this.onChanged,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final String unit;
  final String? hint;
  final String? source;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool empty = controller.text.trim().isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tr(label),
                  style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text),
                ),
                if (source != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    tr(source!),
                    textDirection:
                        _hasArabic(tr(source!)) ? null : TextDirection.ltr,
                    style: ts(context, size: 9.5, color: t.faint),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 88,
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              keyboardType: keyboardType ??
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669-]')),
              ],
              textAlign: TextAlign.end,
              // A minus typed into the field is part of the number: the field
              // reads left to right even when the row around it does not.
              textDirection: TextDirection.ltr,
              style: ts(context, size: 14, weight: FontWeight.w600, tnum: true),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: t.surfaceAlt,
                hintText: hint == null ? null : tr(hint!),
                hintStyle: ts(context, size: 11, color: t.faint),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: t.border),
                ),
              ),
            ),
          ),
          if (!empty && unit.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: Text(
                unitOf(unit),
                style: ts(context, size: 11, weight: FontWeight.w500, color: t.muted),
              ),
            ),
        ],
      ),
    );
  }
}
