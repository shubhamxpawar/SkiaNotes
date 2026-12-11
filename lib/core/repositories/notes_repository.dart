import '../models/note_block.dart';
import '../models/note_page.dart';

abstract interface class NotesRepository {
  NotePage createPage({
    required String id,
    required String title,
    required DateTime now,
    String? parentId,
  });

  List<NotePage> listPages();

  String? get selectedPageId;

  void selectPage(String id);

  void renamePage(String id, String title, {required DateTime now});

  void setPageIcon(String id, String? icon, {required DateTime now});

  void setPageAppearance(String id, PageAppearance appearance);

  void setPageFavourite(String id, bool favourite);

  void trashPage(String id, {required DateTime now});

  List<NotePage> listTrashedPages();

  void restorePage(String id);

  void movePage(
    String id, {
    required String? parentId,
    required DateTime now,
    int? siblingIndex,
  });

  List<NoteBlock> readBlocks(String pageId);

  String? findBlockPage(String blockId);

  void replaceBlocks(
    String pageId,
    List<NoteBlock> blocks, {
    required DateTime now,
    List<NoteBlock>? expectedBlocks,
  });

  void moveBlockToPage({
    required String blockId,
    required String sourcePageId,
    required String destinationPageId,
    required DateTime now,
    required List<NoteBlock> expectedSource,
  });

  void close();
}

final class PageContentChanged implements Exception {
  const PageContentChanged();
}
