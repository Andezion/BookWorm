import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'app/splash_gate.dart';
import 'core/storage/book_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await BookStorage.open();
  
  storage.clearTemp().ignore();
  storage.trimCache().ignore();

  runApp(
    ProviderScope(
      overrides: [storageProvider.overrideWithValue(storage)],
      child: const SplashGate(child: ReadStuffApp()),
    ),
  );
}
