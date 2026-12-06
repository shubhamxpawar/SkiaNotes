import '../../core/models/note_block.dart';

typedef BlockChoice = ({BlockType type, int? headingLevel});

final blockChoices = [
  for (final type in BlockType.values)
    if (type == BlockType.heading)
      for (var level = 1; level <= 4; level++) (type: type, headingLevel: level)
    else
      (type: type, headingLevel: null),
];

String blockTypeLabel(BlockType type, [int? headingLevel]) => switch (type) {
  BlockType.paragraph => 'Paragraph',
  BlockType.heading => 'Heading ${headingLevel ?? 2}',
  BlockType.bullet => 'Bullet item',
  BlockType.numbered => 'Numbered item',
  BlockType.todo => 'To-do',
  BlockType.divider => 'Divider',
  BlockType.quote => 'Quote',
  BlockType.table => 'Table',
};
