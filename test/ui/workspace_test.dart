import 'dart:io';
import 'dart:ui' show AppExitResponse, PointerDeviceKind;

import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skianotes/core/models/note_block.dart';
import 'package:skianotes/data/repositories/sqlite_notes_repository.dart';
import 'package:skianotes/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart';

Finder fieldWithLabel(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  ),
  matching: find.byType(TextField),
);

Finder pageHeading(String title) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.header == true,
  ),
  matching: find.text(title),
);

Future<void> openBlockActionsFromKeyboard(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await tester.pumpAndSettle();
}

void main() {
  late SqliteNotesRepository repository;
  late String databasePath;

  setUp(() {
    final directory = Directory.systemTemp.createTempSync('skianotes-ui-');
    addTearDown(() => directory.deleteSync(recursive: true));
    databasePath = directory.uri.resolve('notes.db').toFilePath();
    repository = SqliteNotesRepository.open(databasePath);
    addTearDown(() => repository.close());
  });

  testWidgets(
    'wide workspace keeps creation in the sidebar and actions above the canvas',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();

      final pageButton = find.widgetWithText(FilledButton, 'New page');
      final row = find.widgetWithText(ListTile, 'Journal');
      final actions = find.byTooltip('Page actions');
      expect(
        find.descendant(of: actions, matching: find.byIcon(Icons.more_horiz)),
        findsOneWidget,
      );
      final block = fieldWithLabel('Paragraph');
      expect(
        tester.getTopLeft(pageButton).dx,
        lessThan(tester.getTopLeft(block).dx),
      );
      expect(
        tester.getTopLeft(pageButton).dy,
        lessThan(tester.getTopLeft(row).dy),
      );
      expect(
        tester.getBottomLeft(actions).dy,
        lessThan(tester.getTopLeft(block).dy),
      );
    },
  );

  testWidgets(
    'creating a page opens an empty title with a New page placeholder',
    (tester) async {
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(FilledButton, 'New page').first);
      await tester.pumpAndSettle();
      final page = repository.listPages().single;
      expect(page.title, 'New page');
      expect(repository.readBlocks(page.id), isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
      final titleField = tester.widget<TextField>(fieldWithLabel('Page title'));
      expect(titleField.controller!.text, isEmpty);
      expect(titleField.decoration!.hintText, 'New page');
      await tester.enterText(fieldWithLabel('Page title'), 'Field journal');
      await tester.pump(const Duration(milliseconds: 500));
      expect(repository.listPages().single.title, 'Field journal');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Field journal'), findsWidgets);
      expect(
        tester
            .widget<TextField>(fieldWithLabel('Paragraph'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      expect(find.byTooltip('Page actions'), findsOneWidget);
      expect(find.text('Create a page to get started.'), findsNothing);
      expect(find.byTooltip('Add block'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
    },
  );

  testWidgets('Ctrl backslash and the navbar button both toggle the library', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Paragraph'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backslash);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Journal'), findsNothing);
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Journal'), findsOneWidget);
  });

  testWidgets('the larger page title reveals its default icon on hover', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      NoteBlock(
        id: 'heading',
        pageId: 'journal',
        position: 0,
        type: BlockType.heading,
        headingLevel: 1,
        runs: const [InlineRun(text: 'Heading')],
      ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    final title = pageHeading('Journal');
    final h1 = tester.widget<TextField>(fieldWithLabel('Heading 1'));
    final button = find.byTooltip('Change page icon');
    final icon = find.byIcon(Icons.emoji_emotions_outlined);
    expect(
      tester.widget<Text>(title).style!.fontSize!,
      inExclusiveRange(h1.style!.fontSize!, h1.style!.fontSize! + 8),
    );
    expect(
      tester.getTopLeft(title).dx - tester.getTopRight(button).dx,
      greaterThanOrEqualTo(8),
    );
    expect(icon, findsNothing);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(title));
    await tester.pumpAndSettle();
    expect(icon, findsOneWidget);
    await mouse.moveTo(tester.getCenter(button));
    await tester.pumpAndSettle();
    expect(icon, findsOneWidget);
    await mouse.moveTo(tester.getRect(title).centerRight + const Offset(16, 0));
    await tester.pumpAndSettle();
    expect(icon, findsNothing);
  });

  testWidgets(
    'searchable emoji and icon grids set the page symbol and survive reopening',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Page actions'));
      await tester.pumpAndSettle();
      expect(find.text('Page icon'), findsNothing);
      expect(find.text('Rename'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Change page icon'));
      await tester.pumpAndSettle();
      expect(find.text('Emojis'), findsOneWidget);
      expect(find.text('Icons'), findsOneWidget);
      Finder symbolSearch() => find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Search symbols',
      );
      await tester.enterText(symbolSearch(), 'rocket');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rocket'));
      await tester.pumpAndSettle();
      final libraryPage = find.widgetWithText(ListTile, 'Journal');
      expect(
        find.descendant(of: libraryPage, matching: find.text('🚀')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      repository.close();
      repository = SqliteNotesRepository.open(databasePath);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byTooltip('Change page icon'),
          matching: find.text('🚀'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: libraryPage, matching: find.text('🚀')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Change page icon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Icons'));
      await tester.pumpAndSettle();
      await tester.enterText(symbolSearch(), 'star');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Star'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Journal'),
          matching: find.byIcon(Icons.star_outline),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'selecting and renaming a page updates the document and library',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      await tester.tap(pageHeading('Journal'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Page title'), 'Field journal');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ListTile, 'Field journal'), findsOneWidget);
      expect(pageHeading('Field journal'), findsOneWidget);
      expect(find.text('Journal'), findsNothing);
    },
  );

  testWidgets(
    'appearance from Page actions changes only that page and survives reopening',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.utc(2026);
      repository.createPage(id: 'journal', title: 'Journal', now: now);
      repository.createPage(id: 'reading', title: 'Reading', now: now);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      final field = fieldWithLabel('Paragraph');
      final originalWidth = tester.getSize(field).width;
      final originalSize = Theme.of(tester.element(field))
          .textTheme
          .bodyLarge!
          .fontSize!;
      await tester.tap(find.byTooltip('Page actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance and layout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mono'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Small text'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Full width'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.getSize(field).width, greaterThan(originalWidth));
      final style = Theme.of(tester.element(field)).textTheme.bodyLarge!;
      expect(style.fontFamily, 'monospace');
      expect(style.fontSize, closeTo(originalSize * .90, .01));
      await tester.tap(find.widgetWithText(ListTile, 'Reading'));
      await tester.pumpAndSettle();
      expect(tester.getSize(field).width, originalWidth);
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      repository.close();
      repository = SqliteNotesRepository.open(databasePath);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.pumpAndSettle();
      expect(tester.getSize(field).width, greaterThan(originalWidth));
      expect(
        Theme.of(tester.element(field)).textTheme.bodyLarge!.fontFamily,
        'monospace',
      );
    },
  );

  testWidgets('creating a child expands its parent and allows collapsing it', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New child page'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Page title'), 'Observations');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Observations'), findsOneWidget);
    await tester.tap(find.byTooltip('Collapse Journal'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Observations'), findsNothing);
    expect(pageHeading('Observations'), findsOneWidget);
  });

  testWidgets(
    'the page action creates a New page child and the breadcrumb opens its parent',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Page actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New child page'));
      await tester.pumpAndSettle();
      expect(
        repository
            .listPages()
            .singleWhere((page) => page.parentId == 'journal')
            .title,
        'New page',
      );
      await tester.enterText(fieldWithLabel('Page title'), 'Observations');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Observations'), findsOneWidget);
      expect(pageHeading('Observations'), findsOneWidget);

      final breadcrumb = find.widgetWithText(TextButton, 'Journal');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(breadcrumb));
      await tester.pumpAndSettle();
      await tester.tap(breadcrumb);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(pageHeading('Journal'), findsOneWidget);
    },
  );

  testWidgets('reopening the workspace restores the last page selection', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.createPage(id: 'reading', title: 'Reading', now: now);

    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Reading'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();

    expect(pageHeading('Reading'), findsOneWidget);
    expect(pageHeading('Journal'), findsNothing);
  });

  testWidgets('moving a page nests it under the chosen library page', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'projects', title: 'Projects', now: now);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to another page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projects').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Collapse Projects'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Journal'), findsNothing);
    expect(pageHeading('Journal'), findsOneWidget);
  });

  testWidgets('moving a root page up changes the visible order', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'first', title: 'First', now: now);
    repository.createPage(id: 'second', title: 'Second', now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    final first = find.widgetWithText(ListTile, 'First');
    final second = find.widgetWithText(ListTile, 'Second');
    await tester.tap(second);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move up'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(second).dy, lessThan(tester.getTopLeft(first).dy));
  });

  testWidgets('sidebar favourites collapse and survive reopening', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();
    final rows = find.widgetWithText(ListTile, 'Journal');
    final actions = find.byTooltip('Actions for Journal').hitTestable();
    expect(actions, findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(rows));
    await tester.pumpAndSettle();
    await tester.tap(actions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to favourites'));
    await tester.pumpAndSettle();

    expect(find.text('Remove from favourites'), findsOneWidget);
    expect(rows, findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    final favourites = find.text('Favourites');
    expect(
      tester.getTopLeft(favourites).dy,
      lessThan(tester.getTopLeft(find.text('Pages')).dy),
    );
    await mouse.moveTo(const Offset(450, 500));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_more), findsNothing);
    await mouse.moveTo(tester.getCenter(favourites));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    await tester.tap(favourites);
    await tester.pumpAndSettle();
    expect(rows, findsOneWidget);
    await tester.tap(favourites);
    await tester.pumpAndSettle();
    expect(rows, findsNWidgets(2));

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();
    expect(rows, findsNWidgets(2));

    await mouse.moveTo(tester.getCenter(rows.last));
    await tester.pumpAndSettle();
    await tester.tap(actions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from favourites'));
    await tester.pumpAndSettle();
    expect(find.text('Add to favourites'), findsOneWidget);
    expect(favourites, findsNothing);
    expect(rows, findsOneWidget);
  });

  testWidgets(
    'right-click actions move a page to a nested block and rename it',
    (tester) async {
      final now = DateTime.utc(2026);
      repository.createPage(id: 'projects', title: 'Projects', now: now);
      repository.createPage(id: 'journal', title: 'Journal', now: now);
      repository.createPage(
        id: 'section',
        title: 'Section',
        now: now,
        parentId: 'journal',
      );
      repository.createPage(
        id: 'plans',
        title: 'Existing plans',
        now: now,
        parentId: 'projects',
      );
      for (final (id, text) in [
        ('projects', 'Keep this text'),
        ('journal', 'Journal entry'),
      ]) {
        repository.replaceBlocks(id, [
          NoteBlock(
            id: '$id-note',
            pageId: id,
            position: 0,
            type: BlockType.paragraph,
            runs: [InlineRun(text: text)],
          ),
        ], now: now);
      }
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Projects'));
      await tester.pumpAndSettle();
      final journal = find.widgetWithText(ListTile, 'Journal');
      final point = tester.getCenter(journal);
      await tester.tapAt(
        point,
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      final move = find.widgetWithText(MenuItemButton, 'Move to page');
      expect(move, findsOneWidget);
      await tester.tapAt(Offset(point.dx, 500));
      await tester.pumpAndSettle();
      expect(move, findsNothing);
      await tester.tapAt(
        point,
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      final firstMenu = find
          .ancestor(of: move, matching: find.byType(Material))
          .first;
      expect(tester.getTopLeft(firstMenu), point);
      await tester.tap(move);
      await tester.pumpAndSettle();
      expect(find.text('Rename'), findsNothing);
      expect(
        find.ancestor(
          of: find.textContaining('Section'),
          matching: find.byType(MenuItemButton),
        ),
        findsNothing,
      );
      final destination = find.widgetWithText(MenuItemButton, 'Projects');
      final secondMenu = find
          .ancestor(of: destination, matching: find.byType(Material))
          .first;
      expect(tester.getTopLeft(secondMenu), point);
      await tester.tap(destination);
      await tester.pumpAndSettle();

      final child = find.byTooltip('Open page: Journal');
      final existingChild = find.byTooltip('Open page: Existing plans');
      expect(
        tester.getTopLeft(existingChild).dy,
        greaterThan(tester.getBottomLeft(fieldWithLabel('Paragraph')).dy),
      );
      expect(
        tester.getTopLeft(child).dy,
        greaterThan(tester.getTopLeft(existingChild).dy),
      );
      expect(find.text('Keep this text'), findsOneWidget);
      expect(find.text('Journal entry'), findsNothing);
      await tester.tap(child);
      await tester.pumpAndSettle();
      expect(find.text('Journal entry'), findsOneWidget);
      expect(find.byTooltip('Open page: Section'), findsOneWidget);

      await tester.tapAt(
        tester.getCenter(journal),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Page title'), 'Field Journal');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(pageHeading('Field Journal'), findsOneWidget);
    },
  );

  testWidgets('sidebar Delete page moves a page and its children to Trash', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.createPage(
      id: 'section',
      title: 'Section',
      now: now,
      parentId: 'journal',
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    final journal = find.widgetWithText(ListTile, 'Journal');
    await tester.tap(journal);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'Keep this entry');
    await tester.pumpAndSettle();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(journal));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Actions for Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete page'));
    await tester.pumpAndSettle();
    expect(journal, findsNothing);
    expect(pageHeading('Journal'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();
    expect(journal, findsNothing);
    await tester.tap(find.byTooltip('Trash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore Journal'));
    await tester.pumpAndSettle();
    await tester.tap(journal);
    await tester.pumpAndSettle();
    expect(find.text('Keep this entry'), findsOneWidget);
    expect(find.byTooltip('Open page: Section'), findsOneWidget);
  });

  testWidgets('a narrow window can select a page at 200% text scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 600);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );

    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    expect(find.widgetWithText(ListTile, 'Journal'), findsNothing);
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Page actions'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Journal'), findsNothing);
    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance and layout'));
    await tester.pumpAndSettle();
    expect(find.text('Small text'), findsOneWidget);
    expect(find.text('Full width'), findsOneWidget);
    await tester.tap(find.byTooltip('Change page icon'));
    await tester.pumpAndSettle();
    expect(find.text('Emojis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the keyboard can expand and collapse a page group', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.createPage(
      id: 'child',
      title: 'Observations',
      now: now,
      parentId: 'journal',
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    final child = find.widgetWithText(ListTile, 'Observations');

    final parent = find.widgetWithText(ListTile, 'Journal');
    final focus = tester.widget<ListTile>(parent).focusNode!;
    for (var attempt = 0; attempt < 12 && !focus.hasPrimaryFocus; attempt++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }

    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(child, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(child, findsNothing);
  });

  testWidgets('a saved paragraph stays with its page and survives reopening', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'j', title: 'Journal', now: now);
    repository.createPage(id: 'r', title: 'Reading', now: now);
    const paragraph = 'Notes from the field 🧪';

    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), paragraph);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Edited just now'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Reading'));
    await tester.pumpAndSettle();
    expect(find.text(paragraph), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();

    expect(find.text(paragraph), findsOneWidget);
  });

  testWidgets('a pause in typing saves the note without pressing Save', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.now().subtract(const Duration(minutes: 5, seconds: 10)),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Edited 5 minutes ago'), findsOneWidget);
    await tester.enterText(fieldWithLabel('Paragraph'), 'Saved after typing');
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Edited just now'), findsOneWidget);
    expect(find.text('Saved locally'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Saved after typing'), findsOneWidget);
  });

  testWidgets('an active IME composition defers a split and autosave', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Paragraph'));
    await tester.pump();
    const composing = TextEditingValue(
      text: '入力',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(fieldWithLabel('Paragraph'), findsOneWidget);
    expect(repository.readBlocks('journal'), isEmpty);

    tester.testTextInput.updateEditingValue(
      composing.copyWith(composing: TextRange.empty),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.readBlocks('journal').single.runs.single.text, '入力');
  });

  testWidgets('switching pages flushes a pending note immediately', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.createPage(id: 'reading', title: 'Reading', now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'Before switching');

    await tester.tap(find.widgetWithText(ListTile, 'Reading'));
    await tester.pump();
    expect(pageHeading('Reading'), findsOneWidget);
    expect(find.text('Before switching'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    expect(find.text('Before switching'), findsOneWidget);
  });

  testWidgets('continuous typing checkpoints the draft within two seconds', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    for (var i = 1; i <= 8; i++) {
      await tester.enterText(fieldWithLabel('Paragraph'), 'Checkpoint $i');
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(
      repository.readBlocks('journal').single.runs.single.text,
      'Checkpoint 8',
    );
  });

  testWidgets(
    'a database lock keeps the draft open until navigation can save',
    (tester) async {
      final now = DateTime.utc(2026);
      repository.createPage(id: 'journal', title: 'Journal', now: now);
      repository.createPage(id: 'reading', title: 'Reading', now: now);
      final lock = sqlite3.open(databasePath);
      addTearDown(lock.close);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();

      lock.execute('BEGIN IMMEDIATE');
      await tester.enterText(fieldWithLabel('Paragraph'), 'Keep this draft');
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.text('Could not save. Your draft is still here.'),
        findsOneWidget,
      );
      String? clipboardText;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText =
              (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(find.text('Copy draft text'));
      await tester.pump();
      expect(clipboardText, 'Keep this draft');

      await tester.tap(find.widgetWithText(ListTile, 'Reading'));
      await tester.pump();
      expect(find.text('Keep this draft'), findsOneWidget);
      expect(pageHeading('Reading'), findsNothing);

      lock.execute('ROLLBACK');
      await tester.tap(find.widgetWithText(ListTile, 'Reading'));
      await tester.pump();
      expect(pageHeading('Reading'), findsOneWidget);
      expect(
        repository.readBlocks('journal').single.runs.single.text,
        'Keep this draft',
      );
    },
  );

  testWidgets('a normal application exit preserves an unfinished slash query', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '/heading');
    await tester.pump();
    expect(find.text('Heading 1'), findsOneWidget);

    expect(await tester.binding.handleRequestAppExit(), AppExitResponse.exit);
    expect(
      repository.readBlocks('journal').single.runs.single.text,
      '/heading',
    );
  });

  testWidgets('saving a stale editor preserves the newer text and the draft', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'Draft in this window');
    await tester.pump();

    final otherWindow = SqliteNotesRepository.open(databasePath);
    try {
      otherWindow.replaceBlocks('journal', [
        NoteBlock(
          id: 'newer',
          pageId: 'journal',
          position: 0,
          type: BlockType.paragraph,
          runs: const [InlineRun(text: 'Saved elsewhere')],
        ),
      ], now: now);
    } finally {
      otherWindow.close();
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Draft in this window'), findsOneWidget);
    expect(
      find.text('This page changed on disk. Your draft is still here.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Revert draft'));
    await tester.pumpAndSettle();
    expect(find.text('Saved elsewhere'), findsOneWidget);
  });

  testWidgets('a Markdown heading turns into a native block and autosaves', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '### Field notes');
    await tester.pump(const Duration(milliseconds: 500));

    expect(fieldWithLabel('Heading 3'), findsOneWidget);
    expect(find.text('Field notes'), findsOneWidget);
    final saved = repository.readBlocks('journal').single;
    expect(saved.headingLevel, 3);
    expect(saved.runs.single.text, 'Field notes');
  });

  testWidgets('heading placeholders follow focus and block color autosaves', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      for (var level = 1; level <= 4; level++)
        NoteBlock(
          id: 'heading-$level',
          pageId: 'journal',
          position: level - 1,
          type: BlockType.heading,
          headingLevel: level,
          runs: const [],
        ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    final h3 = tester
        .widget<TextField>(fieldWithLabel('Heading 3'))
        .style!
        .fontSize!;
    final h4Field = fieldWithLabel('Heading 4');
    final h4 = tester.widget<TextField>(h4Field).style!.fontSize!;
    expect(
      h4,
      greaterThan(
        Theme.of(tester.element(h4Field)).textTheme.bodyLarge!.fontSize!,
      ),
    );
    expect(h4, lessThan(h3));
    for (var level = 1; level <= 4; level++) {
      final field = fieldWithLabel('Heading $level');
      expect(tester.widget<TextField>(field).decoration?.hintText, isNull);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(field).decoration?.hintText,
        'Heading $level',
      );
      final decoration = tester
          .widget<InputDecorator>(
            find.descendant(of: field, matching: find.byType(InputDecorator)),
          )
          .decoration;
      expect(decoration.hintStyle?.color, const Color(0xff8f8987));
      if (level > 1) {
        expect(
          tester
              .widget<TextField>(fieldWithLabel('Heading ${level - 1}'))
              .decoration
              ?.hintText,
          isNull,
        );
      }
    }
    await openBlockActionsFromKeyboard(tester);
    await tester.tap(find.text('Color'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Red'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.readBlocks('journal').last.color, BlockColor.red);
  });

  testWidgets('divider, to-do, and quote prefixes create native blocks', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '---');
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == 'Divider',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(fieldWithLabel('Paragraph')).focusNode!.hasFocus,
      isTrue,
    );
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '[]',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsOneWidget);
    await tester.enterText(fieldWithLabel('To-do'), 'Pack a map');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.enterText(fieldWithLabel('Paragraph'), '| The trail is quiet');
    await tester.pump(const Duration(milliseconds: 500));
    expect(fieldWithLabel('Quote'), findsOneWidget);
    expect(
      repository.readBlocks('journal').last.runs.single.text,
      'The trail is quiet',
    );
  });

  testWidgets('a slash table can edit cells and add a column, then reopen', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '/table');
    await tester.pump();
    expect(find.text('Table'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Row 1, column 1'), 'Location');
    await tester.tap(find.byTooltip('Add column'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Row 2, column 3'), 'North trail');
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('North trail'), findsOneWidget);
  });

  testWidgets(
    'the hovered block handle reorders blocks and opens their actions',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      final handle = find.byTooltip('Block actions').hitTestable();
      final paragraphs = fieldWithLabel('Paragraph');
      expect(handle, findsNothing);
      expect(tester.widget<TextField>(paragraphs).decoration?.hintText, isNull);
      await tester.enterText(paragraphs, 'Trail');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(paragraphs.last, 'Camp');
      await tester.tap(paragraphs.first);
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(paragraphs.first));
      await tester.pumpAndSettle();
      Future<void> hover(Finder field) async {
        await mouse.moveTo(tester.getCenter(field));
        await tester.pumpAndSettle();
      }

      expect(handle, findsOneWidget);
      final start = tester.getCenter(handle);
      final end = tester.getBottomLeft(paragraphs.last) + const Offset(10, -2);
      await mouse.moveTo(start);
      await mouse.down(start);
      await mouse.moveBy(const Offset(0, 20));
      await tester.pump();
      await mouse.moveTo(end);
      await tester.pump();
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        repository.readBlocks('journal').map((block) => block.runs.single.text),
        ['Camp', 'Trail'],
      );

      await hover(paragraphs.last);
      final grip = tester.getTopLeft(handle);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      final duplicateAction = find.widgetWithText(MenuItemButton, 'Duplicate');
      expect(tester.getTopRight(duplicateAction).dx, lessThan(grip.dx));
      await hover(duplicateAction);
      expect(handle, findsNothing);
      for (final action in [
        'Turn into',
        'Color',
        'Copy link to block',
        'Duplicate',
        'Move to',
        'Delete',
      ]) {
        expect(find.text(action), findsOneWidget);
      }
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(find.text('Trail'), findsNWidgets(2));
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        repository.readBlocks('journal').map((block) => block.runs.single.text),
        ['Camp', 'Trail', 'Trail'],
      );
      await hover(paragraphs.last);
      await tester.tap(handle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turn into'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Heading 4'));
      await tester.pumpAndSettle();
      expect(fieldWithLabel('Heading 4'), findsOneWidget);

      await hover(fieldWithLabel('Heading 4'));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(fieldWithLabel('Heading 4'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(fieldWithLabel('Heading 4'), findsOneWidget);
      await mouse.removePointer();
    },
  );

  testWidgets('a copied block link still opens the block after a page move', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.createPage(id: 'reading', title: 'Reading', now: now);
    String? clipboard;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map<Object?, Object?>)['text'] as String;
      }
      if (call.method == 'Clipboard.getData') return {'text': clipboard};
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    final paragraph = fieldWithLabel('Paragraph');
    await tester.enterText(paragraph, 'Trail guide');
    await tester.pumpAndSettle();
    await openBlockActionsFromKeyboard(tester);
    await tester.tap(find.text('Copy link to block'));
    await tester.pumpAndSettle();
    expect(clipboard, startsWith('skianotes://block/'));

    await tester.tap(paragraph);
    await tester.pumpAndSettle();
    await openBlockActionsFromKeyboard(tester);
    await tester.tap(find.text('Move to'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(SimpleDialog),
        matching: find.text('Reading'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.readBlocks('journal'), isEmpty);

    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open block link'));
    await tester.pumpAndSettle();
    expect(pageHeading('Reading'), findsOneWidget);
    expect(find.text('Trail guide'), findsOneWidget);
    expect(tester.widget<TextField>(paragraph).focusNode!.hasFocus, isTrue);

    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    clipboard = clipboard!.replaceFirst('skianotes:', 'local-notes:');
    await tester.tap(find.byTooltip('Page actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open block link'));
    await tester.pumpAndSettle();
    expect(pageHeading('Reading'), findsOneWidget);
    expect(find.text('Trail guide'), findsOneWidget);
  });

  testWidgets(
    'a Markdown document can be pasted, autosaved, and copied as Markdown',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      const markdown =
          '## Field notes\n\n- [x] Pack a map\n  - Mark the trail\n\n---\n\n> Take care\n\n'
          '| Place | Direction |\n| --- | --- |\n| River \\| trail | North |\n\n'
          '```text\n# literal\n```';
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': markdown};
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Page actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste Markdown'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      final saved = repository.readBlocks('journal');
      expect(saved.map((block) => block.type), [
        BlockType.heading,
        BlockType.todo,
        BlockType.divider,
        BlockType.quote,
        BlockType.table,
        BlockType.paragraph,
        BlockType.bullet,
      ]);
      expect(saved[1].checked, isTrue);
      expect(saved[4].rows.last, ['River | trail', 'North']);
      expect(saved[5].runs.single.text, '```text\n# literal\n```');
      expect(saved.last.parentBlockId, saved[1].id);

      await tester.tap(find.byTooltip('Page actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy as Markdown'));
      await tester.pumpAndSettle();
      expect(copied, markdown);
    },
  );

  testWidgets('a heading and paragraph return in order after reopening', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'Trail report');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph').last, '/heading');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Heading 1'), 'Observations');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Trail report'), findsOneWidget);
    expect(find.text('Observations'), findsOneWidget);
    expect(
      tester.getTopLeft(fieldWithLabel('Paragraph')).dy,
      lessThan(tester.getTopLeft(fieldWithLabel('Heading 1')).dy),
    );
  });

  testWidgets('a completed to-do is still checked after reopening', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '/todo');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('To-do'), 'Check campsite');
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Check campsite'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('bullets and sequential numbering survive reopening', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();

    await tester.enterText(fieldWithLabel('Paragraph'), '/bullet');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Bullet item'), 'Pack a map');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Bullet item').last, '/numbered');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Numbered item'), 'Find the trail');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(
      fieldWithLabel('Numbered item').last,
      'Follow the creek',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    repository.close();
    repository = SqliteNotesRepository.open(databasePath);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Pack a map'), findsOneWidget);
    expect(find.text('Find the trail'), findsOneWidget);
    expect(find.text('Follow the creek'), findsOneWidget);
    expect(find.text('•'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
  });

  testWidgets('Enter splits a paragraph at the caret without breaking emoji', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Paragraph'));
    await tester.pump();
    const left = 'Notes 👩🏽‍🔬';
    const right = ' from the field';
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '$left$right',
        selection: TextSelection.collapsed(offset: left.length),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(fieldWithLabel('Paragraph'), findsNWidgets(2));
    expect(find.text(left), findsOneWidget);
    expect(find.text(right), findsOneWidget);
  });

  testWidgets('Backspace joins paragraphs at the start of the second block', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      for (final (index, text) in ['Trail 🧪', ' journal'].indexed)
        NoteBlock(
          id: 'paragraph-$index',
          pageId: 'journal',
          position: index,
          type: BlockType.paragraph,
          runs: [InlineRun(text: text)],
        ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Paragraph').last);
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: ' journal',
        selection: TextSelection.collapsed(offset: 0),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();

    expect(fieldWithLabel('Paragraph'), findsOneWidget);
    expect(find.text('Trail 🧪 journal'), findsOneWidget);
  });

  testWidgets('Backspace removes an empty paragraph after a bullet', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      NoteBlock(
        id: 'bullet',
        pageId: 'journal',
        position: 0,
        type: BlockType.bullet,
        runs: const [InlineRun(text: 'Trail 🧪')],
      ),
      NoteBlock(
        id: 'empty',
        pageId: 'journal',
        position: 1,
        type: BlockType.paragraph,
        runs: const [],
      ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Paragraph'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();

    expect(fieldWithLabel('Paragraph'), findsNothing);
    final bullet = tester.widget<TextField>(fieldWithLabel('Bullet item'));
    expect(bullet.focusNode!.hasFocus, isTrue);
    expect(bullet.controller!.text, 'Trail 🧪');
    expect(bullet.controller!.selection.extentOffset, 'Trail 🧪'.length);
  });

  testWidgets('Ctrl+Backspace deletes the word, then the empty block', (
    tester,
  ) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      NoteBlock(
        id: 'todo',
        pageId: 'journal',
        position: 0,
        type: BlockType.todo,
        checked: true,
        runs: const [InlineRun(text: 'Pack a map')],
      ),
      NoteBlock(
        id: 'draft',
        pageId: 'journal',
        position: 1,
        type: BlockType.paragraph,
        runs: const [],
      ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    final paragraph = fieldWithLabel('Paragraph');
    await tester.enterText(paragraph, 'Draft');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(paragraph).controller!.text, isEmpty);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(paragraph, findsNothing);
    final todo = tester.widget<TextField>(fieldWithLabel('To-do'));
    expect(todo.focusNode!.hasFocus, isTrue);
    expect(todo.controller!.text, 'Pack a map');
    expect(todo.controller!.selection.extentOffset, 'Pack a map'.length);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('Enter on an empty bullet exits the list', (tester) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '/bullet');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.tap(fieldWithLabel('Bullet item'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(fieldWithLabel('Paragraph'), findsOneWidget);
    expect(fieldWithLabel('Bullet item'), findsNothing);
  });

  testWidgets('Left at the start moves into the preceding block', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'First');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'First revised',
        selection: TextSelection.collapsed(offset: 13),
      ),
    );
    await tester.pump();

    final first = tester.widget<TextField>(fieldWithLabel('Paragraph').first);
    final second = tester.widget<TextField>(fieldWithLabel('Paragraph').last);
    expect(first.controller!.text, 'First revised');
    expect(second.controller!.text, isEmpty);
  });

  testWidgets(
    'quote conversion retains the caret and Up and Down cross blocks',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.utc(2026),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      final paragraph = fieldWithLabel('Paragraph');
      final quote = fieldWithLabel('Quote');
      await tester.enterText(paragraph, '|');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(quote).focusNode!.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(paragraph).focusNode!.hasFocus, isTrue);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '| Read this',
          selection: TextSelection.collapsed(offset: 11),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(quote).focusNode!.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(paragraph).focusNode!.hasFocus, isTrue);
    },
  );

  testWidgets('the gray block highlight follows the mouse', (tester) async {
    final now = DateTime.utc(2026);
    repository.createPage(id: 'journal', title: 'Journal', now: now);
    repository.replaceBlocks('journal', [
      for (var index = 0; index < 2; index++)
        NoteBlock(
          id: 'entry-$index',
          pageId: 'journal',
          position: index,
          type: BlockType.paragraph,
          runs: [InlineRun(text: 'Entry $index')],
        ),
    ], now: now);
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    final blocks = fieldWithLabel('Paragraph');
    Finder highlight(Finder field) => find.ancestor(
      of: field,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color ==
                const Color(0xff302e2f),
      ),
    );
    await tester.tap(blocks.last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Block actions'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(blocks.first));
    await tester.pumpAndSettle();
    expect(highlight(blocks.first), findsOneWidget);
    expect(find.byTooltip('Block actions'), findsOneWidget);
    expect(highlight(blocks.last), findsNothing);
    await mouse.moveTo(tester.getCenter(blocks.last));
    await tester.pumpAndSettle();
    expect(highlight(blocks.first), findsNothing);
    expect(highlight(blocks.last), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Block actions'), findsNothing);
  });

  testWidgets('block actions open beside the block with the library hidden', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Library'));
    await tester.pumpAndSettle();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(fieldWithLabel('Paragraph')),
    );
    await tester.pumpAndSettle();
    final handle = find.byTooltip('Block actions').hitTestable();
    final anchor = tester.getTopLeft(handle);
    await tester.tap(handle);
    await tester.pumpAndSettle();

    final menu = find.ancestor(
      of: find.text('Copy link to block'),
      matching: find.byType(MenuItemButton),
    );
    expect(tester.getTopLeft(menu).dx, lessThan(anchor.dx));
    expect(
      tester.getTopLeft(find.text('Paragraph').first).dy,
      lessThan(anchor.dy + 24),
    );
  });

  testWidgets(
    'editor controls fade on typing and after five seconds without pointer activity',
    (tester) async {
      repository.createPage(
        id: 'journal',
        title: 'Journal',
        now: DateTime.now(),
      );
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      final body = fieldWithLabel('Paragraph');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(body));
      await tester.pumpAndSettle();
      final pageActions = find.byTooltip('Page actions');
      final blockActions = find.byTooltip('Block actions');
      expect(pageActions.hitTestable(), findsOneWidget);
      expect(blockActions.hitTestable(), findsOneWidget);
      final originalTop = tester.getTopLeft(body).dy;

      await tester.enterText(body, 'Keep writing');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final toolbarFade = find
          .descendant(
            of: find.ancestor(
              of: pageActions,
              matching: find.byType(AnimatedOpacity),
            ),
            matching: find.byType(FadeTransition),
          )
          .first;
      expect(
        tester.widget<FadeTransition>(toolbarFade).opacity.value,
        inExclusiveRange(0, 1),
      );
      await tester.pumpAndSettle();
      expect(pageActions.hitTestable(), findsNothing);
      expect(blockActions.hitTestable(), findsNothing);
      expect(tester.getTopLeft(body).dy, originalTop);

      await mouse.moveBy(const Offset(2, 0));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      expect(pageActions.hitTestable(), findsOneWidget);
      expect(blockActions.hitTestable(), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(pageActions.hitTestable(), findsNothing);
      expect(blockActions.hitTestable(), findsNothing);
      await mouse.moveBy(const Offset(2, 0));
      await tester.pumpAndSettle();
      expect(pageActions.hitTestable(), findsOneWidget);
      expect(blockActions.hitTestable(), findsOneWidget);
      await tester.tap(blockActions.hitTestable());
      await tester.pumpAndSettle();
      final duplicate = find.widgetWithText(MenuItemButton, 'Duplicate');
      expect(duplicate, findsOneWidget);
      await mouse.moveTo(tester.getCenter(duplicate));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(duplicate, findsNothing);
      await mouse.removePointer();
    },
  );

  testWidgets('Alt Up moves the current block ahead of its sibling', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'First');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph').last, 'Second');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();

    final first = tester.widget<TextField>(fieldWithLabel('Paragraph').first);
    expect(first.controller!.text, 'Second');
  });

  testWidgets(
    'Tab nests list items, cycles bullet markers, and Shift Tab outdents',
    (tester) async {
      final now = DateTime.utc(2026);
      repository.createPage(id: 'journal', title: 'Journal', now: now);
      repository.replaceBlocks('journal', [
        for (var index = 0; index < 5; index++)
          NoteBlock(
            id: 'item-$index',
            pageId: 'journal',
            position: index,
            type: BlockType.bullet,
            runs: [InlineRun(text: 'Item $index')],
          ),
      ], now: now);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      final bullets = fieldWithLabel('Bullet item');
      for (var index = 1; index < 4; index++) {
        await tester.tap(bullets.at(index));
        for (var depth = 0; depth < index; depth++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
      }
      expect(find.text('•'), findsNWidgets(3));
      expect(find.text('◦'), findsOneWidget);
      expect(find.text('▪'), findsOneWidget);
      final bodySize = tester.widget<TextField>(bullets.first).style!.fontSize!;
      for (final glyph in ['•', '◦', '▪']) {
        expect(
          tester.widget<Text>(find.text(glyph).first).style!.fontSize,
          greaterThan(bodySize),
        );
      }
      expect(
        tester.getTopLeft(bullets.at(3)).dx,
        greaterThan(tester.getTopLeft(bullets.at(2)).dx),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('▪'), findsNWidgets(2));

      await tester.tap(bullets.last);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump(const Duration(milliseconds: 500));

      await tester.pumpWidget(const SizedBox.shrink());
      repository.close();
      repository = SqliteNotesRepository.open(databasePath);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<TextField>(bullets)
            .map((field) => field.controller!.text),
        ['Item 4', 'Item 0', 'Item 1', 'Item 2', 'Item 3'],
      );
      expect(
        tester.getTopLeft(bullets.last).dx,
        tester.getTopLeft(bullets.at(3)).dx,
      );
    },
  );

  testWidgets(
    'Shift Tab turns a top-level list item into a focused paragraph',
    (tester) async {
      final now = DateTime.utc(2026);
      repository.createPage(id: 'journal', title: 'Journal', now: now);
      repository.replaceBlocks('journal', [
        NoteBlock(
          id: 'item',
          pageId: 'journal',
          position: 0,
          type: BlockType.bullet,
          runs: const [InlineRun(text: 'Keep this text')],
        ),
      ], now: now);
      await tester.pumpWidget(SkiaNotesApp(repository: repository));
      await tester.tap(find.widgetWithText(ListTile, 'Journal'));
      await tester.pumpAndSettle();
      await tester.tap(fieldWithLabel('Bullet item'));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(const Duration(milliseconds: 500));
      final paragraph = tester.widget<TextField>(fieldWithLabel('Paragraph'));
      expect(paragraph.controller!.text, 'Keep this text');
      expect(paragraph.focusNode!.hasFocus, isTrue);
      expect(repository.readBlocks('journal').single.type, BlockType.paragraph);
    },
  );

  testWidgets('Undo follows text edits and block splits in order', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), 'First');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph').last, 'Second');
    await tester.pump();

    Future<void> pressUndo({bool redo = false}) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (redo) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      if (redo) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await pressUndo();
    expect(find.text('Second'), findsNothing);
    expect(fieldWithLabel('Paragraph'), findsNWidgets(2));
    await pressUndo();
    expect(fieldWithLabel('Paragraph'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    await pressUndo(redo: true);
    await pressUndo(redo: true);
    expect(fieldWithLabel('Paragraph'), findsNWidgets(2));
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('slash searches block types and Escape keeps a literal slash', (
    tester,
  ) async {
    repository.createPage(
      id: 'journal',
      title: 'Journal',
      now: DateTime.utc(2026),
    );
    await tester.pumpWidget(SkiaNotesApp(repository: repository));
    await tester.tap(find.widgetWithText(ListTile, 'Journal'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Paragraph'), '/');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.readBlocks('journal'), isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('/'), findsOneWidget);

    await tester.enterText(fieldWithLabel('Paragraph'), '');
    await tester.enterText(fieldWithLabel('Paragraph'), '/heading');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Heading 1'), findsOneWidget);
    expect(find.text('Bullet item'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(fieldWithLabel('Heading 1'), findsOneWidget);
    expect(find.text('/'), findsNothing);
  });
}
