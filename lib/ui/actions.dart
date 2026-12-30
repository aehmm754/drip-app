import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/share.dart';
import '../data/models.dart';
import '../export/reports.dart';
import '../export/texts.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../voice/command_parser.dart';
import 'dialogs.dart';
import 'entry_form.dart';
import 'voice_sheet.dart';

/// يفتح شاشة عملية جديدة/تعديل، ويعرض رسالة مع «تراجع».
Future<void> openEntryForm(
  BuildContext context, {
  Entry? editing,
  EntryType? type,
  String? party,
  EntryDraft? draft,
}) async {
  final NavigatorState nav = Navigator.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final AppController controller = AppScope.read(context);
  final FormResult? result = await nav.push<FormResult>(
    MaterialPageRoute<FormResult>(
      fullscreenDialog: editing == null,
      builder: (BuildContext _) => EntryFormScreen(
        editing: editing,
        draft: draft,
        initialType: type,
        initialParty: party,
      ),
    ),
  );
  if (result == null) return;
  if (result.action == FormAction.retryVoice) {
    if (context.mounted) await startVoiceEntry(context);
    return;
  }
  final Entry? e = result.entry;
  if (e == null) return;
  messenger.hideCurrentSnackBar();
  switch (result.action) {
    case FormAction.created:
      messenger.showSnackBar(
        SnackBar(
          content: Text('تم التسجيل: ${entrySentence(e)}'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              if (e.id != null) {
                await controller.database.deleteEntry(e.id!);
                controller.dataChanged();
              }
            },
          ),
        ),
      );
      break;
    case FormAction.updated:
      messenger.showSnackBar(const SnackBar(content: Text('تم حفظ التعديل')));
      break;
    case FormAction.deleted:
      messenger.showSnackBar(
        SnackBar(
          content: const Text('تم حذف العملية'),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () async {
              await controller.database.insertEntry(e);
              controller.dataChanged();
            },
          ),
        ),
      );
      break;
    case FormAction.retryVoice:
      break;
  }
}

/// التسجيل بالصوت: احكي ← شوف شو فهم ← موافق.
Future<void> startVoiceEntry(BuildContext context, {bool typing = false}) async {
  final AppController controller = AppScope.read(context);
  final List<String> names = await controller.database.partyNames();
  if (!context.mounted) return;
  final List<String> phrases = <String>[
    ...names.take(60),
    'سلمت',
    'قبضت',
    'استلمت',
    'بعت',
    'بلوك',
    'هوردي',
    'شمينتو',
    'بحص',
    'مازوت',
    'يومية',
    'نقلة',
    'مليون',
    'ألف',
  ];
  final List<String>? alts = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext _) => VoiceSheet(phrases: phrases, startTyping: typing),
  );
  if (alts == null || alts.isEmpty || !context.mounted) return;
  final EntryDraft draft = CommandParser(knownParties: names).parseBest(alts);
  await openEntryForm(context, draft: draft);
}

/// مشاركة عملية واحدة: PDF (فاتورة / سند) أو نص واتساب.
Future<void> shareEntry(BuildContext context, Entry e) async {
  final bool isSale = e.type == EntryType.sale;
  final String? choice = await showModalBottomSheet<String>(
    context: context,
    builder: (BuildContext ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(entrySentence(e),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: AppColors.muted)),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.danger),
            title: Text(isSale ? 'فاتورة PDF للزبون' : 'سند PDF'),
            onTap: () => Navigator.pop(ctx, 'pdf'),
          ),
          if (isSale)
            ListTile(
              leading: const Icon(Icons.insights_rounded, color: AppColors.inn),
              title: const Text('كشف داخلي PDF (مع الكلفة والربح)'),
              onTap: () => Navigator.pop(ctx, 'internal'),
            ),
          ListTile(
            leading: const Icon(Icons.chat_outlined, color: AppColors.inn),
            title: const Text('نص واتساب'),
            onTap: () => Navigator.pop(ctx, 'text'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  try {
    if (choice == 'text') {
      await shareText(buildEntryText(e), subject: 'مكبس الصحن - ${e.type.title}');
      return;
    }
    final Uint8List bytes = isSale
        ? await buildSaleInvoicePdf(e, internal: choice == 'internal')
        : await buildReceiptPdf(e);
    final String name = isSale
        ? (choice == 'internal' ? 'makbas_sale_internal_${e.id ?? 0}.pdf' : 'makbas_invoice_${e.id ?? 0}.pdf')
        : 'makbas_${e.type.key}_${e.id ?? 0}.pdf';
    await shareBytesAsFile(bytes, name, 'application/pdf', subject: 'مكبس الصحن - ${e.type.title}');
  } catch (err) {
    if (context.mounted) showSnack(context, 'تعذرت المشاركة: $err');
  }
}
