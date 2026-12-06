import 'package:material_ui/material_ui.dart';

import '../../core/models/note_block.dart';
import 'block_types.dart';

const blockColors = {
  BlockColor.normal: ('Default', null),
  BlockColor.red: ('Red', Color(0xFFF7A8AE)),
  BlockColor.amber: ('Amber', Color(0xFFEBC179)),
  BlockColor.green: ('Green', Color(0xFF99D3AD)),
  BlockColor.blue: ('Blue', Color(0xFF9FCBEE)),
  BlockColor.violet: ('Violet', Color(0xFFD0B6F2)),
};

class BlockHandle extends StatelessWidget {
  const BlockHandle({
    required this.block,
    required this.controller,
    required this.onMenuChanged,
    required this.canTurnInto,
    required this.onTurnInto,
    required this.onColor,
    required this.onCopy,
    required this.onDuplicate,
    required this.onMove,
    required this.onDelete,
    super.key,
  });

  final NoteBlock block;
  final MenuController controller;
  final ValueChanged<bool> onMenuChanged;
  final bool Function(BlockChoice) canTurnInto;
  final ValueChanged<BlockChoice> onTurnInto;
  final ValueChanged<BlockColor> onColor;
  final VoidCallback onCopy;
  final VoidCallback onDuplicate;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: controller,
      onOpen: () => onMenuChanged(true),
      onClose: () => onMenuChanged(false),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Text(
            blockTypeLabel(block.type, block.headingLevel),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.swap_horiz),
          menuChildren: [
            for (final choice in blockChoices)
              MenuItemButton(
                onPressed: canTurnInto(choice)
                    ? () => onTurnInto(choice)
                    : null,
                child: Text(blockTypeLabel(choice.type, choice.headingLevel)),
              ),
          ],
          child: const Text('Turn into'),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.palette_outlined),
          menuChildren: [
            for (final entry in blockColors.entries)
              MenuItemButton(
                leadingIcon: Icon(
                  entry.key == block.color
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: entry.value.$2,
                  size: 16,
                ),
                onPressed: () => onColor(entry.key),
                child: Text(entry.value.$1),
              ),
          ],
          child: const Text('Color'),
        ),
        const Divider(height: 8),
        MenuItemButton(
          leadingIcon: const Icon(Icons.link),
          onPressed: onCopy,
          child: const Text('Copy link to block'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.content_copy),
          onPressed: onDuplicate,
          child: const Text('Duplicate'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.drive_file_move_outline),
          onPressed: onMove,
          child: const Text('Move to'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
          child: const Text('Delete'),
        ),
      ],
      builder: (context, menu, _) => Draggable<String>(
        data: block.id,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        maxSimultaneousDrags: 1,
        feedback: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(6),
          child: const Padding(padding: EdgeInsets.all(8), child: _FourDots()),
        ),
        child: IconButton(
          tooltip: 'Block actions',
          mouseCursor: SystemMouseCursors.grab,
          icon: const _FourDots(),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }
}

class _FourDots extends StatelessWidget {
  const _FourDots();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return SizedBox.square(
      dimension: 12,
      child: Wrap(
        spacing: 3,
        runSpacing: 3,
        children: [
          for (var index = 0; index < 4; index++)
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 4),
            ),
        ],
      ),
    );
  }
}
