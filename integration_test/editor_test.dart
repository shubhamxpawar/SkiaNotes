import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:local_notes/data/repositories/sqlite_notes_repository.dart';
import 'package:local_notes/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'the Linux editor keeps typing through block conversions and reopens nested lists',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync(
        'local-notes-native-',
      );
      addTearDown(() => directory.deleteSync(recursive: true));
      final path = directory.uri.resolve('notes.db').toFilePath();
      var repository = SqliteNotesRepository.open(path);
      addTearDown(() => repository.close());

      await tester.pumpWidget(LocalNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(FilledButton, 'New page'));
      await tester.pumpAndSettle();
      final title = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.hintText == 'Page title',
      );
      await tester.enterText(title, 'Field journal');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      const paragraph = 'Field notes 🧪';
      await tester.enterText(find.byType(TextField), '|');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
        'Quote',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: paragraph,
          selection: TextSelection.collapsed(offset: paragraph.length),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Edited just now'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '---');
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '- Parent',
          selection: TextSelection.collapsed(offset: 8),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Parent'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Child');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('◦'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      repository.close();
      repository = SqliteNotesRepository.open(path);
      await tester.pumpWidget(LocalNotesApp(repository: repository));
      await tester.pumpAndSettle();
      expect(find.text(paragraph), findsOneWidget);
      expect(find.text('Child'), findsOneWidget);
      expect(find.text('◦'), findsOneWidget);
    },
  );
}
