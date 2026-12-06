import 'package:material_ui/material_ui.dart';

import '../../core/models/note_page.dart';

String? pageFontFamily(PageFont font) => switch (font) {
  PageFont.sansSerif => null,
  PageFont.serif => 'serif',
  PageFont.mono => 'monospace',
};

List<String>? pageFontFallback(PageFont font) => switch (font) {
  PageFont.sansSerif => null,
  PageFont.serif => const ['Georgia', 'Times New Roman'],
  PageFont.mono => const ['Menlo', 'Consolas', 'Courier New'],
};

class PageAppearanceMenu extends StatelessWidget {
  const PageAppearanceMenu({
    required this.appearance,
    required this.onChanged,
    super.key,
  });

  final PageAppearance appearance;
  final ValueChanged<PageAppearance Function(PageAppearance)> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const fonts = [
      (PageFont.sansSerif, 'Default'),
      (PageFont.serif, 'Serif'),
      (PageFont.mono, 'Mono'),
    ];
    return SizedBox(
      width: 280,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Font style', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (font, label) in fonts)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Semantics(
                        button: true,
                        selected: font == appearance.font,
                        child: Material(
                          color: font == appearance.font
                              ? theme.colorScheme.primary.withValues(alpha: .14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => onChanged(
                              (current) => current.copyWith(font: font),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                children: [
                                  ExcludeSemantics(
                                    child: Text(
                                      'Aa',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontFamily: pageFontFamily(font),
                                            fontFamilyFallback:
                                                pageFontFallback(font),
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(label, textAlign: TextAlign.center),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 20),
            SwitchListTile(
              title: const Text('Small text'),
              value: appearance.smallText,
              dense: true,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) =>
                  onChanged((current) => current.copyWith(smallText: value)),
            ),
            SwitchListTile(
              title: const Text('Full width'),
              value: appearance.fullWidth,
              dense: true,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) =>
                  onChanged((current) => current.copyWith(fullWidth: value)),
            ),
          ],
        ),
      ),
    );
  }
}
