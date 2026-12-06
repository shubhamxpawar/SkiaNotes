import '../models/note_block.dart';

final class MarkdownBlock {
  const MarkdownBlock(
    this.type, {
    this.text = '',
    this.headingLevel,
    this.checked,
    this.rows = const [],
    this.indent = 0,
  });

  final BlockType type;
  final String text;
  final int? headingLevel;
  final bool? checked;
  final List<List<String>> rows;
  final int indent;
}

final _heading = RegExp(r'^ {0,3}(#{1,6})[ \t]+(.*)$');
final _todo = RegExp(r'^ {0,3}[-*+][ \t]+\[([ xX])\][ \t]+(.*)$');
final _shortTodo = RegExp(r'^\[([ xX]?)\](?:[ \t]+(.*)|$)');
final _quote = RegExp(r'^[|>](?:[ \t]+(.*)|$)');
final _bullet = RegExp(r'^ {0,3}[-*+][ \t]+(.*)$');
final _numbered = RegExp(r'^ {0,3}\d{1,9}\.[ \t]+(.*)$');
final _fenceOpening = RegExp(r'^ {0,3}(`{3,}|~{3,})');
final _tableRule = RegExp(r'^:?-{3,}:?$');

MarkdownBlock? markdownShortcut(String line, {int indent = 0}) {
  if (line.contains('\n')) return null;
  if (line.trim() == '---') {
    return const MarkdownBlock(BlockType.divider);
  }
  final quote = _quote.firstMatch(line);
  if (quote != null) {
    return MarkdownBlock(BlockType.quote, text: quote[1] ?? '');
  }
  final heading = _heading.firstMatch(line);
  if (heading != null) {
    return MarkdownBlock(
      BlockType.heading,
      text: heading[2]!,
      headingLevel: heading[1]!.length,
    );
  }
  final todo = _todo.firstMatch(line) ?? _shortTodo.firstMatch(line);
  if (todo != null) {
    return MarkdownBlock(
      BlockType.todo,
      text: todo[2] ?? '',
      checked: todo[1]!.trim().isNotEmpty,
      indent: indent,
    );
  }
  final bullet = _bullet.firstMatch(line);
  if (bullet != null) {
    return MarkdownBlock(BlockType.bullet, text: bullet[1]!, indent: indent);
  }
  final numbered = _numbered.firstMatch(line);
  if (numbered != null) {
    return MarkdownBlock(
      BlockType.numbered,
      text: numbered[1]!,
      indent: indent,
    );
  }
  return null;
}

Iterable<MarkdownBlock> readMarkdownBlocks(String source) sync* {
  MarkdownBlock paragraph(List<String> lines) =>
      MarkdownBlock(BlockType.paragraph, text: lines.join('\n'));

  final lines = source
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n');
  final pending = <String>[];
  String? fence;
  var canNestList = false;
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    if (fence != null) {
      pending.add(line);
      final trimmed = line.trim();
      if (trimmed.startsWith(fence) &&
          trimmed.codeUnits.every((unit) => unit == fence!.codeUnitAt(0))) {
        yield paragraph(pending);
        pending.clear();
        fence = null;
      }
      continue;
    }

    final header = _tableCells(line);
    final rule = header != null && index + 1 < lines.length
        ? _tableCells(lines[index + 1])
        : null;
    if (header != null &&
        rule != null &&
        header.length == rule.length &&
        rule.every(_tableRule.hasMatch)) {
      if (pending.isNotEmpty) {
        yield paragraph(pending);
        pending.clear();
      }
      final rows = [header];
      index++;
      while (index + 1 < lines.length) {
        final row = _tableCells(lines[index + 1]);
        if (row == null || row.length > header.length) break;
        rows.add([...row, ...List.filled(header.length - row.length, '')]);
        index++;
      }
      yield MarkdownBlock(BlockType.table, rows: rows);
      canNestList = false;
      continue;
    }

    final opening = _fenceOpening.firstMatch(line);
    final trimmed = line.trimLeft();
    final indent = line
        .substring(0, line.length - trimmed.length)
        .replaceAll('\t', '    ')
        .length;
    final candidate = line.startsWith('|') && (header?.length ?? 0) > 1
        ? null
        : markdownShortcut(trimmed, indent: indent);
    final block =
        indent == 0 ||
            (indent >= 2 && canNestList && candidate?.type.isListItem == true)
        ? candidate
        : null;
    if (trimmed.isNotEmpty) {
      canNestList = opening == null && block?.type.isListItem == true;
    }
    if (line.trim().isEmpty || opening != null || block != null) {
      if (pending.isNotEmpty) {
        yield paragraph(pending);
        pending.clear();
      }
      if (opening != null) {
        fence = opening[1];
        pending.add(line);
      } else if (block != null) {
        yield block;
      }
    } else {
      pending.add(line);
    }
  }
  if (pending.isNotEmpty) yield paragraph(pending);
}

List<String>? _tableCells(String source) {
  final line = source.trim();
  final cells = <String>[];
  final cell = StringBuffer();
  for (var index = 0; index < line.length; index++) {
    final char = line[index];
    if (char == r'\' &&
        index + 1 < line.length &&
        (line[index + 1] == '|' || line[index + 1] == r'\')) {
      cell.write(line[++index]);
    } else if (char == '|') {
      cells.add(cell.toString().trim());
      cell.clear();
    } else {
      cell.write(char);
    }
  }
  if (cells.isEmpty) return null;
  if (line.startsWith('|')) cells.removeAt(0);
  if (!line.endsWith('|') || cell.isNotEmpty) cells.add(cell.toString().trim());
  return cells.isEmpty ? null : cells;
}

String _writeTable(List<List<String>> rows) {
  String row(List<String> cells) =>
      '| ${cells.map((cell) => cell.replaceAll(r'\', r'\\').replaceAll('|', r'\|').replaceAll('\n', '<br>')).join(' | ')} |';
  return [
    row(rows.first),
    row(List.filled(rows.first.length, '---')),
    ...rows.skip(1).map(row),
  ].join('\n');
}

String writeMarkdownBlocks(Iterable<NoteBlock> blocks) {
  final children = <String?, List<NoteBlock>>{};
  for (final block in blocks) {
    (children[block.parentBlockId] ??= []).add(block);
  }
  final pending = [
    for (final block in (children[null] ?? []).reversed) (block, ''),
  ];
  final result = StringBuffer();
  final previous = <String?, (BlockType, int)>{};
  while (pending.isNotEmpty) {
    final (block, indent) = pending.removeLast();
    final prior = previous[block.parentBlockId];
    final sameList = prior?.$1 == block.type && block.type.isListItem;
    final number = block.type == BlockType.numbered
        ? (sameList ? prior!.$2 + 1 : 1)
        : 0;
    if (previous.isNotEmpty) {
      result.write(sameList || indent.isNotEmpty ? '\n' : '\n\n');
    }

    final prefix = switch (block.type) {
      BlockType.paragraph => '',
      BlockType.heading => '${'#' * block.headingLevel!} ',
      BlockType.bullet => '- ',
      BlockType.numbered => '$number. ',
      BlockType.todo => block.checked! ? '- [x] ' : '- [ ] ',
      BlockType.divider => '---',
      BlockType.quote => '> ',
      BlockType.table => '',
    };
    final text = block.type == BlockType.table
        ? _writeTable(block.rows)
        : block.runs.map(_writeRun).join();
    final continuation = block.type == BlockType.quote
        ? prefix
        : ' ' * prefix.length;
    result.write(
      '$indent$prefix${text.replaceAll('\n', '\n$indent$continuation')}',
    );
    previous[block.parentBlockId] = (block.type, number);
    final childIndent =
        indent + ' ' * (block.type == BlockType.numbered ? prefix.length : 2);
    pending.addAll(
      (children[block.id] ?? []).reversed.map((child) => (child, childIndent)),
    );
  }
  return result.toString();
}

String _writeRun(InlineRun run) {
  var text = run.text;
  if (run.code) {
    final ticks = RegExp(r'`+')
        .allMatches(text)
        .fold(
          0,
          (length, match) =>
              match[0]!.length > length ? match[0]!.length : length,
        );
    final delimiter = '`' * (ticks + 1);
    text = ticks == 0
        ? '$delimiter$text$delimiter'
        : '$delimiter $text $delimiter';
  }
  if (run.bold) text = '**$text**';
  if (run.italic) text = '*$text*';
  final target = run.targetPageId;
  if (target != null) {
    final path = Uri(pathSegments: ['pages', target]);
    text = '[${text.replaceAll(']', r'\]')}]($path)';
  }
  return text;
}
