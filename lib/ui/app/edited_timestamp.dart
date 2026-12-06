import 'dart:async';

import 'package:material_ui/material_ui.dart';

class EditedTimestamp extends StatefulWidget {
  const EditedTimestamp({required this.editedAt, super.key});

  final DateTime editedAt;

  @override
  State<EditedTimestamp> createState() => _EditedTimestampState();
}

class _EditedTimestampState extends State<EditedTimestamp> {
  Timer? _timer;
  late String _label;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(EditedTimestamp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editedAt != oldWidget.editedAt) _refresh();
  }

  void _refresh() {
    _timer?.cancel();
    final difference = DateTime.now().difference(widget.editedAt);
    final elapsed = difference.isNegative ? Duration.zero : difference;
    final (count, unit, interval) = switch (elapsed) {
      final age when age.inDays > 0 => (
        age.inDays,
        'day',
        const Duration(days: 1),
      ),
      final age when age.inHours > 0 => (
        age.inHours,
        'hour',
        const Duration(hours: 1),
      ),
      final age => (age.inMinutes, 'minute', const Duration(minutes: 1)),
    };
    _label = count == 0
        ? 'Edited just now'
        : 'Edited $count $unit${count == 1 ? '' : 's'} ago';
    final nextChange = interval * (count + 1) - elapsed;
    _timer = Timer(nextChange, () => setState(_refresh));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: _label,
      child: Text(
        _label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: .82),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
