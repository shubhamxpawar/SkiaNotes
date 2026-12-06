import 'package:material_ui/material_ui.dart';

import 'page_icons.dart';

class PageIconPicker extends StatefulWidget {
  const PageIconPicker({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  State<PageIconPicker> createState() => _PageIconPickerState();
}

class _PageIconPickerState extends State<PageIconPicker> {
  var _search = '';
  late var _emoji =
      widget.selected == null ||
      widget.selected!.startsWith(PageIconMark.emojiPrefix);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = MediaQuery.sizeOf(context);
    final groups = _emoji
        ? pageEmojis
        : {
            'Icons': {for (final label in pageIcons.keys) label: label},
          };
    final query = _search.trim().toLowerCase();
    final results = {
      for (final group in groups.entries)
        group.key: group.value.entries
            .where(
              (choice) => '${choice.key} ${choice.value} ${group.key}'
                  .toLowerCase()
                  .contains(query),
            )
            .toList(),
    }..removeWhere((_, choices) => choices.isEmpty);

    return SizedBox(
      width: (view.width - 20).clamp(0.0, 372.0),
      height: (view.height - 44).clamp(0.0, 390.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Emojis')),
                ButtonSegment(value: false, label: Text('Icons')),
              ],
              selected: {_emoji},
              onSelectionChanged: (values) =>
                  setState(() => _emoji = values.single),
            ),
            const SizedBox(height: 8),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search symbols',
                isDense: true,
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('No matching symbols'))
                  : CustomScrollView(
                      key: ValueKey((_emoji, query)),
                      primary: false,
                      slivers: [
                        for (final group in results.entries) ...[
                          if (_emoji)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  top: 9,
                                  left: 5,
                                  bottom: 4,
                                ),
                                child: Text(
                                  group.key,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            ),
                          SliverGrid.builder(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 46,
                                  mainAxisExtent: 41,
                                ),
                            itemCount: group.value.length,
                            itemBuilder: (context, index) {
                              final choice = group.value[index];
                              final value = _emoji
                                  ? '${PageIconMark.emojiPrefix}${choice.value}'
                                  : choice.key;
                              return IconButton(
                                tooltip: choice.key,
                                isSelected: value == widget.selected,
                                style: IconButton.styleFrom(
                                  backgroundColor: value == widget.selected
                                      ? theme.colorScheme.primary.withValues(
                                          alpha: .18,
                                        )
                                      : null,
                                ),
                                icon: PageIconMark(value: value, size: 21),
                                onPressed: () => widget.onSelected(value),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
            ),
            if (widget.selected != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => widget.onSelected(null),
                  child: const Text('Remove icon'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
