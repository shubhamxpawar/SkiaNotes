import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerAddedEvent,
        PointerDownEvent,
        PointerEvent,
        PointerHoverEvent,
        PointerMoveEvent;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/note_id.dart';
import '../../core/models/note_page.dart';
import '../../core/repositories/notes_repository.dart';
import '../editor/page_editor.dart';
import '../navigation/page_icon_picker.dart';
import '../navigation/page_icons.dart';
import '../navigation/page_library.dart';
import '../theme/fading_controls.dart';
import 'edited_timestamp.dart';
import 'page_appearance_menu.dart';

class Workspace extends StatefulWidget {
  const Workspace({required this.repository, super.key});

  final NotesRepository repository;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  static const _defaultPageTitle = 'New page';

  Map<String, NotePage> _pages = {};
  String? _selectedId;
  bool _libraryOpen = true;
  bool _favouritesExpanded = true;
  bool _readFailed = false;
  bool _editorDirty = false;
  bool _controlsVisible = true;
  bool _hoveringTitle = false;
  Timer? _controlsIdle;
  late final AppLifecycleListener _lifecycle;
  final _expandedIds = <String>{};
  final _scaffold = GlobalKey<ScaffoldState>();
  final _pageIconMenu = MenuController();
  var _editor = GlobalKey<PageEditorState>();
  final _newTitle = TextEditingController();
  final _titleFocus = FocusNode();
  String? _titlePromptId;
  Timer? _titleSave;

  @override
  void initState() {
    super.initState();
    _newTitle.addListener(_scheduleTitleSave);
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async =>
          _canLeaveEditor() ? AppExitResponse.exit : AppExitResponse.cancel,
    );
    _loadPages(restoreSelection: true);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_notePointerActivity);
    final page = _pages[_selectedId];
    if (page != null) {
      _expandedIds.addAll(_ancestors(page).map((ancestor) => ancestor.id));
      _showControls();
    }
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _notePointerActivity,
    );
    _controlsIdle?.cancel();
    _lifecycle.dispose();
    _titleSave?.cancel();
    _titleFocus.dispose();
    _newTitle.dispose();
    super.dispose();
  }

  void _notePointerActivity(PointerEvent event) {
    if (event is PointerAddedEvent ||
        event is PointerDownEvent ||
        ((event is PointerHoverEvent || event is PointerMoveEvent) &&
            event.delta != Offset.zero)) {
      _showControls();
    }
  }

  void _showControls() {
    if (_selectedId == null) return;
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _controlsIdle?.cancel();
    _controlsIdle = Timer(const Duration(seconds: 5), _hideControls);
  }

  void _hideControls() {
    _controlsIdle?.cancel();
    if (!_controlsVisible) return;
    _editor.currentState?.closeBlockMenu();
    setState(() => _controlsVisible = false);
  }

  void _loadPages({bool restoreSelection = false}) {
    try {
      final pages = {
        for (final page in widget.repository.listPages()) page.id: page,
      };
      if (restoreSelection) _selectedId = widget.repository.selectedPageId;
      _pages = pages;
      _readFailed = false;
    } catch (_) {
      _readFailed = true;
    }
  }

  void _recordEdit(String id, DateTime now) {
    final page = _pages[id];
    if (page != null) setState(() => _pages[id] = page.withUpdatedAt(now));
  }

  void _createPage({String? parentId}) {
    if (!_canLeaveEditor()) return;
    final id = newNoteId();
    try {
      widget.repository.createPage(
        id: id,
        title: _defaultPageTitle,
        now: DateTime.now(),
        parentId: parentId,
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create the page. Try again.')),
      );
      return;
    }
    setState(() {
      if (parentId != null) _expandedIds.add(parentId);
      _loadPages();
    });
    if (_selectPage(id)) {
      if (_pages[id] case final page?) _startNaming(page, newPage: true);
      if (_scaffold.currentState?.isDrawerOpen == true) {
        _scaffold.currentState?.closeDrawer();
      }
    }
  }

  void _startNaming(NotePage page, {bool newPage = false}) {
    final title = newPage ? '' : page.title;
    _newTitle.value = TextEditingValue(
      text: title,
      selection: TextSelection(baseOffset: 0, extentOffset: title.length),
    );
    setState(() => _titlePromptId = page.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _titlePromptId == page.id) _titleFocus.requestFocus();
    });
  }

  void _scheduleTitleSave() {
    _titleSave?.cancel();
    if (_titlePromptId == null || _hasTitleComposition) return;
    _titleSave = Timer(const Duration(milliseconds: 400), _saveTitle);
  }

  bool get _hasTitleComposition {
    final value = _newTitle.value;
    return value.isComposingRangeValid && !value.composing.isCollapsed;
  }

  bool _saveTitle() {
    final id = _titlePromptId;
    if (id == null) return true;
    if (_hasTitleComposition) return false;
    final draft = _newTitle.text.trim();
    final title = draft.isEmpty ? _defaultPageTitle : draft;
    if (_pages[id]?.title == title) return true;
    try {
      widget.repository.renamePage(id, title, now: DateTime.now());
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not rename the page. Try again.')),
      );
      return false;
    }
    setState(_loadPages);
    return true;
  }

  bool _finishNaming() {
    if (_titlePromptId == null) return true;
    _titleSave?.cancel();
    if (!_saveTitle()) return false;
    setState(() => _titlePromptId = null);
    return true;
  }

  bool _canLeaveEditor() {
    if (!_finishNaming()) return false;
    if (!_editorDirty) return true;
    if (_editor.currentState?.flush() == true) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Save or revert your draft before leaving this page.'),
      ),
    );
    return false;
  }

  bool _selectPage(String id) {
    if (id != _selectedId && !_canLeaveEditor()) return false;
    try {
      widget.repository.selectPage(id);
      if (id != _selectedId) _pageIconMenu.close();
      setState(() {
        if (id != _selectedId) {
          _editor = GlobalKey<PageEditorState>();
          _hoveringTitle = false;
        }
        _selectedId = id;
      });
      _showControls();
      return true;
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not select the page. Try again.')),
      );
      return false;
    }
  }

  void _setAppearance(
    String id,
    PageAppearance Function(PageAppearance) change,
  ) {
    final page = _pages[id];
    if (page == null) return;
    try {
      widget.repository.setPageAppearance(id, change(page.appearance));
      setState(_loadPages);
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not change the page appearance.')),
      );
    }
  }

  void _toggleFavourite(NotePage page) {
    try {
      widget.repository.setPageFavourite(page.id, !page.favourite);
      setState(_loadPages);
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not change favourites.')),
      );
    }
  }

  void _renameFromLibrary(NotePage page) {
    if (!_selectPage(page.id)) return;
    _scaffold.currentState?.closeDrawer();
    if (_titlePromptId != page.id) {
      _startNaming(_pages[page.id] ?? page);
    } else {
      _titleFocus.requestFocus();
    }
  }

  void _deletePage(NotePage page) {
    if (!_canLeaveEditor()) return;
    try {
      widget.repository.trashPage(page.id, now: DateTime.now());
      setState(() {
        _loadPages();
        if (_selectedId != null && !_pages.containsKey(_selectedId)) {
          _pageIconMenu.close();
          _selectedId = null;
          _editor = GlobalKey<PageEditorState>();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved “${page.title}” to Trash.')),
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete the page. Try again.')),
      );
    }
  }

  Future<void> _openTrash() async {
    try {
      final pages = widget.repository.listTrashedPages();
      final id = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Trash'),
          children: [
            for (final page in pages)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(page.id),
                child: Text('Restore ${page.title}'),
              ),
            if (pages.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text('Trash is empty.'),
              ),
          ],
        ),
      );
      if (!mounted || id == null) return;
      widget.repository.restorePage(id);
      setState(() => _loadPages(restoreSelection: _selectedId == null));
      _showControls();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open or restore from Trash.')),
      );
    }
  }

  bool _setPageIcon(NotePage page, String? icon) {
    try {
      widget.repository.setPageIcon(page.id, icon, now: DateTime.now());
      setState(_loadPages);
      return true;
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not change the page icon.')),
      );
      return false;
    }
  }

  Widget _pageIconButton(NotePage page) {
    return MenuAnchor(
      key: ValueKey(page.id),
      controller: _pageIconMenu,
      menuChildren: [
        PageIconPicker(
          selected: page.icon,
          onSelected: (value) {
            if (_setPageIcon(page, value)) _pageIconMenu.close();
          },
        ),
      ],
      builder: (_, controller, _) => IconButton(
        tooltip: 'Change page icon',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: page.icon == null && !_hoveringTitle
            ? const SizedBox.square(dimension: 23)
            : PageIconMark(
                value: page.icon,
                fallback: Icons.emoji_emotions_outlined,
                size: 23,
              ),
      ),
    );
  }

  Future<void> _openBlockLink() async {
    String message;
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
      if (!mounted) return;
      final link = Uri.tryParse(text.trim());
      if (link == null ||
          !const {blockLinkScheme, 'local-notes'}.contains(link.scheme) ||
          link.host != 'block' ||
          link.pathSegments.length != 1) {
        message = 'Copy a local block link first.';
      } else {
        final id = link.pathSegments.single;
        final pageId = widget.repository.findBlockPage(id);
        if (_pages[pageId] case final page?) {
          if (_selectPage(page.id)) {
            setState(
              () => _expandedIds.addAll(
                _ancestors(page).map((ancestor) => ancestor.id),
              ),
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _selectedId == page.id) {
                _editor.currentState?.focusBlock(id);
              }
            });
          }
          return;
        }
        message = 'This block could not be found.';
      }
    } catch (_) {
      message = 'Could not open the block link.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Iterable<(NotePage, String)> _moveTargets(NotePage page) {
    final children = _groupPages();
    final excluded = {page.id};
    final pending = [page.id];
    while (pending.isNotEmpty) {
      for (final child
          in children[pending.removeLast()] ?? const <NotePage>[]) {
        if (excluded.add(child.id)) pending.add(child.id);
      }
    }
    return _pages.values
        .where((candidate) => !excluded.contains(candidate.id))
        .map(
          (candidate) => (
            candidate,
            [
              ..._ancestors(candidate).map((ancestor) => ancestor.title),
              candidate.title,
            ].join('  ›  '),
          ),
        );
  }

  Future<void> _chooseParent(NotePage page) async {
    final targets = _moveTargets(page)
        .where((target) => target.$1.id != page.parentId);
    final parent = await showDialog<({String? id})>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Move page'),
        children: [
          if (page.parentId != null)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop((id: null)),
              child: const Text('Top level'),
            ),
          for (final (target, path) in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop((id: target.id)),
              child: Text(path),
            ),
          if (page.parentId == null && targets.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Text('There is no available parent page.'),
            ),
        ],
      ),
    );
    if (!mounted || parent == null) return;
    _movePage(page, parentId: parent.id);
  }

  void _movePage(
    NotePage page, {
    required String? parentId,
    int? siblingIndex,
  }) {
    try {
      widget.repository.movePage(
        page.id,
        parentId: parentId,
        siblingIndex: siblingIndex,
        now: DateTime.now(),
      );
      setState(() {
        _loadPages();
        final moved = _pages[page.id];
        if (moved != null) {
          _expandedIds.addAll(_ancestors(moved).map((ancestor) => ancestor.id));
        }
      });
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not move the page. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_selectedId];
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 800;
        final library = PageLibrary(
          header: _libraryHeader(showCreate: !narrow),
          pages: _pages,
          childrenByParent: _groupPages(),
          expandedIds: _expandedIds,
          favouritesExpanded: _favouritesExpanded,
          selectedId: _selectedId,
          onToggleFavourites: () =>
              setState(() => _favouritesExpanded = !_favouritesExpanded),
          onFavourite: _toggleFavourite,
          onRename: _renameFromLibrary,
          onDelete: _deletePage,
          moveTargets: _moveTargets,
          onMove: (page, parent) => _movePage(page, parentId: parent.id),
          onToggle: (id) => setState(() {
            if (!_expandedIds.add(id)) _expandedIds.remove(id);
          }),
          onSelect: (id) {
            if (_selectPage(id) && narrow) {
              _scaffold.currentState?.closeDrawer();
            }
          },
        );
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.backslash,
              control: true,
              includeRepeats: false,
            ): () =>
                _toggleLibrary(narrow),
          },
          child: Focus(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (!_controlsVisible &&
                  event is KeyDownEvent &&
                  (event.logicalKey == LogicalKeyboardKey.escape ||
                      event.logicalKey == LogicalKeyboardKey.tab)) {
                _showControls();
              }
              return KeyEventResult.ignored;
            },
            child: _workspaceScaffold(page, scheme, narrow, library),
          ),
        );
      },
    );
  }

  Widget _workspaceScaffold(
    NotePage? page,
    ColorScheme scheme,
    bool narrow,
    PageLibrary library,
  ) {
    return Scaffold(
      key: _scaffold,
      drawer: narrow ? Drawer(width: 280, child: library) : null,
      body: Row(
        children: [
          if (!narrow && _libraryOpen) ...[
            SizedBox(width: 232, child: library),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            child: Material(
              color: scheme.surface,
              child: Column(
                children: [
                  FadingControls(
                    visible: page == null || _controlsVisible,
                    child: Column(
                      children: [
                        _documentBar(page, narrow: narrow),
                        const Divider(height: 1),
                      ],
                    ),
                  ),
                  Expanded(child: _buildDocument(page)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggleLibrary(bool narrow) {
    if (narrow) {
      final scaffold = _scaffold.currentState;
      if (scaffold?.isDrawerOpen == true) {
        scaffold?.closeDrawer();
      } else {
        scaffold?.openDrawer();
      }
    } else {
      setState(() => _libraryOpen = !_libraryOpen);
    }
  }

  Widget _libraryHeader({required bool showCreate}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/branding/skianotes.png',
                width: 31,
                height: 31,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'SkiaNotes',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Trash',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: _readFailed ? null : _openTrash,
              ),
            ],
          ),
          if (showCreate) ...[const SizedBox(height: 12), _newPageButton()],
        ],
      ),
    );
  }

  Widget _newPageButton() {
    final text = Theme.of(context).colorScheme.onSurface;
    return FilledButton(
      onPressed: _readFailed ? null : _createPage,
      style: FilledButton.styleFrom(
        backgroundColor: text.withValues(alpha: .08),
        foregroundColor: text,
      ),
      child: const Text('New page'),
    );
  }

  Widget _documentBar(NotePage? page, {required bool narrow}) {
    final parent = _pages[page?.parentId];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Library',
            icon: const Icon(Icons.view_sidebar_outlined, size: 20),
            onPressed: () => _toggleLibrary(narrow),
          ),
          Expanded(
            flex: narrow ? 1 : 3,
            child: Row(
              children: [
                if (parent != null && !narrow) ...[
                  Flexible(
                    child: TextButton(
                      onPressed: () => _selectPage(parent.id),
                      child: Text(
                        parent.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 16),
                ],
                Flexible(
                  child: Text(
                    page?.title ?? 'Workspace',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          if (narrow || !_libraryOpen) _newPageButton(),
          if (page != null) ...[
            Flexible(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: EditedTimestamp(editedAt: page.updatedAt),
              ),
            ),
            _pageActions(page),
          ],
        ],
      ),
    );
  }

  Map<String?, List<NotePage>> _groupPages() {
    final childrenByParent = <String?, List<NotePage>>{};
    for (final page in _pages.values) {
      (childrenByParent[page.parentId] ??= []).add(page);
    }
    return childrenByParent;
  }

  Widget _buildDocument(NotePage? page) {
    final appearance = page?.appearance ?? const PageAppearance();
    final theme = Theme.of(context);
    final pageText = theme.textTheme.apply(
      fontFamily: pageFontFamily(appearance.font),
      fontFamilyFallback: pageFontFallback(appearance.font),
      fontSizeFactor: appearance.smallText ? .90 : 1,
    );
    return Theme(
      data: theme.copyWith(textTheme: pageText),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: appearance.fullWidth ? double.infinity : 744,
          ),
          child: ListView(
            key: ValueKey(page?.id),
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              if (_readFailed) ...[
                const Text('Could not read the workspace.'),
                TextButton(
                  onPressed: () => setState(
                    () => _loadPages(restoreSelection: _pages.isEmpty),
                  ),
                  child: const Text('Retry'),
                ),
              ],
              if (page == null && !_readFailed)
                Text(
                  _pages.isEmpty
                      ? 'Create a page to get started.'
                      : 'Choose a page.',
                )
              else if (page != null) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: MouseRegion(
                    onEnter: (_) => setState(() => _hoveringTitle = true),
                    onExit: (_) => setState(() => _hoveringTitle = false),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(width: 40, child: _pageIconButton(page)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Semantics(
                            label: 'Page title',
                            header: true,
                            child: _pageTitle(
                              page,
                              pageText.headlineMedium?.apply(
                                fontSizeFactor: 1.18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                PageEditor(
                  key: _editor,
                  pageId: page.id,
                  repository: widget.repository,
                  onDirtyChanged: (dirty) => _editorDirty = dirty,
                  onEdited: _recordEdit,
                  controlsVisible: _controlsVisible,
                  onTyping: _hideControls,
                ),
                for (final child in _pages.values.where(
                  (candidate) => candidate.parentId == page.id,
                ))
                  Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Tooltip(
                        message: 'Open page: ${child.title}',
                        child: TextButton.icon(
                          onPressed: () => _selectPage(child.id),
                          icon: PageIconMark(value: child.icon, size: 16),
                          label: Text(
                            child.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageTitle(NotePage page, TextStyle? baseStyle) {
    final style = baseStyle?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
    );
    if (_titlePromptId != page.id) {
      return Tooltip(
        message: 'Rename page',
        child: InkWell(
          onTap: () => _startNaming(page),
          child: Text(page.title, style: style),
        ),
      );
    }
    return TextField(
      controller: _newTitle,
      focusNode: _titleFocus,
      textInputAction: TextInputAction.done,
      style: style,
      decoration: const InputDecoration(
        hintText: _defaultPageTitle,
        border: InputBorder.none,
        isCollapsed: true,
      ),
      onSubmitted: (_) {
        if (_finishNaming()) _editor.currentState?.focusFirstBlock();
      },
      onChanged: (_) => _hideControls(),
      onTapOutside: (_) => _finishNaming(),
    );
  }

  Widget _pageActions(NotePage page) {
    final siblings = _pages.values
        .where((sibling) => sibling.parentId == page.parentId)
        .toList();
    final index = siblings.indexOf(page);
    return MenuAnchor(
      style: const MenuStyle(alignment: AlignmentDirectional.bottomEnd),
      menuChildren: [
        PageAppearanceMenu(
          appearance: page.appearance,
          onChanged: (change) => _setAppearance(page.id, change),
        ),
      ],
      builder: (context, appearanceMenu, _) => PopupMenuButton<VoidCallback>(
        tooltip: 'Page actions',
        icon: const Icon(Icons.more_horiz),
        onSelected: (action) => action(),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: () => appearanceMenu.open(),
            child: const Text('Appearance and layout'),
          ),
          PopupMenuItem(
            value: () => _createPage(parentId: page.id),
            child: const Text('New child page'),
          ),
          PopupMenuItem(
            value: () => _chooseParent(page),
            child: const Text('Move to another page'),
          ),
          PopupMenuItem(
            value: () => _editor.currentState?.pasteMarkdown(),
            child: const Text('Paste Markdown'),
          ),
          PopupMenuItem(
            value: () => _editor.currentState?.copyMarkdown(),
            child: const Text('Copy as Markdown'),
          ),
          PopupMenuItem(
            value: _openBlockLink,
            child: const Text('Open block link'),
          ),
          PopupMenuItem(
            enabled: index > 0,
            value: () => _movePage(
              page,
              parentId: page.parentId,
              siblingIndex: index - 1,
            ),
            child: const Text('Move up'),
          ),
          PopupMenuItem(
            enabled: index < siblings.length - 1,
            value: () => _movePage(
              page,
              parentId: page.parentId,
              siblingIndex: index + 1,
            ),
            child: const Text('Move down'),
          ),
        ],
      ),
    );
  }

  Iterable<NotePage> _ancestors(NotePage page) {
    final ancestors = <NotePage>[];
    final visited = {page.id};
    var parentId = page.parentId;
    while (parentId != null && visited.add(parentId)) {
      final parent = _pages[parentId];
      if (parent == null) break;
      ancestors.add(parent);
      parentId = parent.parentId;
    }
    return ancestors.reversed;
  }
}
