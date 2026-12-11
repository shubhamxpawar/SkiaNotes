enum PageFont { sansSerif, serif, mono }

final class PageAppearance {
  const PageAppearance({
    this.font = PageFont.sansSerif,
    this.smallText = false,
    this.fullWidth = false,
  });

  final PageFont font;
  final bool smallText;
  final bool fullWidth;

  PageAppearance copyWith({PageFont? font, bool? smallText, bool? fullWidth}) =>
      PageAppearance(
        font: font ?? this.font,
        smallText: smallText ?? this.smallText,
        fullWidth: fullWidth ?? this.fullWidth,
      );
}

final class NotePage {
  const NotePage({
    required this.id,
    required this.parentId,
    required this.title,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.icon,
    this.favourite = false,
    this.appearance = const PageAppearance(),
  });

  final String id;
  final String? parentId;
  final String title;
  final int position;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? icon;
  final bool favourite;
  final PageAppearance appearance;

  NotePage withUpdatedAt(DateTime value) => NotePage(
    id: id,
    parentId: parentId,
    title: title,
    position: position,
    createdAt: createdAt,
    updatedAt: value,
    deletedAt: deletedAt,
    icon: icon,
    favourite: favourite,
    appearance: appearance,
  );
}
