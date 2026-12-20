import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

/// نافذة تأكيد. ترجع true عند الموافقة.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = 'تأكيد',
  bool destructive = false,
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) {
      return AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text(message, style: const TextStyle(height: 1.5)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? AppColors.danger : AppColors.navy,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmText),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// نافذة إدخال نص قصير (إضافة/تعديل اسم). ترجع النص أو null عند الإلغاء.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  String initial = '',
  String label = 'الاسم',
  String confirmText = 'حفظ',
}) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) {
      return _TextPromptDialog(
        title: title,
        initial: initial,
        label: label,
        confirmText: confirmText,
      );
    },
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.initial,
    required this.label,
    required this.confirmText,
  });

  final String title;
  final String initial;
  final String label;
  final String confirmText;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (String _) => _submit(),
        style: const TextStyle(fontSize: 18),
        decoration: fieldDecoration(label: widget.label, icon: Icons.person_outline),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.navy,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 15)),
        behavior: SnackBarBehavior.floating,
      ),
    );
}
