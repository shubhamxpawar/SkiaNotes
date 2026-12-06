import 'package:material_ui/material_ui.dart';

class MarkdownTextController extends TextEditingController {
  MarkdownTextController({super.text});

  // shortcut: style common inline tokens in place until rendered preview is available.
  static final _inline = RegExp(
    r'(?<!\\)(`[^`\n]+`|\*\*[^*\n]+\*\*|__[^_\n]+__|\*[^*\n]+\*|_[^_\n]+_|\[[^\]\n]+\]\([^)\n]+\))',
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: true,
      );
    }
    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in _inline.allMatches(text)) {
      final token = match[0]!;
      final format = switch (token[0]) {
        '`' => const TextStyle(fontFamily: 'monospace'),
        '[' => const TextStyle(decoration: TextDecoration.underline),
        _ when token.startsWith('**') || token.startsWith('__') =>
          const TextStyle(fontWeight: FontWeight.bold),
        _ => const TextStyle(fontStyle: FontStyle.italic),
      };
      spans
        ..add(TextSpan(text: text.substring(offset, match.start)))
        ..add(TextSpan(text: token, style: format));
      offset = match.end;
    }
    return TextSpan(
      style: style,
      children: [
        ...spans,
        TextSpan(text: text.substring(offset)),
      ],
    );
  }
}
