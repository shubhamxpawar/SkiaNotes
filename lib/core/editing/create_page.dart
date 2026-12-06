import '../models/note_page.dart';

NotePage createPage(
  Iterable<NotePage> pages, {
  required String id,
  required String title,
  required DateTime now,
  String? parentId,
}) {
  if (id.isEmpty) {
    throw ArgumentError.value(id, 'id', 'Must not be empty');
  }
  var hasParent = parentId == null;
  var position = 0;
  for (final page in pages) {
    if (page.id == id) {
      throw ArgumentError.value(id, 'id', 'Page ID already exists');
    }
    if (page.id == parentId && page.deletedAt == null) {
      hasParent = true;
    }
    if (page.parentId == parentId && page.position >= position) {
      position = page.position + 1;
    }
  }
  if (!hasParent) {
    throw ArgumentError.value(parentId, 'parentId', 'Must name an active page');
  }

  final timestamp = now.toUtc();
  return NotePage(
    id: id,
    parentId: parentId,
    title: title,
    position: position,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
}
