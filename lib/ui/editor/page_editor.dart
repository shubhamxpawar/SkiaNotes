import 'dart:async';

import 'package:flutter/rendering.dart' show RenderEditable, RenderObject;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/editing/markdown_blocks.dart';
import '../../core/editing/validate_block_tree.dart';
import '../../core/models/note_block.dart';
import '../../core/models/note_id.dart';
import '../../core/models/note_page.dart';
import '../../core/repositories/notes_repository.dart';
import '../theme/notes_theme.dart';
import 'block_handle.dart';
import 'block_table.dart';
import 'block_types.dart';
import 'markdown_text_controller.dart';

class PageEditor extends StatefulWidget {
  const PageEditor({
    required this.pageId,
    required this.repository,
    required this.onDirtyChanged,
    required this.onEdited,
    required this.controlsVisible,
    required this.onTyping,
    super.key,
  });

  final String pageId;
  final NotesRepository repository;
  final ValueChanged<bool> onDirtyChanged;
  final void Function(String pageId, DateTime time) onEdited;
  final bool controlsVisible;
  final VoidCallback onTyping;

  @override
  State<PageEditor> createState() => PageEditorState();
}

class PageEditorState extends State<PageEditor> {
  static const _saveDelay = Duration(milliseconds: 400);
  static const _maximumDelay = Duration(seconds: 2);

  List<NoteBlock> _savedBlocks = const [];
  List<_BlockDraft> _drafts = [];
  final _editedIds = <String>{};
  final _undo = <_EditorChange>[];
  final _redo = <_EditorChange>[];
  bool _recordingPaused = false;
  bool _structureChanged = false;
  bool _readFailed = false;
  String? _slashBlockId;
  String? _literalSlashBlockId;
  int _slashSelection = 0;
  String? _menuBlockId;
  String? _draggingBlockId;
  String? _dropBlockId;
  String? _hoveredBlockId;
  bool _dropAfter = false;
  String? _saveError;
  Timer? _idleSave;
  Timer? _saveDeadline;

  bool get _dirty => _structureChanged || _editedIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  NoteBlock _newBlock(BlockType type, int position, {String? parentBlockId}) =>
      NoteBlock(
        id: newNoteId(),
        pageId: widget.pageId,
        position: position,
        parentBlockId: parentBlockId,
        type: type,
        headingLevel: type == BlockType.heading ? 2 : null,
        checked: type == BlockType.todo ? false : null,
        runs: const [],
      );

  void _load() {
    try {
      final saved = widget.repository.readBlocks(widget.pageId);
      final byParent = <String?, List<NoteBlock>>{};
      for (final block in saved) {
        (byParent[block.parentBlockId] ??= []).add(block);
      }
      final pending = [...?byParent[null]?.reversed];
      final initial = <NoteBlock>[];
      while (pending.isNotEmpty) {
        final block = pending.removeLast();
        initial.add(block);
        pending.addAll(byParent[block.id]?.reversed ?? const []);
      }
      if (initial.length != saved.length) {
        throw const FormatException('Invalid document tree');
      }
      if (initial.isEmpty) initial.add(_newBlock(BlockType.paragraph, 0));
      for (final draft in _drafts) {
        draft.dispose();
      }
      _savedBlocks = saved;
      _drafts = initial.map((block) => _watch(_BlockDraft(block))).toList();
      _undo.clear();
      _redo.clear();
      _readFailed = false;
      _slashBlockId = null;
      _literalSlashBlockId = null;
      _clearDirty();
    } catch (_) {
      _readFailed = true;
    }
  }

  void _clearDirty() {
    _cancelAutosave();
    _editedIds.clear();
    _structureChanged = false;
    _saveError = null;
  }

  void _addBlock(
    BlockType type, {
    required _BlockDraft after,
    String text = '',
    _EditorFrame? before,
  }) {
    final index = _afterSubtree(_drafts.indexOf(after));
    final draft = _BlockDraft(
      _newBlock(type, index, parentBlockId: after.block.parentBlockId),
    );
    draft.input.value = TextEditingValue(
      text: text,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _changeStructure(
      () => _drafts.insert(index, _watch(draft)),
      before: before,
      focusAfter: draft.block.id,
    );
    draft.focus.requestFocus();
  }

  void _changeStructure(
    VoidCallback change, {
    _EditorFrame? before,
    String? focusAfter,
  }) {
    final previous = before ?? _frame();
    setState(() {
      _withoutRecording(change);
      _structureChanged = true;
      _saveError = null;
    });
    final next = _frame(focusId: focusAfter);
    _remember((
      undo: () => _restoreFrame(previous),
      redo: () => _restoreFrame(next),
    ));
    widget.onDirtyChanged(true);
    _scheduleAutosave();
  }

  _BlockDraft _watch(_BlockDraft draft) {
    var previous = draft.input.value;
    TextEditingValue? beforeComposition;
    final id = draft.block.id;
    draft.input.addListener(() {
      final next = draft.input.value;
      final before = beforeComposition ?? previous;
      final committedComposition =
          beforeComposition != null &&
          (!next.isComposingRangeValid || next.composing.isCollapsed);
      final textChanged = previous.text != next.text;
      previous = next;
      if (_recordingPaused) {
        beforeComposition = null;
        return;
      }
      if (next.isComposingRangeValid && !next.composing.isCollapsed) {
        beforeComposition ??= before;
      } else {
        beforeComposition = null;
        if (before.text != next.text) {
          _remember((
            undo: () => _restoreText(id, before),
            redo: () => _restoreText(id, next),
          ));
        }
      }
      if (textChanged) _draftChanged(draft);
      if (committedComposition && !textChanged) _scheduleAutosave();
    });
    return draft;
  }

  void _withoutRecording(VoidCallback change) {
    _recordingPaused = true;
    try {
      change();
    } finally {
      _recordingPaused = false;
    }
  }

  void _remember(_EditorChange change) {
    _undo.add(change);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
  }

  void _stepHistory({required bool redo}) {
    final source = redo ? _redo : _undo;
    if (source.isEmpty) return;
    final change = source.removeLast();
    (redo ? _undo : _redo).add(change);
    _withoutRecording(redo ? change.redo : change.undo);
  }

  _EditorFrame _frame({String? focusId}) => (
    blocks: [
      for (final draft in _drafts)
        (block: draft.block, checked: draft.checked, value: draft.input.value),
    ],
    focusId:
        focusId ??
        _drafts.where((draft) => draft.focus.hasFocus).firstOrNull?.block.id,
  );

  void _restoreFrame(_EditorFrame frame) {
    final oldDrafts = _drafts;
    setState(() {
      _drafts = [
        for (final item in frame.blocks)
          _watch(
            _BlockDraft(item.block)
              ..checked = item.checked
              ..input.value = item.value.copyWith(composing: TextRange.empty),
          ),
      ];
      _editedIds.clear();
      _structureChanged = true;
      _saveError = null;
    });
    widget.onDirtyChanged(true);
    _scheduleAutosave();
    final focusId =
        frame.focusId ??
        _drafts.where((draft) => draft.editable).firstOrNull?.block.id;
    if (focusId != null) _focusDraft(focusId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in oldDrafts) {
        draft.dispose();
      }
    });
  }

  void _restoreText(String id, TextEditingValue value) {
    final draft = _drafts.firstWhere((draft) => draft.block.id == id);
    draft.input.value = value.copyWith(composing: TextRange.empty);
    _draftChanged(draft);
    draft.focus.requestFocus();
  }

  void _focusDraft(String id) => _drafts
      .where((draft) => draft.block.id == id)
      .firstOrNull
      ?.focus
      .requestFocus();

  void focusFirstBlock() => _drafts
      .where((draft) => draft.editable)
      .firstOrNull
      ?.focus
      .requestFocus();

  void focusBlock(String id) {
    final draft = _drafts.where((draft) => draft.block.id == id).firstOrNull;
    if (draft == null || draft.focus.context == null) return;
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(draft.focus);
  }

  void closeBlockMenu() {
    final open = _drafts
        .where((draft) => draft.block.id == _menuBlockId)
        .firstOrNull;
    open?.menu.close();
  }

  KeyEventResult _handleKey(KeyEvent event, _BlockDraft draft) {
    final key = event.logicalKey;
    final step = switch (key) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowLeft => -1,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowRight => 1,
      _ => 0,
    };
    if (event is! KeyDownEvent && !(event is KeyRepeatEvent && step != 0)) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final value = draft.input.value;
    if (value.isComposingRangeValid && !value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.enter && keyboard.isAltPressed) {
      setState(() => _menuBlockId = draft.block.id);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _menuBlockId == draft.block.id &&
            _drafts.contains(draft)) {
          final handle = draft.handleKey.currentContext;
          if (handle != null) BlockHandle.open(draft.menu, handle);
        }
      });
      return KeyEventResult.handled;
    }
    if (_slashBlockId == draft.block.id) {
      final options = _slashOptions(draft);
      if (key == LogicalKeyboardKey.escape) {
        _dismissSlash(draft);
        return KeyEventResult.handled;
      }
      if (options.isNotEmpty &&
          (key == LogicalKeyboardKey.arrowUp ||
              key == LogicalKeyboardKey.arrowDown)) {
        final step = key == LogicalKeyboardKey.arrowUp ? -1 : 1;
        setState(
          () => _slashSelection = (_slashSelection + step) % options.length,
        );
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        if (options.isNotEmpty) {
          _chooseSlash(draft, options[_slashSelection]);
          return KeyEventResult.handled;
        }
        _dismissSlash(draft);
      }
    }
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (key == LogicalKeyboardKey.tab &&
        !command &&
        !keyboard.isAltPressed &&
        draft.editable &&
        draft.block.type.isListItem) {
      return _changeListIndent(draft, outdent: keyboard.isShiftPressed)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (command &&
        !keyboard.isAltPressed &&
        (key == LogicalKeyboardKey.keyZ || key == LogicalKeyboardKey.keyY)) {
      _dismissSlash(draft);
      _stepHistory(
        redo: key == LogicalKeyboardKey.keyY || keyboard.isShiftPressed,
      );
      return KeyEventResult.handled;
    }
    if (keyboard.isAltPressed &&
        !keyboard.isShiftPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isMetaPressed &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown)) {
      return _moveBlock(draft, key == LogicalKeyboardKey.arrowUp ? -1 : 1);
    }
    if (draft.block.type == BlockType.table && !draft.focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    final backspace = key == LogicalKeyboardKey.backspace;
    if (!enter && !backspace && step == 0) {
      return KeyEventResult.ignored;
    }
    if (keyboard.isShiftPressed ||
        (keyboard.isControlPressed && (!backspace || value.text.isNotEmpty)) ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final selection = value.selection;
    final text = value.text;
    if (step != 0) {
      return _moveCaretToBlock(
        draft,
        step,
        vertical:
            key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown,
      );
    }
    final type = draft.block.type;
    if ((type == BlockType.divider ||
            (type == BlockType.table && draft.focus.hasPrimaryFocus)) &&
        enter) {
      _addBlock(BlockType.paragraph, after: draft);
      return KeyEventResult.handled;
    }
    if (!draft.editable) return KeyEventResult.ignored;
    if (backspace &&
        selection.isCollapsed &&
        selection.start == 0 &&
        _mergeWithPrevious(draft)) {
      return KeyEventResult.handled;
    }
    final emptyListItem = text.isEmpty && type.isListItem;
    if (emptyListItem && enter && _changeListIndent(draft, outdent: true)) {
      return KeyEventResult.handled;
    }
    if (emptyListItem ||
        (backspace && text.isEmpty && type != BlockType.paragraph)) {
      _convertBlock(draft, BlockType.paragraph);
      return KeyEventResult.handled;
    }
    if (backspace) return KeyEventResult.ignored;
    final boundary = CharacterBoundary(text);
    if (!selection.isValid ||
        selection.end > text.length ||
        boundary.getLeadingTextBoundaryAt(selection.start) != selection.start ||
        boundary.getLeadingTextBoundaryAt(selection.end) != selection.end) {
      return KeyEventResult.handled;
    }

    final before = text.substring(0, selection.start);
    final after = text.substring(selection.end);
    final frame = _frame();
    _withoutRecording(() {
      draft.input.value = TextEditingValue(
        text: before,
        selection: TextSelection.collapsed(offset: before.length),
      );
    });
    final nextType =
        draft.block.type == BlockType.heading ||
            draft.block.type == BlockType.quote
        ? BlockType.paragraph
        : draft.block.type;
    _addBlock(nextType, after: draft, text: after, before: frame);
    return KeyEventResult.handled;
  }

  KeyEventResult _moveCaretToBlock(
    _BlockDraft draft,
    int step, {
    required bool vertical,
  }) {
    final selection = draft.input.selection;
    double? column;
    if (draft.editable) {
      if (!selection.isValid || !selection.isCollapsed) {
        return KeyEventResult.ignored;
      }
      if (vertical) {
        final render = _renderEditable(draft.focus.context?.findRenderObject());
        if (render == null || !render.hasSize) return KeyEventResult.ignored;
        final movement = render.startVerticalCaretMovement(selection.extent);
        if (step < 0 ? movement.movePrevious() : movement.moveNext()) {
          return KeyEventResult.ignored;
        }
        column = render
            .localToGlobal(
              render.getLocalRectForCaret(selection.extent).topLeft,
            )
            .dx;
      } else if (selection.extentOffset !=
          (step < 0 ? 0 : draft.input.text.length)) {
        return KeyEventResult.ignored;
      }
    } else if (!draft.focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }

    final neighbor = _drafts.indexOf(draft) + step;
    if (neighbor < 0 || neighbor >= _drafts.length) {
      return KeyEventResult.ignored;
    }
    final target = _drafts[neighbor];
    if (target.editable) {
      var position = TextPosition(
        offset: step < 0 ? target.input.text.length : 0,
      );
      final render = column == null
          ? null
          : _renderEditable(target.focus.context?.findRenderObject());
      if (render != null && render.hasSize) {
        final edge = render.localToGlobal(
          render.getLocalRectForCaret(position).center,
        );
        position = render.getPositionForPoint(Offset(column!, edge.dy));
      }
      target.input.selection = TextSelection.collapsed(
        offset: position.offset,
        affinity: position.affinity,
      );
    }
    FocusTraversalPolicy.defaultTraversalRequestFocusCallback(target.focus);
    return KeyEventResult.handled;
  }

  RenderEditable? _renderEditable(RenderObject? node) {
    if (node is RenderEditable) return node;
    RenderEditable? result;
    node?.visitChildren((child) => result ??= _renderEditable(child));
    return result;
  }

  int _afterSubtree(int index) {
    final parents = {_drafts[index].block.id};
    var end = index + 1;
    while (end < _drafts.length &&
        parents.contains(_drafts[end].block.parentBlockId)) {
      parents.add(_drafts[end++].block.id);
    }
    return end;
  }

  int _previousSibling(int index) {
    if (index == 0) return -1;
    final parent = _drafts[index].block.parentBlockId;
    return _drafts.lastIndexWhere(
      (item) => item.block.parentBlockId == parent,
      index - 1,
    );
  }

  void _moveSubtree(int start, int end, int before) {
    if (start <= before && before <= end) return;
    final subtree = _drafts.sublist(start, end);
    _drafts.removeRange(start, end);
    _drafts.insertAll(before > end ? before - subtree.length : before, subtree);
  }

  bool _changeListIndent(_BlockDraft draft, {required bool outdent}) {
    final index = _drafts.indexOf(draft);
    if (outdent) {
      final parentId = draft.block.parentBlockId;
      if (parentId == null) {
        _convertBlock(draft, BlockType.paragraph);
        return true;
      }
      final parent = _drafts.indexWhere((item) => item.block.id == parentId);
      final grandparentId = _drafts[parent].block.parentBlockId;
      final end = _afterSubtree(index);
      final afterParent = _afterSubtree(parent);
      _changeStructure(() {
        _moveSubtree(index, end, afterParent);
        draft.block = draft.block.copyWith(
          parentBlockId: grandparentId,
          detach: grandparentId == null,
        );
      }, focusAfter: draft.block.id);
    } else {
      final previous = _previousSibling(index);
      if (previous < 0 || !_drafts[previous].block.type.isListItem) {
        return false;
      }
      _changeStructure(() {
        draft.block = draft.block.copyWith(
          parentBlockId: _drafts[previous].block.id,
        );
      }, focusAfter: draft.block.id);
    }
    return true;
  }

  KeyEventResult _moveBlock(_BlockDraft draft, int step) {
    final index = _drafts.indexOf(draft);
    final end = _afterSubtree(index);
    final target = step < 0 ? _previousSibling(index) : end;
    if (target < 0 ||
        target >= _drafts.length ||
        _drafts[target].block.parentBlockId != draft.block.parentBlockId) {
      return KeyEventResult.ignored;
    }
    final edge = step < 0 ? target : _afterSubtree(target);
    _changeStructure(() => _moveSubtree(index, end, edge));
    return KeyEventResult.handled;
  }

  bool _canDrop(String id, _BlockDraft target) =>
      id != target.block.id &&
      _drafts.any(
        (draft) =>
            draft.block.id == id &&
            draft.block.parentBlockId == target.block.parentBlockId,
      );

  void _dropBlock(String id, _BlockDraft target) {
    final source = _drafts.indexWhere((draft) => draft.block.id == id);
    setState(() => _dropBlockId = null);
    if (source < 0) return;
    final targetIndex = _drafts.indexOf(target);
    final edge = _dropAfter ? _afterSubtree(targetIndex) : targetIndex;
    final end = _afterSubtree(source);
    if (source <= edge && edge <= end) return;
    _changeStructure(() => _moveSubtree(source, end, edge), focusAfter: id);
    _focusDraft(id);
  }

  void _convertBlock(
    _BlockDraft draft,
    BlockType type, {
    String? replacement,
    int? headingLevel,
    bool? checked,
  }) {
    final block = draft.block;
    if ((type == BlockType.divider || type == BlockType.table) &&
        (replacement ?? draft.input.text).isNotEmpty) {
      return;
    }
    if (block.type == BlockType.table && type != BlockType.table) return;
    if (block.type == type &&
        (headingLevel == null || headingLevel == block.headingLevel) &&
        replacement == null) {
      return;
    }
    final index = type == BlockType.divider
        ? _afterSubtree(_drafts.indexOf(draft))
        : null;
    final continuation = index != null
        ? _BlockDraft(
            _newBlock(
              BlockType.paragraph,
              index,
              parentBlockId: block.parentBlockId,
            ),
          )
        : null;
    final next = continuation ?? draft;
    _changeStructure(() {
      if (replacement != null) {
        draft.input.value = TextEditingValue(
          text: replacement,
          selection: TextSelection.collapsed(offset: replacement.length),
        );
      }
      if (block.type == type &&
          (headingLevel == null || headingLevel == block.headingLevel)) {
        return;
      }
      draft.block = NoteBlock(
        id: block.id,
        pageId: block.pageId,
        parentBlockId: block.parentBlockId,
        position: block.position,
        type: type,
        headingLevel: type == BlockType.heading ? headingLevel ?? 2 : null,
        checked: type == BlockType.todo ? checked ?? false : null,
        color: block.color,
        rows: type == BlockType.table
            ? const [
                ['', ''],
                ['', ''],
              ]
            : const [],
        runs: block.runs,
      );
      draft.checked = draft.block.checked;
      if (continuation != null) _drafts.insert(index!, _watch(continuation));
    }, focusAfter: next.block.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _drafts.contains(next)) next.focus.requestFocus();
    });
  }

  void _editTable(_BlockDraft draft, EditTable edit) {
    _changeStructure(
      () => draft.block = draft.block.copyWith(rows: edit(draft.block.rows)),
      focusAfter: draft.block.id,
    );
  }

  void _duplicateBlock(_BlockDraft draft) {
    final blocks = _documentBlocks();
    final id = draft.block.id;
    final ids = {
      for (final child in blockSubtreeIds(blocks, id)) child: newNoteId(),
    };
    final copies = [
      for (final block in blocks)
        if (ids.containsKey(block.id))
          _BlockDraft(
            block.copyWith(
              id: ids[block.id],
              parentBlockId: ids[block.parentBlockId],
            ),
          ),
    ];
    _changeStructure(
      () => _drafts.insertAll(
        _afterSubtree(_drafts.indexOf(draft)),
        copies.map(_watch),
      ),
      focusAfter: ids[id],
    );
    _focusDraft(ids[id]!);
  }

  void _deleteBlock(_BlockDraft draft) {
    _dismissSlash(draft);
    final ids = blockSubtreeIds(
      _drafts.map((draft) => draft.block),
      draft.block.id,
    );
    final index = _drafts.indexOf(draft);
    final removed = _drafts
        .where((draft) => ids.contains(draft.block.id))
        .toList();
    _changeStructure(() {
      _drafts.removeWhere(removed.contains);
      if (_drafts.isEmpty) {
        _drafts.add(_watch(_BlockDraft(_newBlock(BlockType.paragraph, 0))));
      }
    });
    final next = _drafts[index.clamp(0, _drafts.length - 1)];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in removed) {
        draft.dispose();
      }
      if (mounted && _drafts.contains(next)) next.focus.requestFocus();
    });
  }

  bool _persistBlock(_BlockDraft draft) {
    if (!_dirty && !_savedBlocks.any((block) => block.id == draft.block.id)) {
      _structureChanged = true;
      widget.onDirtyChanged(true);
    }
    return flush();
  }

  Future<void> _copyBlockLink(_BlockDraft draft) async {
    if (!_persistBlock(draft)) return;
    await _copyText(
      '$blockLinkScheme://block/${Uri.encodeComponent(draft.block.id)}',
      'Block link copied',
    );
  }

  Future<void> _moveBlockToPage(_BlockDraft draft) async {
    final List<NotePage> pages;
    try {
      pages = widget.repository.listPages();
    } catch (_) {
      _notify('Could not load destination pages');
      return;
    }
    final destinations = pages.where((page) => page.id != widget.pageId);
    final pageById = {for (final page in pages) page.id: page};
    final destination = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Move block to page'),
        children: [
          if (destinations.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Create another page to move this block.'),
            ),
          for (final page in destinations)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, page.id),
              child: Text(
                [
                  if (pageById[page.parentId] case final parent?) parent.title,
                  page.title,
                ].join(' › '),
              ),
            ),
        ],
      ),
    );
    if (!mounted ||
        destination == null ||
        !_drafts.contains(draft) ||
        !_persistBlock(draft)) {
      return;
    }
    try {
      final now = DateTime.now();
      widget.repository.moveBlockToPage(
        blockId: draft.block.id,
        sourcePageId: widget.pageId,
        destinationPageId: destination,
        now: now,
        expectedSource: _savedBlocks,
      );
      setState(_load);
      widget.onEdited(widget.pageId, now);
      widget.onEdited(destination, now);
      _notify('Block moved');
    } catch (_) {
      _notify('Could not move the block. It is still on this page.');
    }
  }

  void _refreshSlash(_BlockDraft draft) {
    final id = draft.block.id;
    final input = draft.input.value;
    if (input.isComposingRangeValid && !input.composing.isCollapsed) return;
    if (!input.text.startsWith('/') || input.text.contains('\n')) {
      if (_literalSlashBlockId == id) _literalSlashBlockId = null;
      if (_slashBlockId == id) _dismissSlash(draft);
      return;
    }
    if (_literalSlashBlockId == id) return;
    setState(() {
      _slashBlockId = id;
      _slashSelection = 0;
    });
  }

  void _onTextChanged(_BlockDraft draft) {
    widget.onTyping();
    _refreshSlash(draft);
    final value = draft.input.value;
    if ((value.isComposingRangeValid && !value.composing.isCollapsed) ||
        !value.selection.isCollapsed ||
        value.selection.end != value.text.length) {
      return;
    }
    final type = draft.block.type;
    final shortcut = switch (type) {
      BlockType.paragraph => markdownShortcut(value.text),
      BlockType.bullet => markdownShortcut('- ${value.text}'),
      _ => null,
    };
    if (shortcut == null ||
        (type == BlockType.bullet && shortcut.type != BlockType.todo)) {
      return;
    }
    _convertBlock(
      draft,
      shortcut.type,
      replacement: shortcut.text,
      headingLevel: shortcut.headingLevel,
      checked: shortcut.checked,
    );
  }

  List<BlockChoice> _slashOptions(_BlockDraft draft) {
    final text = draft.input.text;
    final query = text.startsWith('/')
        ? text.substring(1).trim().toLowerCase()
        : '';
    final normalized = query.replaceAll('-', '');
    return blockChoices
        .where(
          (choice) => blockTypeLabel(
            choice.type,
            choice.headingLevel,
          ).toLowerCase().replaceAll('-', '').contains(normalized),
        )
        .toList();
  }

  void _dismissSlash(_BlockDraft draft) {
    if (_slashBlockId != draft.block.id) return;
    setState(() => _slashBlockId = null);
    if (draft.input.text.startsWith('/')) _literalSlashBlockId = draft.block.id;
    _scheduleAutosave();
  }

  void _chooseSlash(_BlockDraft draft, BlockChoice choice) {
    _dismissSlash(draft);
    _literalSlashBlockId = null;
    _convertBlock(
      draft,
      choice.type,
      replacement: '',
      headingLevel: choice.headingLevel,
    );
  }

  bool _mergeWithPrevious(_BlockDraft draft) {
    final index = _drafts.indexOf(draft);
    if (index <= 0) return false;
    final previous = _drafts[index - 1];
    if (!previous.editable ||
        (draft.input.text.isNotEmpty &&
            (previous.block.parentBlockId != draft.block.parentBlockId ||
                previous.block.type != draft.block.type ||
                previous.checked != draft.checked)) ||
        _drafts.any(
          (candidate) => candidate.block.parentBlockId == draft.block.id,
        )) {
      return false;
    }

    final caret = previous.input.text.length;
    _changeStructure(() {
      previous.input.value = TextEditingValue(
        text: previous.input.text + draft.input.text,
        selection: TextSelection.collapsed(offset: caret),
      );
      _drafts.removeAt(index);
      _editedIds.remove(draft.block.id);
    }, focusAfter: previous.block.id);
    previous.focus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) => draft.dispose());
    return true;
  }

  void _draftChanged(_BlockDraft draft) {
    final wasDirty = _dirty;
    if (!draft.changed) {
      _editedIds.remove(draft.block.id);
    } else {
      _editedIds.add(draft.block.id);
    }
    if (wasDirty != _dirty || _saveError != null) {
      setState(() => _saveError = null);
      widget.onDirtyChanged(_dirty);
    }
    _scheduleAutosave();
  }

  void _scheduleAutosave() {
    if (!_dirty) {
      _cancelAutosave();
      return;
    }
    _idleSave?.cancel();
    _idleSave = Timer(_saveDelay, _autosave);
    _saveDeadline ??= Timer(_maximumDelay, _autosave);
  }

  void _cancelAutosave() {
    _idleSave?.cancel();
    _saveDeadline?.cancel();
    _idleSave = null;
    _saveDeadline = null;
  }

  void _autosave() {
    _cancelAutosave();
    if (_slashBlockId == null) flush();
  }

  bool flush() {
    if (!_dirty) return true;
    if (_drafts.any((draft) {
      final value = draft.input.value;
      return value.isComposingRangeValid && !value.composing.isCollapsed;
    })) {
      return false;
    }
    final slashId = _slashBlockId;
    if (slashId != null) {
      _dismissSlash(_drafts.firstWhere((draft) => draft.block.id == slashId));
    }
    _save();
    return !_dirty;
  }

  void _save() {
    _cancelAutosave();
    final blocks = _documentBlocks();
    final now = DateTime.now();
    try {
      widget.repository.replaceBlocks(
        widget.pageId,
        blocks,
        now: now,
        expectedBlocks: _savedBlocks,
      );
    } on PageContentChanged {
      setState(() {
        _saveError = 'This page changed on disk. Your draft is still here.';
      });
      return;
    } catch (_) {
      setState(() => _saveError = 'Could not save. Your draft is still here.');
      return;
    }
    setState(() {
      _savedBlocks = blocks;
      for (final (index, draft) in _drafts.indexed) {
        draft.block = blocks[index];
      }
      _clearDirty();
    });
    widget.onDirtyChanged(false);
    widget.onEdited(widget.pageId, now);
  }

  void _revert() {
    _cancelAutosave();
    setState(_load);
    if (!_readFailed) widget.onDirtyChanged(false);
  }

  List<NoteBlock> _documentBlocks() {
    final positions = <String?, int>{};
    return [
      for (final draft in _drafts)
        draft.snapshot(
          positions.update(
            draft.block.parentBlockId,
            (index) => index + 1,
            ifAbsent: () => 0,
          ),
        ),
    ];
  }

  Future<void> pasteMarkdown() async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      if (mounted) _notify('Could not read the clipboard');
      return;
    }
    if (!mounted) return;
    if (_readFailed) {
      _notify('Reopen the page before pasting Markdown');
      return;
    }
    final chunks = readMarkdownBlocks(text ?? '').toList();
    if (chunks.isEmpty) {
      _notify('The clipboard has no Markdown text');
      return;
    }
    final drafts = <_BlockDraft>[];
    final listParents = <(int, String)>[];
    for (final block in chunks) {
      while (listParents.isNotEmpty && listParents.last.$1 >= block.indent) {
        listParents.removeLast();
      }
      final id = newNoteId();
      drafts.add(
        _BlockDraft(
          NoteBlock(
            id: id,
            pageId: widget.pageId,
            parentBlockId: listParents.lastOrNull?.$2,
            position: drafts.length,
            type: block.type,
            headingLevel: block.headingLevel,
            checked: block.checked,
            rows: block.rows,
            runs: [InlineRun(text: block.text)],
          ),
        ),
      );
      if (block.type.isListItem) listParents.add((block.indent, id));
    }
    final placeholder =
        _savedBlocks.isEmpty &&
            _drafts.length == 1 &&
            _drafts.single.block.type == BlockType.paragraph &&
            _drafts.single.input.text.isEmpty
        ? _drafts.single
        : null;
    _changeStructure(() {
      if (placeholder != null) _drafts.clear();
      _drafts.addAll(drafts.map(_watch));
    }, focusAfter: drafts.last.block.id);
    drafts.last.focus.requestFocus();
    if (placeholder != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => placeholder.dispose(),
      );
    }
  }

  Future<void> copyMarkdown() =>
      _copyText(writeMarkdownBlocks(_documentBlocks()), 'Markdown copied');

  Future<void> _copyDraftText() => _copyText(
    _drafts.any(
          (draft) =>
              draft.block.type == BlockType.table ||
              draft.block.parentBlockId != null,
        )
        ? writeMarkdownBlocks(_documentBlocks())
        : _drafts.map((draft) => draft.input.text).join('\n'),
    'Draft text copied',
  );

  Future<void> _copyText(String text, String success) async {
    var message = success;
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } catch (_) {
      message = 'Could not copy the text';
    }
    if (mounted) _notify(message);
  }

  void _notify(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  void dispose() {
    _cancelAutosave();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Widget _buildBlock(_BlockDraft draft, int number, int depth, double width) =>
      Builder(
        key: ValueKey(draft.block.id),
        builder: (dropContext) => DragTarget<String>(
          onWillAcceptWithDetails: (details) => _canDrop(details.data, draft),
          onMove: (details) {
            if (!_canDrop(details.data, draft)) return;
            final box = dropContext.findRenderObject()! as RenderBox;
            final after =
                box.globalToLocal(details.offset).dy >= box.size.height / 2;
            if (_dropBlockId != draft.block.id || _dropAfter != after) {
              setState(() {
                _dropBlockId = draft.block.id;
                _dropAfter = after;
              });
            }
          },
          onLeave: (_) {
            if (_dropBlockId == draft.block.id) {
              setState(() => _dropBlockId = null);
            }
          },
          onAcceptWithDetails: (details) => _dropBlock(details.data, draft),
          builder: (_, _, _) => ListenableBuilder(
            listenable: draft.focus,
            builder: (context, _) =>
                _buildBlockContents(draft, number, depth, width),
          ),
        ),
      );

  Widget _buildBlockContents(
    _BlockDraft draft,
    int number,
    int depth,
    double width,
  ) {
    final type = draft.block.type;
    final hovered = _hoveredBlockId == draft.block.id;
    final label = blockTypeLabel(type, draft.block.headingLevel);
    final textTheme = Theme.of(context).textTheme;
    final color = blockColors[draft.block.color]?.$2;
    final style =
        switch (draft.block.headingLevel) {
          1 => textTheme.headlineMedium,
          2 => textTheme.headlineSmall,
          3 => textTheme.titleLarge,
          4 => textTheme.titleMedium?.copyWith(
            fontSize:
                ((textTheme.bodyLarge?.fontSize ?? 16) +
                    (textTheme.titleLarge?.fontSize ?? 22)) /
                2,
          ),
          final int _ => textTheme.titleMedium,
          null => null,
        }?.copyWith(fontWeight: FontWeight.w600, color: color) ??
        textTheme.bodyLarge?.copyWith(color: color);
    final field = type == BlockType.table
        ? Focus(
            focusNode: draft.focus,
            onKeyEvent: (_, event) => _handleKey(event, draft),
            child: BlockTable(
              key: ObjectKey(draft),
              rows: draft.block.rows,
              groupId: draft.input,
              color: color,
              onTyping: widget.onTyping,
              onChanged: (rows) => _editTable(draft, rows),
            ),
          )
        : type == BlockType.divider
        ? Focus(
            focusNode: draft.focus,
            onKeyEvent: (_, event) => _handleKey(event, draft),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: draft.focus.requestFocus,
              child: Divider(height: 40, color: color),
            ),
          )
        : draft.editable
        ? Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) => _handleKey(event, draft),
            child: TextField(
              groupId: draft.input,
              controller: draft.input,
              focusNode: draft.focus,
              style: style,
              maxLines: null,
              decoration: InputDecoration(
                hintText: draft.focus.hasFocus ? label : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                border: InputBorder.none,
              ),
              onChanged: (_) => _onTextChanged(draft),
              onTapOutside: (_) {
                _dismissSlash(draft);
                draft.focus.unfocus();
              },
            ),
          )
        : Focus(
            focusNode: draft.focus,
            onKeyEvent: (_, event) => _handleKey(event, draft),
            child: SelectableText(draft.input.text, style: style),
          );
    final leading = switch (type) {
      BlockType.todo => Tooltip(
        message: 'Completed',
        child: Checkbox(
          value: draft.checked,
          onChanged: (checked) {
            _changeStructure(() => draft.checked = checked ?? false);
          },
        ),
      ),
      BlockType.bullet => ExcludeSemantics(
        child: Text(
          const ['•', '◦', '▪'][depth % 3],
          style: TextStyle(
            fontSize: (textTheme.bodyLarge?.fontSize ?? 16) * 1.25,
            height: 1,
          ),
        ),
      ),
      BlockType.numbered => Text('$number.'),
      BlockType.paragraph ||
      BlockType.heading ||
      BlockType.divider ||
      BlockType.table ||
      BlockType.quote => null,
    };
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: (depth * 22.0).clamp(0.0, width * .45),
        bottom: 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MouseRegion(
            onEnter: (_) => setState(() => _hoveredBlockId = draft.block.id),
            onExit: (_) {
              if (_hoveredBlockId == draft.block.id) {
                setState(() => _hoveredBlockId = null);
              }
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: hovered ? hoverColor : null,
                borderRadius: _dropBlockId == draft.block.id
                    ? null
                    : BorderRadius.circular(5),
                border: _dropBlockId == draft.block.id
                    ? _dropAfter
                          ? Border(
                              bottom: BorderSide(
                                width: 2,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                          : Border(
                              top: BorderSide(
                                width: 2,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                    : null,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child:
                        hovered ||
                            _menuBlockId == draft.block.id ||
                            _draggingBlockId == draft.block.id
                        ? _buildHandle(draft, hovered: hovered)
                        : null,
                  ),
                  if (leading != null)
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(child: leading),
                    ),
                  Expanded(
                    key: const ValueKey('field'),
                    child: Semantics(
                      label: label,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: type == BlockType.quote
                              ? Border(
                                  left: BorderSide(
                                    width: 3,
                                    color:
                                        color ??
                                        Theme.of(context).colorScheme.primary,
                                  ),
                                )
                              : null,
                        ),
                        child: Padding(
                          padding: type == BlockType.quote
                              ? const EdgeInsets.only(left: 12)
                              : EdgeInsets.zero,
                          child: field,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_slashBlockId == draft.block.id) _buildSlashMenu(draft),
        ],
      ),
    );
  }

  Widget _buildHandle(
    _BlockDraft draft, {
    required bool hovered,
  }) => TextFieldTapRegion(
    groupId: draft.input,
    child: BlockHandle(
      key: draft.handleKey,
      block: draft.block,
      controller: draft.menu,
      showGrip: hovered && widget.controlsVisible,
      onDragChanged: (dragging) {
        if (mounted) {
          setState(() => _draggingBlockId = dragging ? draft.block.id : null);
        }
      },
      onMenuChanged: (open) {
        if (open) {
          setState(() => _menuBlockId = draft.block.id);
        } else if (_menuBlockId == draft.block.id) {
          setState(() => _menuBlockId = null);
        }
      },
      canTurnInto: (choice) =>
          draft.block.type != BlockType.table &&
          ((choice.type != BlockType.table &&
                  choice.type != BlockType.divider) ||
              draft.input.text.isEmpty),
      onTurnInto: (choice) {
        _dismissSlash(draft);
        _convertBlock(draft, choice.type, headingLevel: choice.headingLevel);
      },
      onColor: (color) {
        if (draft.block.color != color) {
          _changeStructure(
            () => draft.block = draft.block.copyWith(color: color),
          );
        }
        draft.focus.requestFocus();
      },
      onCopy: () => _copyBlockLink(draft),
      onDuplicate: () => _duplicateBlock(draft),
      onMove: () => _moveBlockToPage(draft),
      onDelete: () => _deleteBlock(draft),
    ),
  );

  Widget _buildSlashMenu(_BlockDraft draft) {
    final options = _slashOptions(draft);
    return Padding(
      padding: const EdgeInsets.only(left: 40, bottom: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextFieldTapRegion(
          groupId: draft.input,
          child: SizedBox(
            width: 248,
            child: Material(
              elevation: 8,
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                label: 'Block type suggestions',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (options.isEmpty)
                      const ListTile(title: Text('No matching block types')),
                    for (final (index, choice) in options.indexed)
                      ListTile(
                        dense: true,
                        selected: index == _slashSelection,
                        title: Text(
                          blockTypeLabel(choice.type, choice.headingLevel),
                        ),
                        onTap: () => _chooseSlash(draft, choice),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_readFailed && !_dirty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Could not read this page’s blocks.'),
          TextButton(
            onPressed: () => setState(_load),
            child: const Text('Retry'),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (_, constraints) => _buildRows(constraints.maxWidth),
    );
  }

  Widget _buildRows(double width) {
    final rows = <Widget>[];
    final depths = <String?, int>{null: -1};
    final numbers = <String?, int>{};
    for (final draft in _drafts) {
      final parent = draft.block.parentBlockId;
      final depth = (depths[parent] ?? -1) + 1;
      final number = draft.block.type == BlockType.numbered
          ? (numbers[parent] ?? 0) + 1
          : 0;
      depths[draft.block.id] = depth;
      numbers[parent] = number;
      rows.add(_buildBlock(draft, number, depth, width));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...rows,
        if (_saveError != null || _readFailed) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_dirty && (_saveError != null || _readFailed)) ...[
                TextButton(onPressed: flush, child: const Text('Retry')),
                TextButton(
                  onPressed: _revert,
                  child: const Text('Revert draft'),
                ),
                TextButton(
                  onPressed: _copyDraftText,
                  child: const Text('Copy draft text'),
                ),
              ],
              Semantics(
                liveRegion: true,
                child: Text(
                  _saveError ?? 'Could not reload. Your draft is still here.',
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

typedef _EditorChange = ({VoidCallback undo, VoidCallback redo});
typedef _EditorFrame = ({
  List<({NoteBlock block, bool? checked, TextEditingValue value})> blocks,
  String? focusId,
});

class _BlockDraft {
  _BlockDraft(this.block)
    : checked = block.checked,
      input = MarkdownTextController(
        text: block.runs.map((run) => run.text).join(),
      );

  NoteBlock block;
  bool? checked;
  final TextEditingController input;
  final focus = FocusNode();
  final menu = MenuController();
  final handleKey = GlobalKey();

  String get savedText => block.runs.map((run) => run.text).join();

  bool get changed => input.text != savedText || checked != block.checked;

  bool get editable =>
      block.type != BlockType.divider &&
      block.type != BlockType.table &&
      block.runs.every(
        (run) =>
            !run.bold && !run.italic && !run.code && run.targetPageId == null,
      );

  NoteBlock snapshot(int position) {
    if (!changed && position == block.position) return block;
    return block.copyWith(
      position: position,
      checked: checked,
      runs: input.text == savedText
          ? block.runs
          : [InlineRun(text: input.text)],
    );
  }

  void dispose() {
    focus.dispose();
    input.dispose();
  }
}
