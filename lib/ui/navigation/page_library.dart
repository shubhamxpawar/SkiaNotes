import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/note_page.dart';
import '../theme/notes_theme.dart';
import 'page_icons.dart';

class PageLibrary extends StatefulWidget {
  const PageLibrary({
    required this.header,
    required this.childrenByParent,
    required this.expandedIds,
    required this.selectedId,
    required this.onSelect,
    required this.onToggle,
    super.key,
  });

  final Map<String?, List<NotePage>> childrenByParent;
  final Widget header;
  final Set<String> expandedIds;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onToggle;

  @override
  State<PageLibrary> createState() => _PageLibraryState();
}

class _PageLibraryState extends State<PageLibrary> {
  final _focusNodes = <String, FocusNode>{};

  @override
  void dispose() {
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _handleArrow(KeyEvent event, NotePage page) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final children = widget.childrenByParent[page.id] ?? const <NotePage>[];
    final expanded = widget.expandedIds.contains(page.id);
    if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
        children.isNotEmpty) {
      if (!expanded) {
        widget.onToggle(page.id);
        return KeyEventResult.handled;
      }
      return _focusPage(children.first.id);
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      if (expanded && children.isNotEmpty) {
        widget.onToggle(page.id);
        return KeyEventResult.handled;
      }
      return _focusPage(page.parentId);
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _focusPage(String? id) {
    final node = _focusNodes[id];
    if (node == null || node.context == null) return KeyEventResult.ignored;
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(node);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final pending = [
      for (final page in (widget.childrenByParent[null] ?? []).reversed)
        (page, 0),
    ];
    final visible = <(NotePage, int)>[];
    while (pending.isNotEmpty) {
      final (page, depth) = pending.removeLast();
      visible.add((page, depth));
      if (widget.expandedIds.contains(page.id)) {
        pending.addAll(
          (widget.childrenByParent[page.id] ?? []).reversed.map(
            (child) => (child, depth + 1),
          ),
        );
      }
    }
    final indexes = {
      for (final (index, (page, _)) in visible.indexed)
        ValueKey(page.id): index,
    };
    return Material(
      color: shellColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.header,
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 18, 14, 6),
            child: Text(
              'Pages',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: visible.length,
              findChildIndexCallback: (key) => indexes[key],
              itemBuilder: (context, index) {
                final (page, depth) = visible[index];
                final expanded = widget.expandedIds.contains(page.id);
                final hasChildren = widget.childrenByParent.containsKey(
                  page.id,
                );
                final selected = page.id == widget.selectedId;
                return Focus(
                  key: ValueKey(page.id),
                  canRequestFocus: false,
                  onKeyEvent: (_, event) => _handleArrow(event, page),
                  child: ListTile(
                    focusNode: _focusNodes.putIfAbsent(page.id, FocusNode.new),
                    minTileHeight: 38,
                    minVerticalPadding: 4,
                    horizontalTitleGap: 6,
                    contentPadding: EdgeInsets.only(
                      left: min(depth, 6) * 12.0,
                      right: 8,
                    ),
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasChildren)
                          Semantics(
                            expanded: expanded,
                            child: IconButton(
                              tooltip:
                                  '${expanded ? 'Collapse' : 'Expand'} ${page.title}',
                              onPressed: () => widget.onToggle(page.id),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 36,
                              ),
                              icon: Icon(
                                expanded
                                    ? Icons.expand_more
                                    : Icons.chevron_right,
                                size: 18,
                              ),
                            ),
                          )
                        else
                          const SizedBox(width: 32),
                        PageIconMark(value: page.icon, size: 16),
                      ],
                    ),
                    title: Text(
                      page.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    selected: selected,
                    shape: selected
                        ? Border(
                            left: BorderSide(
                              color: Theme.of(context).colorScheme.primary,
                              width: 3,
                            ),
                          )
                        : null,
                    selectedTileColor: selectionColor,
                    onTap: () => widget.onSelect(page.id),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
