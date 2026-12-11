import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skianotes/core/models/note_block.dart';
import 'package:skianotes/core/models/note_page.dart';
import 'package:skianotes/data/repositories/sqlite_notes_repository.dart';
import 'package:sqlite3/sqlite3.dart';

void removePagePreferences(Database fixture) {
  for (final column in ['font', 'small_text', 'full_width', 'favourite']) {
    fixture.execute('ALTER TABLE pages DROP COLUMN $column');
  }
}

void main() {
  late String path;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('skianotes-test-');
    addTearDown(() => folder.delete(recursive: true));
    path = folder.uri.resolve('notes.db').toFilePath();
  });

  test('nested pages and Unicode titles survive reopening', () {
    final now = DateTime.utc(2026, 12, 5);
    final repository = SqliteNotesRepository.open(path);
    try {
      repository.createPage(id: 'p1', title: 'Lab', now: now);
      repository.createPage(
        id: 'p2',
        title: 'Étude 🧪',
        now: now,
        parentId: 'p1',
      );
    } finally {
      repository.close();
    }

    final reopened = SqliteNotesRepository.open(path);
    addTearDown(reopened.close);
    expect(
      reopened.listPages().map(
        (page) => (page.id, page.parentId, page.title, page.createdAt),
      ),
      [('p1', null, 'Lab', now), ('p2', 'p1', 'Étude 🧪', now)],
    );
  });

  test('nested blocks and formatted Unicode survive reopening', () {
    final now = DateTime.utc(2026, 12, 5);
    final repository = SqliteNotesRepository.open(path);
    try {
      repository.createPage(id: 'p1', title: 'Lab', now: now);
      repository.replaceBlocks('p1', [
        NoteBlock(
          id: 'b1',
          pageId: 'p1',
          type: BlockType.heading,
          headingLevel: 2,
          position: 0,
          runs: const [InlineRun(text: 'Observations', bold: true)],
        ),
        NoteBlock(
          id: 'b2',
          pageId: 'p1',
          parentBlockId: 'b1',
          type: BlockType.todo,
          checked: true,
          position: 0,
          runs: const [InlineRun(text: 'Étude 🧪', targetPageId: 'p1')],
        ),
      ], now: now);
    } finally {
      repository.close();
    }

    final reopened = SqliteNotesRepository.open(path);
    addTearDown(reopened.close);
    final blocks = reopened.readBlocks('p1');
    expect(
      blocks.map(
        (block) => (
          block.id,
          block.parentBlockId,
          block.type,
          block.headingLevel,
          block.checked,
          block.runs.single.text,
          block.runs.single.bold,
          block.runs.single.targetPageId,
        ),
      ),
      [
        ('b1', null, BlockType.heading, 2, null, 'Observations', true, null),
        ('b2', 'b1', BlockType.todo, null, true, 'Étude 🧪', false, 'p1'),
      ],
    );
  });

  test('a cycle in block parents cannot replace the saved document', () {
    final now = DateTime.utc(2026, 12, 5);
    final repository = SqliteNotesRepository.open(path);
    addTearDown(repository.close);
    repository.createPage(id: 'p1', title: 'Lab', now: now);
    repository.replaceBlocks('p1', [
      NoteBlock(
        id: 'original',
        pageId: 'p1',
        position: 0,
        type: BlockType.paragraph,
        runs: const [InlineRun(text: 'Saved')],
      ),
    ], now: now);

    expect(
      () => repository.replaceBlocks('p1', [
        for (final (id, parent) in [('b1', 'b2'), ('b2', 'b1')])
          NoteBlock(
            id: id,
            pageId: 'p1',
            parentBlockId: parent,
            position: 0,
            type: BlockType.paragraph,
            runs: const [],
          ),
      ], now: now.add(const Duration(minutes: 1))),
      throwsArgumentError,
    );
    expect(repository.readBlocks('p1').single.runs.single.text, 'Saved');
    expect(repository.listPages().single.updatedAt, now);
  });

  test('a failed insert rolls back earlier block changes', () {
    final now = DateTime.utc(2026, 12, 5);
    final repository = SqliteNotesRepository.open(path);
    addTearDown(repository.close);
    for (final id in ['p1', 'p2']) {
      repository.createPage(id: id, title: id, now: now);
    }

    NoteBlock paragraph(String id, String pageId, int position) => NoteBlock(
      id: id,
      pageId: pageId,
      position: position,
      type: BlockType.paragraph,
      runs: [InlineRun(text: id)],
    );
    repository.replaceBlocks('p1', [paragraph('original', 'p1', 0)], now: now);
    repository.replaceBlocks('p2', [paragraph('taken', 'p2', 0)], now: now);

    expect(
      () => repository.replaceBlocks('p1', [
        paragraph('new', 'p1', 0),
        paragraph('taken', 'p1', 1),
      ], now: now.add(const Duration(minutes: 1))),
      throwsA(isA<SqliteException>()),
    );
    expect(repository.readBlocks('p1').single.id, 'original');
    expect(repository.readBlocks('p2').single.id, 'taken');
    expect(repository.listPages().first.updatedAt, now);
  });

  test('an unsupported stored payload cannot be erased by a save', () {
    final now = DateTime.utc(2026, 12, 5);
    final original = SqliteNotesRepository.open(path);
    original.createPage(id: 'p1', title: 'Journal', now: now);
    original.replaceBlocks('p1', [
      NoteBlock(
        id: 'original',
        pageId: 'p1',
        position: 0,
        type: BlockType.paragraph,
        runs: const [InlineRun(text: 'Keep this block')],
      ),
    ], now: now);
    original.close();
    final fixture = sqlite3.open(path);
    fixture.execute('UPDATE blocks SET payload_version = 999');
    fixture.close();

    final repository = SqliteNotesRepository.open(path);
    addTearDown(repository.close);
    expect(() => repository.readBlocks('p1'), throwsFormatException);
    expect(
      () => repository.replaceBlocks('p1', [], now: now),
      throwsFormatException,
    );
    expect(() => repository.readBlocks('p1'), throwsFormatException);
  });

  test('opening a v1 workspace migrates it without changing its pages', () {
    final now = DateTime.utc(2026, 12, 5);
    final seed = SqliteNotesRepository.open(path);
    seed.createPage(id: 'p1', title: 'Journal', now: now);
    seed.close();
    final v1Fixture = sqlite3.open(path);
    removePagePreferences(v1Fixture);
    v1Fixture.execute('DROP TABLE workspace_state');
    v1Fixture.execute('ALTER TABLE pages DROP COLUMN icon');
    v1Fixture.execute('PRAGMA user_version = 1');
    v1Fixture.close();
    final backup = File(path).copySync('$path.v1-backup');

    final migrated = SqliteNotesRepository.open(path);
    addTearDown(migrated.close);
    expect(migrated.listPages().single.title, 'Journal');
    expect(migrated.selectedPageId, isNull);
    migrated.selectPage('p1');
    expect(migrated.selectedPageId, 'p1');

    final restoredPath = backup.copySync('$path.restored').path;
    final restored = SqliteNotesRepository.open(restoredPath);
    addTearDown(restored.close);
    expect(restored.listPages().single.title, 'Journal');
    expect(restored.selectedPageId, isNull);
  });

  test('opening a v2 workspace preserves the selected page and its blocks', () {
    final now = DateTime.utc(2026, 12, 5);
    final seed = SqliteNotesRepository.open(path);
    seed.createPage(id: 'p1', title: 'Journal', now: now);
    seed.selectPage('p1');
    seed.replaceBlocks('p1', [
      NoteBlock(
        id: 'entry',
        pageId: 'p1',
        position: 0,
        type: BlockType.paragraph,
        runs: const [InlineRun(text: 'Existing note')],
      ),
    ], now: now);
    seed.close();
    final v2Fixture = sqlite3.open(path);
    removePagePreferences(v2Fixture);
    v2Fixture.execute('ALTER TABLE pages DROP COLUMN icon');
    v2Fixture.execute('PRAGMA user_version = 2');
    v2Fixture.close();

    final migrated = SqliteNotesRepository.open(path);
    addTearDown(migrated.close);
    expect(migrated.selectedPageId, 'p1');
    expect(migrated.readBlocks('p1').single.runs.single.text, 'Existing note');
    expect(migrated.listPages().single.icon, isNull);
    expect(migrated.listPages().single.appearance.font, PageFont.sansSerif);
  });

  test('opening a v3 workspace preserves icons and edit time with default appearance', () {
    final now = DateTime.utc(2026, 12, 6);
    final seed = SqliteNotesRepository.open(path);
    seed.createPage(id: 'p1', title: 'Journal', now: now);
    seed.setPageIcon('p1', 'Star', now: now);
    seed.close();
    final fixture = sqlite3.open(path);
    removePagePreferences(fixture);
    fixture.execute('PRAGMA user_version = 3');
    fixture.close();

    final migrated = SqliteNotesRepository.open(path);
    addTearDown(migrated.close);
    final page = migrated.listPages().single;
    expect(page.icon, 'Star');
    expect(page.appearance.font, PageFont.sansSerif);
    expect(page.appearance.smallText, isFalse);
    expect(page.appearance.fullWidth, isFalse);
    migrated.setPageAppearance(
      'p1',
      const PageAppearance(font: PageFont.serif),
    );
    expect(migrated.listPages().single.updatedAt, now);
  });

  test(
    'opening a v4 workspace preserves page preferences and adds favourites',
    () {
      final now = DateTime.utc(2026, 12, 6);
      final seed = SqliteNotesRepository.open(path);
      seed.createPage(id: 'p1', title: 'Journal', now: now);
      seed.setPageAppearance('p1', const PageAppearance(font: PageFont.mono));
      seed.selectPage('p1');
      seed.close();
      final fixture = sqlite3.open(path);
      fixture.execute('ALTER TABLE pages DROP COLUMN favourite');
      fixture.execute('PRAGMA user_version = 4');
      fixture.close();

      final migrated = SqliteNotesRepository.open(path);
      addTearDown(migrated.close);
      final page = migrated.listPages().single;
      expect(page.appearance.font, PageFont.mono);
      expect(migrated.selectedPageId, 'p1');
      expect(page.favourite, isFalse);
      migrated.setPageFavourite('p1', true);
      final favourite = migrated.listPages().single;
      expect(favourite.favourite, isTrue);
      expect(favourite.updatedAt, now);
    },
  );

  test('restoring a parent keeps its previously trashed child in Trash', () {
    final now = DateTime.utc(2026);
    final repository = SqliteNotesRepository.open(path);
    addTearDown(repository.close);
    repository.createPage(id: 'parent', title: 'Parent', now: now);
    for (final id in ['earlier', 'later']) {
      repository.createPage(id: id, title: id, now: now, parentId: 'parent');
    }
    repository.trashPage('earlier', now: now);
    repository.trashPage('parent', now: now);

    expect(repository.listPages(), isEmpty);
    expect(repository.listTrashedPages().single.id, 'parent');
    repository.restorePage('parent');

    expect(repository.listPages().map((page) => page.id), ['parent', 'later']);
    expect(repository.listTrashedPages().single.id, 'earlier');
  });

  test('moving a subtree keeps its block IDs and rolls back an invalid destination', () {
    final now = DateTime.utc(2026, 12, 5);
    final repository = SqliteNotesRepository.open(path);
    addTearDown(repository.close);
    repository.createPage(id: 'source', title: 'Source', now: now);
    repository.createPage(id: 'destination', title: 'Destination', now: now);
    repository.replaceBlocks('source', [
      NoteBlock(
        id: 'parent',
        pageId: 'source',
        position: 0,
        type: BlockType.paragraph,
        runs: const [InlineRun(text: 'Parent')],
      ),
      NoteBlock(
        id: 'child',
        pageId: 'source',
        parentBlockId: 'parent',
        position: 0,
        type: BlockType.quote,
        runs: const [InlineRun(text: 'Child')],
      ),
    ], now: now);
    final expected = repository.readBlocks('source');
    void move(String destination) => repository.moveBlockToPage(
      blockId: 'parent',
      sourcePageId: 'source',
      destinationPageId: destination,
      now: now,
      expectedSource: expected,
    );

    expect(() => move('missing'), throwsArgumentError);
    expect(repository.readBlocks('source').map((block) => block.id), [
      'parent',
      'child',
    ]);
    move('destination');
    expect(repository.readBlocks('source'), isEmpty);
    expect(
      repository
          .readBlocks('destination')
          .map((block) => (block.id, block.parentBlockId)),
      [('parent', null), ('child', 'parent')],
    );
    expect(repository.findBlockPage('child'), 'destination');
  });

  test(
    'moving a page under its own descendant leaves the hierarchy intact',
    () {
      final now = DateTime.utc(2026, 12, 5);
      final repository = SqliteNotesRepository.open(path);
      addTearDown(repository.close);
      repository.createPage(id: 'root', title: 'Root', now: now);
      repository.createPage(
        id: 'parent',
        title: 'Parent',
        now: now,
        parentId: 'root',
      );
      repository.createPage(
        id: 'child',
        title: 'Child',
        now: now,
        parentId: 'parent',
      );

      expect(
        () => repository.movePage('root', parentId: 'child', now: now),
        throwsArgumentError,
      );
      expect(
        {for (final page in repository.listPages()) page.id: page.parentId},
        {'root': null, 'parent': 'root', 'child': 'parent'},
      );
    },
  );
}
