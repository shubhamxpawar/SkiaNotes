import '../models/note_page.dart';

List<NotePage> orderPagesForMove(
  Iterable<NotePage> pages, {
  required String id,
  required String? parentId,
  int? siblingIndex,
}) {
  final active = {
    for (final page in pages)
      if (page.deletedAt == null) page.id: page,
  };
  final moved = active[id];
  if (moved == null) {
    throw ArgumentError.value(id, 'id', 'Must name an active page');
  }

  final visited = {id};
  var ancestorId = parentId;
  while (ancestorId != null) {
    if (!visited.add(ancestorId)) {
      throw ArgumentError.value(parentId, 'parentId', 'Page parent cycle');
    }
    final ancestor = active[ancestorId];
    if (ancestor == null) {
      throw ArgumentError.value(ancestorId, 'parentId', 'Missing parent page');
    }
    ancestorId = ancestor.parentId;
  }

  final siblings =
      active.values
          .where((page) => page.parentId == parentId && page.id != id)
          .toList()
        ..sort((a, b) {
          final byPosition = a.position.compareTo(b.position);
          return byPosition == 0 ? a.id.compareTo(b.id) : byPosition;
        });
  siblings.insert(siblingIndex ?? siblings.length, moved);
  return siblings;
}
