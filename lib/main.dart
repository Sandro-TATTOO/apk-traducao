import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';

import 'models/task.dart';
import 'screens/conversation_screen.dart';
import 'screens/home_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/tasks_screen.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(TaskAdapter());
  }
  await Hive.openBox<Task>('tasks');
  runApp(const LingoAvatarApp());
}

class LingoAvatarApp extends StatelessWidget {
  const LingoAvatarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TaskList(),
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