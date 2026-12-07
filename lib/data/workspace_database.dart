import 'dart:io';

File workspaceDatabaseFile(Directory support, String operatingSystem) {
  final current = File.fromUri(support.uri.resolve('notes.db'));
  if (current.existsSync()) return current;

  final legacy = switch (operatingSystem) {
    'linux' => [
      support.parent.uri.resolve('dev.localnotes.local_notes/notes.db'),
      support.parent.uri.resolve('local_notes/notes.db'),
    ],
    'windows' => [
      support.parent.parent.uri.resolve('dev.localnotes/local_notes/notes.db'),
    ],
    _ => <Uri>[],
  };
  // Reuse the database in place so older builds and SQLite sidecar files stay together.
  return legacy
          .map(File.fromUri)
          .where((file) => file.existsSync())
          .firstOrNull ??
      current;
}
