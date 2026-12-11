import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/note_page.dart';
import '../theme/notes_theme.dart';
import 'page_icons.dart';

class PageLibrary extends StatefulWidget {
  const PageLibrary({
    required this.header,
    required this.pages,
    required this.childrenByParent,
    required this.expandedIds,
    required this.favouritesExpanded,
    required this.selectedId,
    required this.onSelect,
    required this.onToggle,
    required this.onToggleFavourites,
    required this.onFavourite,
    required this.onRename,
    required this.onDelete,
    required this.moveTargets,
    required this.onMove,
    super.key,
  });

  final Map<String, NotePage> pages;
  final Map<String?, List<NotePage>> childrenByParent;
  final Widget header;
  final Set<String> expandedIds;
  final bool favouritesExpanded;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onToggle;
  final VoidCallback onToggleFavourites;
  final ValueChanged<NotePage> onFavourite;
  final ValueChanged<NotePage> onRename;
  final ValueChanged<NotePage> onDelete;
  final Iterable<(NotePage, String)> Function(NotePage) moveTargets;
  final void Function(NotePage page, NotePage parent) onMove;

  @override
  State<PageLibrary> createState() => _PageLibraryState();
}

class _PageLibraryState extends State<PageLibrary> {
  static const _actionMenuSize = Size(232, 208);
  final _focusNodes = <String, FocusNode>{};
  final _actions = MenuController();
  (String, bool)? _hoveredRow;
  bool _hoveringFavourites = false;
  bool _choosingDestination = false;
  String? _menuPageId;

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

  void _openPageActions(NotePage page, Offset point) {
    final box = context.findRenderObject()! as RenderBox;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final position = box.globalToLocal(
      Offset(
        point.dx.clamp(
          padding.left,
          max(padding.left, size.width - padding.right - _actionMenuSize.width),
        ),
        point.dy.clamp(
          padding.top,
          max(
            padding.top,
            size.height - padding.bottom - _actionMenuSize.height,
          ),
        ),
      ),
    );
    setState(() {
      _menuPageId = page.id;
      _choosingDestination = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menuPageId == page.id) _actions.open(position: position);
    });
  }

  @override
  Widget build(BuildContext context) {
    final favourites = widget.pages.values
        .where((page) => page.favourite)
        .toList();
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
    return Stack(
      fit: StackFit.expand,
      children: [
        Material(
          color: shellColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.header,
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    if (favourites.isNotEmpty) ...[
                      SliverToBoxAdapter(child: _favouritesHeader()),
                      if (widget.favouritesExpanded)
                        _pageList([
                          for (final page in favourites) (page, 0),
                        ], shortcut: true),
                    ],
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(14, 18, 14, 6),
                        child: Text(
                          'Pages',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    _pageList(visible, shortcut: false),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(top: 0, left: 0, child: _pageActionsMenu()),
      ],
    );
  }

  Widget _pageActionsMenu() {
    final menuPage = widget.pages[_menuPageId];
    return MenuAnchor(
      controller: _actions,
      crossAxisUnconstrained: false,
      style: const MenuStyle(
        fixedSize: WidgetStatePropertyAll(_actionMenuSize),
      ),
      menuChildren: [
        if (menuPage != null && _choosingDestination)
          ..._destinationMenu(menuPage)
        else if (menuPage != null) ...[
          MenuItemButton(
            closeOnActivate: false,
            leadingIcon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Icon(
                menuPage.favourite ? Icons.star : Icons.star_border,
                key: ValueKey(menuPage.favourite),
                color: menuPage.favourite ? const Color(0xffffcf70) : null,
              ),
            ),
            onPressed: () => widget.onFavourite(menuPage),
            child: Text(
              menuPage.favourite
                  ? 'Remove from favourites'
                  : 'Add to favourites',
            ),
          ),
          MenuItemButton(
            closeOnActivate: false,
            leadingIcon: const Icon(Icons.drive_file_move_outline),
            onPressed: () => setState(() => _choosingDestination = true),
            child: const Text('Move to page'),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.edit_outlined),
            onPressed: () => widget.onRename(menuPage),
            child: const Text('Rename'),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.delete_outline),
            onPressed: () => widget.onDelete(menuPage),
            child: const Text('Delete page'),
          ),
        ],
      ],
      child: const SizedBox.shrink(),
    );
  }

  List<Widget> _destinationMenu(NotePage page) {
    final pages = widget.moveTargets(page).toList();
    return [
      for (final (parent, path) in pages)
        MenuItemButton(
          leadingIcon: PageIconMark(value: parent.icon, size: 16),
          onPressed: () => widget.onMove(page, parent),
          child: Text(path, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      if (pages.isEmpty)
        const MenuItemButton(child: Text('No available destination')),
    ];
  }

  Widget _favouritesHeader() => MouseRegion(
    onEnter: (_) => setState(() => _hoveringFavourites = true),
    onExit: (_) => setState(() => _hoveringFavourites = false),
    child: Semantics(
      expanded: widget.favouritesExpanded,
      child: InkWell(
        onTap: widget.onToggleFavourites,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Row(
            children: [
              const Text(
                'Favourites',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 4),
              SizedBox.square(
                dimension: 18,
                child: _hoveringFavourites
                    ? Icon(
                        widget.favouritesExpanded
                            ? Icons.expand_more
                            : Icons.chevron_right,
                        size: 16,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _pageList(List<(NotePage, int)> rows, {required bool shortcut}) {
    final indexes = {
      for (final (index, (page, _)) in rows.indexed) ValueKey(page.id): index,
    };
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      sliver: SliverList.builder(
        itemCount: rows.length,
        findChildIndexCallback: (key) => indexes[key],
        itemBuilder: (context, index) {
          final (page, depth) = rows[index];
          return _pageRow(page, depth, shortcut: shortcut);
        },
      ),
    );
  }

  Widget _pageRow(NotePage page, int depth, {required bool shortcut}) {
    final row = (page.id, shortcut);
    final expanded = widget.expandedIds.contains(page.id);
    final hasChildren =
        !shortcut && widget.childrenByParent.containsKey(page.id);
    final selected = page.id == widget.selectedId;
    return MouseRegion(
      key: ValueKey(page.id),
      onEnter: (_) => setState(() => _hoveredRow = row),
      onExit: (_) {
        if (_hoveredRow == row) setState(() => _hoveredRow = null);
      },
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.contextMenu ||
                  (event.logicalKey == LogicalKeyboardKey.f10 &&
                      HardwareKeyboard.instance.isShiftPressed))) {
            final box = node.context!.findRenderObject()! as RenderBox;
            _openPageActions(page, box.localToGlobal(Offset.zero));
            return KeyEventResult.handled;
          }
          return shortcut ? KeyEventResult.ignored : _handleArrow(event, page);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onSecondaryTapUp: (event) =>
              _openPageActions(page, event.globalPosition),
          child: ListTile(
            focusNode: shortcut
                ? null
                : _focusNodes.putIfAbsent(page.id, FocusNode.new),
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
                        expanded ? Icons.expand_more : Icons.chevron_right,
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
            trailing: SizedBox(
              width: 30,
              height: 36,
              child: _hoveredRow == row
                  ? Builder(
                      builder: (context) => IconButton(
                        tooltip: 'Actions for ${page.title}',
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_horiz, size: 18),
                        onPressed: () {
                          final box = context.findRenderObject()! as RenderBox;
                          _openPageActions(
                            page,
                            box.localToGlobal(Offset(0, box.size.height)),
                          );
                        },
                      ),
                    )
                  : null,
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
        ),
      ),
    );
  }
}
