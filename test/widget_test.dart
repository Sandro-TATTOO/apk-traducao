// Basic widget test for LingoAvatar.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:leitor_pdf/main.dart';

void main() {
  testWidgets('App renders home screen', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(LingoAvatarApp(prefs: prefs, adminGeminiKey: ''));

    // Home screen title is rendered.
    expect(find.text('LingoAvatar'), findsOneWidget);
    expect(find.text('Conversar'), findsOneWidget);
    expect(find.text('Tarefas'), findsOneWidget);
    expect(find.text('Progresso'), findsOneWidget);
  });
}