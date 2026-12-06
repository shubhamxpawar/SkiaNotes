enum BlockType {
  paragraph,
  heading,
  bullet,
  numbered,
  todo,
  divider,
  quote,
  table;

  bool get isListItem => this == bullet || this == numbered || this == todo;
}

enum BlockColor { normal, red, amber, green, blue, violet }

final class InlineRun {
  const InlineRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.code = false,
    this.targetPageId,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool code;
  final String? targetPageId;
}

final class NoteBlock {
  NoteBlock({
    required this.id,
    required this.pageId,
    required this.position,
    required this.type,
    required Iterable<InlineRun> runs,
    this.parentBlockId,
    this.headingLevel,
    this.checked,
    this.color = BlockColor.normal,
    Iterable<Iterable<String>> rows = const [],
  }) : runs = List.unmodifiable(runs),
       rows = List.unmodifiable(
         rows.map((row) => List<String>.unmodifiable(row)),
       ) {
    if (id.isEmpty || pageId.isEmpty || position < 0) {
      throw ArgumentError('A block needs IDs and a nonnegative position');
    }
    final validHeading =
        headingLevel != null && headingLevel! >= 1 && headingLevel! <= 6;
    if (type == BlockType.heading ? !validHeading : headingLevel != null) {
      throw ArgumentError.value(
        headingLevel,
        'headingLevel',
        'Invalid for $type',
      );
    }
    if ((type == BlockType.todo) != (checked != null)) {
      throw ArgumentError.value(checked, 'checked', 'Invalid for $type');
    }
    if ((type == BlockType.table) != this.rows.isNotEmpty ||
        (this.rows.isNotEmpty &&
            (this.rows.first.isEmpty ||
                this.rows.any(
                  (row) => row.length != this.rows.first.length,
                )))) {
      throw ArgumentError('A table needs equally sized, nonempty rows');
    }
  }

  final String id;
  final String pageId;
  final String? parentBlockId;
  final int position;
  final BlockType type;
  final List<InlineRun> runs;
  final int? headingLevel;
  final bool? checked;
  final BlockColor color;
  final List<List<String>> rows;

  NoteBlock copyWith({
    String? id,
    String? pageId,
    int? position,
    String? parentBlockId,
    bool detach = false,
    Iterable<InlineRun>? runs,
    bool? checked,
    BlockColor? color,
    Iterable<Iterable<String>>? rows,
  }) => NoteBlock(
    id: id ?? this.id,
    pageId: pageId ?? this.pageId,
    position: position ?? this.position,
    parentBlockId: detach ? null : parentBlockId ?? this.parentBlockId,
    type: type,
    headingLevel: headingLevel,
    runs: runs ?? this.runs,
    checked: checked ?? this.checked,
    color: color ?? this.color,
    rows: rows ?? this.rows,
  );
}
