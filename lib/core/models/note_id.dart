import 'dart:math';

const blockLinkScheme = 'skianotes';

final _random = Random.secure();

String newNoteId() => List.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
