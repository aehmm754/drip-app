import 'package:flutter/material.dart';

import 'app.dart';
import 'data/database.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppController controller = AppController(AppDatabase.instance);
  try {
    await controller.init();
  } catch (_) {
    // نكمل بالقيم الافتراضية إذا تعذرت قراءة الإعدادات.
  }
  runApp(MakbasApp(controller: controller));
}
