import 'package:sqlite3/sqlite3.dart';

import '../../core/editing/create_page.dart' as editing;
import '../../core/editing/move_page.dart';
import '../../core/editing/validate_block_tree.dart';
import '../../core/models/note_block.dart';
import '../../core/models/note_page.dart';
import '../../core/repositories/notes_repository.dart';
import 'block_payload.dart';

final class SqliteNotesRepository implements NotesRepository {
  SqliteNotesRepository.open(String path) : _db = sqlite3.open(path) {
    try {
      _db.execute('PRAGMA foreign_keys = ON');
      _transaction(() {
        final version =
            _db.select('PRAGMA user_version').single['user_version'] as int;
        if (version == 5) return;
        if (version < 0 || version > 5) {
          throw StateError(
            'Unsupported notes database schema version: $version',
          );
        }
        if (version == 0) _createDocumentTables();
        if (version < 2) {
          _db.execute('''
            CREATE TABLE workspace_state (
              singleton INTEGER PRIMARY KEY CHECK (singleton = 1),
              selected_page_id TEXT NOT NULL REFERENCES pages(id) ON DELETE CASCADE
            ) STRICT
          ''');
        }
        if (version < 3) _db.execute('ALTER TABLE pages ADD COLUMN icon TEXT');
        if (version < 4) {
          _db.execute(
            "ALTER TABLE pages ADD COLUMN font TEXT NOT NULL DEFAULT 'sansSerif'",
          );
          _db.execute(
            'ALTER TABLE pages ADD COLUMN small_text INTEGER NOT NULL DEFAULT 0 CHECK (small_text IN (0, 1))',
          );
          _db.execute(
            'ALTER TABLE pages ADD COLUMN full_width INTEGER NOT NULL DEFAULT 0 CHECK (full_width IN (0, 1))',
          );
        }
        _db.execute(
          'ALTER TABLE pages ADD COLUMN favourite INTEGER NOT NULL DEFAULT 0 CHECK (favourite IN (0, 1))',
        );
        _db.execute('PRAGMA user_version = 5');
      });
    } catch (_) {
      _db.close();
      rethrow;
    }
  }

  final Database _db;

  void _createDocumentTables() {
    _db.execute('''
          CREATE TABLE pages (
            id TEXT PRIMARY KEY NOT NULL CHECK (length(id) > 0),
            parent_id TEXT REFERENCES pages(id),
            title TEXT NOT NULL,
            position INTEGER NOT NULL CHECK (position >= 0),
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT
          ) STRICT
        ''');
    _db.execute(
      'CREATE INDEX pages_parent_order ON pages(parent_id, position)',
    );
    _db.execute('''
          CREATE TABLE blocks (
            id TEXT PRIMARY KEY NOT NULL CHECK (length(id) > 0),
            page_id TEXT NOT NULL REFERENCES pages(id),
            parent_block_id TEXT,
            position INTEGER NOT NULL CHECK (position >= 0),
            type TEXT NOT NULL,
            payload_version INTEGER NOT NULL,
            payload TEXT NOT NULL,
            UNIQUE(page_id, id),
            FOREIGN KEY(page_id, parent_block_id) REFERENCES blocks(page_id, id)
              DEFERRABLE INITIALLY DEFERRED
          ) STRICT
        ''');
    _db.execute('''
          CREATE UNIQUE INDEX blocks_sibling_order
          ON blocks(page_id, ifnull(parent_block_id, ''), position)
        ''');
  }

  T _transaction<T>(T Function() write) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final result = write();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      if (!_db.autocommit) {
        _db.execute('ROLLBACK');
      }
      rethrow;
    }
  }

  @override
  NotePage createPage({
    required String id,
    required String title,
    required DateTime now,
    String? parentId,
  }) {
    return _transaction(() {
      final page = editing.createPage(
        _readPages(parentId, id),
        id: id,
        title: title,
        now: now,
        parentId: parentId,
      );
      _db.execute(
        '''
        INSERT INTO pages(id, parent_id, title, position, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ''',
        [
          page.id,
          page.parentId,
          page.title,
          page.position,
          page.createdAt.toIso8601String(),
          page.updatedAt.toIso8601String(),
        ],
      );
      return page;
    });
  }

  @override
  List<NotePage> listPages() {
    return List.unmodifiable(
      _db
          .select(
            'SELECT * FROM pages WHERE deleted_at IS NULL ORDER BY position, id',
          )
          .map(_decodePage),
    );
  }

  @override
  String? get selectedPageId =>
      _db.select('''
        SELECT selected_page_id
        FROM workspace_state JOIN pages ON pages.id = selected_page_id
        WHERE singleton = 1 AND deleted_at IS NULL
      ''').firstOrNull?['selected_page_id']
          as String?;

  @override
  void selectPage(String id) {
    _db.execute(
      '''
      INSERT INTO workspace_state (singleton, selected_page_id)
      SELECT 1, id FROM pages WHERE id = ? AND deleted_at IS NULL
      ON CONFLICT(singleton) DO UPDATE SET selected_page_id = excluded.selected_page_id
      ''',
      [id],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(id, 'id', 'Must name an active page');
    }
  }

  @override
  void renamePage(String id, String title, {required DateTime now}) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'Must not be empty');
    }
    _db.execute(
      'UPDATE pages SET title = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL',
      [title, now.toUtc().toIso8601String(), id],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(id, 'id', 'Must name an active page');
    }
  }

  @override
  void setPageIcon(String id, String? icon, {required DateTime now}) {
    _db.execute(
      'UPDATE pages SET icon = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL',
      [icon, now.toUtc().toIso8601String(), id],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(id, 'id', 'Must name an active page');
    }
  }

  @override
  void setPageAppearance(String id, PageAppearance appearance) {
    _db.execute(
      'UPDATE pages SET font = ?, small_text = ?, full_width = ? WHERE id = ? AND deleted_at IS NULL',
      [
        appearance.font.name,
        appearance.smallText ? 1 : 0,
        appearance.fullWidth ? 1 : 0,
        id,
      ],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(id, 'id', 'Must name an active page');
    }
  }

  @override
  void setPageFavourite(String id, bool favourite) {
    _db.execute(
      'UPDATE pages SET favourite = ? WHERE id = ? AND deleted_at IS NULL',
      [favourite ? 1 : 0, id],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(id, 'id', 'Must name an active page');
    }
  }

  @override
  void trashPage(String id, {required DateTime now}) {
    _transaction(() {
      var batch = now.toUtc();
      // A restore uses this timestamp to distinguish an earlier deletion.
      while (_db.select('SELECT 1 FROM pages WHERE deleted_at = ? LIMIT 1', [
        batch.toIso8601String(),
      ]).isNotEmpty) {
        batch = batch.add(const Duration(microseconds: 1));
      }
      _db.execute(
        '''
        WITH RECURSIVE subtree(id) AS (
          SELECT id FROM pages WHERE id = ? AND deleted_at IS NULL
          UNION
          SELECT page.id FROM pages AS page
          JOIN subtree ON page.parent_id = subtree.id
          WHERE page.deleted_at IS NULL
        )
        UPDATE pages SET deleted_at = ?
        WHERE id IN (SELECT id FROM subtree)
      ''',
        [id, batch.toIso8601String()],
      );
      if (_db.updatedRows == 0) {
        throw ArgumentError.value(id, 'id', 'Must name an active page');
      }
    });
  }

  @override
  List<NotePage> listTrashedPages() => List.unmodifiable(
    _db
        .select('''
      SELECT page.* FROM pages AS page
      LEFT JOIN pages AS parent ON parent.id = page.parent_id
      WHERE page.deleted_at IS NOT NULL AND parent.deleted_at IS NULL
      ORDER BY page.deleted_at DESC, page.id
    ''')
        .map(_decodePage),
  );

  @override
  void restorePage(String id) {
    _transaction(() {
      final page = listTrashedPages()
          .where((page) => page.id == id)
          .firstOrNull;
      if (page == null) {
        throw ArgumentError.value(id, 'id', 'Must name a restorable page');
      }
      _db.execute('UPDATE pages SET deleted_at = NULL WHERE deleted_at = ?', [
        page.deletedAt!.toUtc().toIso8601String(),
      ]);
    });
  }

  @override
  void movePage(
    String id, {
    required String? parentId,
    required DateTime now,
    int? siblingIndex,
  }) {
    _transaction(() {
      final order = orderPagesForMove(
        listPages(),
        id: id,
        parentId: parentId,
        siblingIndex: siblingIndex,
      );
      for (final (position, page) in order.indexed) {
        if (page.id == id) {
          _db.execute(
            'UPDATE pages SET parent_id = ?, position = ?, updated_at = ? WHERE id = ?',
            [parentId, position, now.toUtc().toIso8601String(), id],
          );
        } else if (page.position != position) {
          _db.execute('UPDATE pages SET position = ? WHERE id = ?', [
            position,
            page.id,
          ]);
        }
      }
    });
  }

  Iterable<NotePage> _readPages(String? parentId, String id) {
    return _db
        .select(
          'SELECT * FROM pages WHERE parent_id IS ? OR id = ? OR id = ?',
          [parentId, parentId, id],
        )
        .map(_decodePage);
  }

  NotePage _decodePage(Row row) {
    final deletedAt = row['deleted_at'] as String?;
    return NotePage(
      id: row['id'] as String,
      parentId: row['parent_id'] as String?,
      title: row['title'] as String,
      position: row['position'] as int,
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
      deletedAt: deletedAt == null ? null : DateTime.parse(deletedAt),
      icon: row['icon'] as String?,
      favourite: row['favourite'] == 1,
      appearance: PageAppearance(
        font: PageFont.values.byName(row['font'] as String),
        smallText: row['small_text'] == 1,
        fullWidth: row['full_width'] == 1,
      ),
    );
  }

  @override
  List<NoteBlock> readBlocks(String pageId) {
    final rows = _db.select(
      'SELECT * FROM blocks WHERE page_id = ? ORDER BY parent_block_id, position, id',
      [pageId],
    );
    return List.unmodifiable(
      rows.map((row) {
        final payload = decodeBlockPayload(
          row['payload'] as String,
          row['payload_version'] as int,
        );
        return NoteBlock(
          id: row['id'] as String,
          pageId: row['page_id'] as String,
          parentBlockId: row['parent_block_id'] as String?,
          position: row['position'] as int,
          type: BlockType.values.byName(row['type'] as String),
          runs: payload.runs,
          headingLevel: payload.headingLevel,
          checked: payload.checked,
          color: payload.color,
          rows: payload.rows,
        );
      }),
    );
  }

  @override
  String? findBlockPage(String blockId) =>
      _db
              .select(
                '''
    SELECT page_id FROM blocks JOIN pages ON pages.id = blocks.page_id
    WHERE blocks.id = ? AND pages.deleted_at IS NULL
  ''',
                [blockId],
              )
              .firstOrNull?['page_id']
          as String?;

  @override
  void replaceBlocks(
    String pageId,
    List<NoteBlock> blocks, {
    required DateTime now,
    List<NoteBlock>? expectedBlocks,
  }) {
    validateBlockTree(pageId, blocks);
    _transaction(() {
      final unsupportedPayload = _db.select(
        'SELECT 1 FROM blocks WHERE page_id = ? AND payload_version != ? LIMIT 1',
        [pageId, blockPayloadVersion],
      );
      if (unsupportedPayload.isNotEmpty) {
        throw const FormatException(
          'Cannot replace an unsupported block payload',
        );
      }
      if (expectedBlocks != null) {
        _checkBlocks(readBlocks(pageId), expectedBlocks);
      }
      _writeBlocks(pageId, blocks, now);
    });
  }

  @override
  void moveBlockToPage({
    required String blockId,
    required String sourcePageId,
    required String destinationPageId,
    required DateTime now,
    required List<NoteBlock> expectedSource,
  }) {
    if (sourcePageId == destinationPageId) return;
    _transaction(() {
      final source = readBlocks(sourcePageId);
      _checkBlocks(source, expectedSource);
      if (!source.any((block) => block.id == blockId)) {
        throw ArgumentError.value(
          blockId,
          'blockId',
          'Must name a block on the source page',
        );
      }
      final destination = readBlocks(destinationPageId);
      final ids = blockSubtreeIds(source, blockId);
      final lastRoot = destination
          .where((block) => block.parentBlockId == null)
          .lastOrNull;
      _writeBlocks(
        sourcePageId,
        source.where((block) => !ids.contains(block.id)),
        now,
      );
      _writeBlocks(destinationPageId, [
        ...destination,
        for (final block in source)
          if (ids.contains(block.id))
            block.id == blockId
                ? block.copyWith(
                    pageId: destinationPageId,
                    position: (lastRoot?.position ?? -1) + 1,
                    detach: true,
                  )
                : block.copyWith(pageId: destinationPageId),
      ], now);
    });
  }

  void _checkBlocks(List<NoteBlock> stored, List<NoteBlock> expected) {
    final byId = {for (final block in expected) block.id: _blockContent(block)};
    if (stored.length != expected.length ||
        stored.any((block) => _blockContent(block) != byId[block.id])) {
      throw const PageContentChanged();
    }
  }

  void _writeBlocks(String pageId, Iterable<NoteBlock> blocks, DateTime now) {
    _db.execute(
      'UPDATE pages SET updated_at = ? WHERE id = ? AND deleted_at IS NULL',
      [now.toUtc().toIso8601String(), pageId],
    );
    if (_db.updatedRows == 0) {
      throw ArgumentError.value(pageId, 'pageId', 'Must name an active page');
    }
    _db.execute('DELETE FROM blocks WHERE page_id = ?', [pageId]);
    for (final block in blocks) {
      _db.execute(
        '''
          INSERT INTO blocks(id, page_id, parent_block_id, position, type, payload_version, payload)
          VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
        [
          block.id,
          pageId,
          block.parentBlockId,
          block.position,
          block.type.name,
          blockPayloadVersion,
          encodeBlockPayload(block),
        ],
      );
    }
  }

  (String, String, String?, int, BlockType, String) _blockContent(
    NoteBlock block,
  ) => (
    block.id,
    block.pageId,
    block.parentBlockId,
    block.position,
    block.type,
    encodeBlockPayload(block),
  );

  @override
  void close() => _db.close();
}
