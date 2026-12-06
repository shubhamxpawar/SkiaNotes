import '../models/note_block.dart';

Set<String> blockSubtreeIds(Iterable<NoteBlock> blocks, String rootId) {
  final children = <String, List<String>>{};
  for (final block in blocks) {
    final parent = block.parentBlockId;
    if (parent != null) (children[parent] ??= []).add(block.id);
  }
  final result = <String>{};
  final pending = [rootId];
  while (pending.isNotEmpty) {
    final id = pending.removeLast();
    if (result.add(id)) pending.addAll(children[id] ?? const []);
  }
  return result;
}

void validateBlockTree(String pageId, Iterable<NoteBlock> blocks) {
  final byId = <String, NoteBlock>{};
  for (final block in blocks) {
    if (block.pageId != pageId) {
      throw ArgumentError.value(block.pageId, 'block.pageId', 'Page mismatch');
    }
    if (byId.containsKey(block.id)) {
      throw ArgumentError.value(block.id, 'block.id', 'Duplicate block ID');
    }
    byId[block.id] = block;
  }

  final verified = <String>{};
  for (final id in byId.keys) {
    final path = <String>{};
    String? ancestorId = id;
    while (ancestorId != null && !verified.contains(ancestorId)) {
      if (!path.add(ancestorId)) {
        throw ArgumentError.value(
          ancestorId,
          'parentBlockId',
          'Block parent cycle',
        );
      }
      final ancestor = byId[ancestorId];
      if (ancestor == null) {
        throw ArgumentError.value(
          ancestorId,
          'parentBlockId',
          'Missing parent block',
        );
      }
      ancestorId = ancestor.parentBlockId;
    }
    verified.addAll(path);
  }
}
