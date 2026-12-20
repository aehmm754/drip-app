import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// مشاركة نص (واتساب وغيره).
Future<void> shareText(String text, {String? subject}) async {
  await SharePlus.instance.share(ShareParams(text: text, subject: subject));
}

/// يحفظ البيانات كملف مؤقت ثم يشاركه.
Future<void> shareBytesAsFile(
  Uint8List bytes,
  String fileName,
  String mimeType, {
  String? text,
  String? subject,
}) async {
  final Directory dir = await getTemporaryDirectory();
  final File file = File(p.join(dir.path, fileName));
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[XFile(file.path, mimeType: mimeType)],
      text: text,
      subject: subject,
    ),
  );
}
