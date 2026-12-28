import 'package:flutter/material.dart';

import '../l10n/localization_context.dart';

/// Asks for a whole number. Null when cancelled, 0 when left empty.
Future<int?> askNumber(BuildContext context, {required String title, required String hint, int? initial}) async {
  final controller = TextEditingController(text: initial?.toString() ?? '');
  int read() => int.tryParse(controller.text.trim()) ?? 0;
  final number = await showDialog<int>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(helperText: hint, helperMaxLines: 3),
        onSubmitted: (_) => Navigator.of(dialog).pop(read()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(), child: Text(context.tr('common.cancel'))),
        FilledButton(onPressed: () => Navigator.of(dialog).pop(read()), child: Text(context.tr('common.save'))),
      ],
    ),
  );
  // Not before the dialog is gone: it still uses it while closing.
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  return number;
}
