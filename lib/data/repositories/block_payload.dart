import 'dart:convert';

import '../../core/models/note_block.dart';

const blockPayloadVersion = 1;

String encodeBlockPayload(NoteBlock block) {
  return jsonEncode({
    'headingLevel': block.headingLevel,
    'checked': block.checked,
    if (block.color != BlockColor.normal) 'color': block.color.name,
    if (block.rows.isNotEmpty) 'rows': block.rows,
    'runs': [
      for (final run in block.runs)
        {
          'text': run.text,
          'bold': run.bold,
          'italic': run.italic,
          'code': run.code,
          'targetPageId': run.targetPageId,
        },
    ],
  });
}

({
  int? headingLevel,
  bool? checked,
  BlockColor color,
  List<InlineRun> runs,
  List<List<String>> rows,
})
decodeBlockPayload(String payload, int version) {
  if (version != blockPayloadVersion) {
    throw FormatException('Unsupported block payload version: $version');
  }
  final decoded = jsonDecode(payload);
  return switch (decoded) {
    {
      'headingLevel': final int? level,
      'checked': final bool? checked,
      'runs': final List<Object?> runs,
    } =>
      (
        headingLevel: level,
        checked: checked,
        color: switch ((decoded as Map<String, Object?>)['color']) {
          null => BlockColor.normal,
          final String name => BlockColor.values.byName(name),
          _ => throw const FormatException('Invalid block color'),
        },
        runs: runs.map(_decodeRun).toList(),
        rows: _decodeRows(decoded['rows']),
      ),
    _ => throw const FormatException('Invalid block payload'),
  };
}

List<List<String>> _decodeRows(Object? value) => switch (value) {
  null => const [],
  final List<Object?> rows => [
    for (final row in rows)
      switch (row) {
        final List<Object?> cells => cells.cast<String>(),
        _ => throw const FormatException('Invalid table row'),
      },
  ],
  _ => throw const FormatException('Invalid table rows'),
};

InlineRun _decodeRun(Object? value) {
  return switch (value) {
    {
      'text': final String text,
      'bold': final bool bold,
      'italic': final bool italic,
      'code': final bool code,
      'targetPageId': final String? target,
    } =>
      InlineRun(
        text: text,
        bold: bold,
        italic: italic,
        code: code,
        targetPageId: target,
      ),
    _ => throw const FormatException('Invalid text run'),
  };
}
