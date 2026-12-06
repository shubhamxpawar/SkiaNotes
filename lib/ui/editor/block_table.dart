import 'package:material_ui/material_ui.dart';

typedef EditTable = List<List<String>> Function(List<List<String>> rows);

class BlockTable extends StatelessWidget {
  const BlockTable({
    required this.rows,
    required this.groupId,
    required this.onChanged,
    required this.onTyping,
    this.color,
    super.key,
  });

  final List<List<String>> rows;
  final Object groupId;
  final ValueChanged<EditTable> onChanged;
  final VoidCallback onTyping;
  final Color? color;

  void _editCell(int row, int column, String value) {
    onTyping();
    onChanged((current) {
      final next = [...current];
      next[row] = [...current[row]]..[column] = value;
      return next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final columns = rows.first.length;
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellWidth = (constraints.maxWidth / columns).clamp(110.0, 240.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: FixedColumnWidth(cellWidth),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: TableBorder.all(
                  color: theme.colorScheme.outlineVariant,
                ),
                children: [
                  for (final (rowIndex, row) in rows.indexed)
                    TableRow(
                      decoration: rowIndex == 0
                          ? BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHigh,
                            )
                          : null,
                      children: [
                        for (final (columnIndex, cell) in row.indexed)
                          Semantics(
                            label:
                                'Row ${rowIndex + 1}, column ${columnIndex + 1}',
                            header: rowIndex == 0,
                            child: TextFormField(
                              key: ValueKey((rowIndex, columnIndex)),
                              groupId: groupId,
                              initialValue: cell,
                              onChanged: (text) =>
                                  _editCell(rowIndex, columnIndex, text),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: color,
                                fontWeight: rowIndex == 0
                                    ? FontWeight.w600
                                    : null,
                              ),
                              decoration: const InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: EdgeInsets.all(8),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            Wrap(
              children: [
                IconButton(
                  tooltip: 'Add row',
                  icon: const Icon(Icons.playlist_add),
                  onPressed: () => onChanged(
                    (current) => [
                      ...current,
                      List.filled(current.first.length, ''),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add column',
                  icon: const Icon(Icons.view_week_outlined),
                  onPressed: () => onChanged(
                    (current) => [
                      for (final row in current) [...row, ''],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove last row',
                  icon: const Icon(Icons.remove),
                  onPressed: rows.length > 1
                      ? () => onChanged(
                          (current) => current.sublist(0, current.length - 1),
                        )
                      : null,
                ),
                IconButton(
                  tooltip: 'Remove last column',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: columns > 1
                      ? () => onChanged(
                          (current) => [
                            for (final row in current)
                              row.sublist(0, row.length - 1),
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
