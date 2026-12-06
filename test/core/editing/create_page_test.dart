import 'package:flutter_test/flutter_test.dart';
import 'package:local_notes/core/editing/create_page.dart';
import 'package:local_notes/core/models/note_page.dart';

void main() {
  final now = DateTime.utc(2026, 12, 5);

  test('a page cannot reuse an existing ID as its own parent', () {
    final root = createPage([], id: 'p1', title: 'Lab', now: now);
    expect(
      () => createPage(
        [root],
        id: root.id,
        title: 'Notes',
        now: now,
        parentId: root.id,
      ),
      throwsArgumentError,
    );
  });

  test('a child cannot be created under an unknown parent', () {
    expect(
      () => createPage(
        [],
        id: 'p2',
        title: 'Notes',
        now: now,
        parentId: 'missing',
      ),
      throwsArgumentError,
    );
  });

  test('a new child follows the last sibling under its parent', () {
    final pages = [
      NotePage(
        id: 'p1',
        parentId: null,
        title: 'Lab',
        position: 0,
        createdAt: now,
        updatedAt: now,
      ),
      NotePage(
        id: 'p2',
        parentId: 'p1',
        title: 'Methods',
        position: 3,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final child = createPage(
      pages,
      id: 'p3',
      title: 'Results',
      now: now,
      parentId: 'p1',
    );

    expect((child.id, child.parentId, child.position), ('p3', 'p1', 4));
  });
}
