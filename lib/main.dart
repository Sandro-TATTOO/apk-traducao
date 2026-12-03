import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/task.dart';
import 'screens/conversation_screen.dart';
import 'screens/home_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/tasks_screen.dart';
import 'services/ai_tutor_service.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(TaskAdapter());
  }
  await Hive.openBox<Task>('tasks');
  final prefs = await SharedPreferences.getInstance();

  // Chave de admin via --dart-define=GEMINI_API_KEY=...
  const String adminGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

  runApp(LingoAvatarApp(prefs: prefs, adminGeminiKey: adminGeminiKey));
}

class LingoAvatarApp extends StatelessWidget {
  final SharedPreferences prefs;
  final String adminGeminiKey;

  const LingoAvatarApp({super.key, required this.prefs, required this.adminGeminiKey});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => TaskList()),
        Provider<AiTutorService>(
          create: (_) => AiTutorService(prefs, adminGeminiKey: adminGeminiKey),
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: MaterialApp(
        title: 'LingoAvatar',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: '/',
        routes: {
          '/': (_) => const HomeScreen(),
          '/conversation': (_) => const ConversationScreen(),
          '/tasks': (_) => const TasksScreen(),
          '/progress': (_) => const ProgressScreen(),
        },
      ),
    );
  }
}