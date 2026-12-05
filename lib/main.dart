import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/quran_repository.dart';
import 'data/user_store.dart';
import 'services/smart_api.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');

  final store = UserStore();
  await store.init();

  final repository = QuranRepository();
  await repository.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserStore>.value(value: store),
        Provider<QuranRepository>.value(value: repository),
        Provider<SmartApi>(
          create: (_) => SmartApi(),
          dispose: (_, api) => api.dispose(),
        ),
      ],
      child: const TeelawaApp(),
    ),
  );
}
