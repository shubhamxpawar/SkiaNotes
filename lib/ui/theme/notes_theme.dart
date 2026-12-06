import 'package:material_ui/material_ui.dart';

const shellColor = Color(0xff252424);
const editorColor = Color(0xff1b1a1a);
const selectionColor = Color(0xff363334);
const hoverColor = Color(0xff302e2f);
const focusColor = Color(0xffc2b6eb);

final notesTheme = ThemeData(
  scaffoldBackgroundColor: shellColor,
  colorScheme: const ColorScheme.dark(
    primary: focusColor,
    onPrimary: Color(0xff241e34),
    surface: editorColor,
    surfaceContainerHigh: Color(0xff302e2f),
    onSurface: Color(0xffebe7e4),
    onSurfaceVariant: Color(0xffbdb5b1),
    outline: Color(0xff8b8383),
    error: Color(0xffffa9a5),
  ),
  focusColor: focusColor.withValues(alpha: 0.24),
  hoverColor: hoverColor,
  inputDecorationTheme: const InputDecorationThemeData(
    hintStyle: TextStyle(color: Color(0xff8f8987)),
  ),
  dividerTheme: const DividerThemeData(color: Color(0xff3b3839), thickness: 1),
  visualDensity: VisualDensity.standard,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(40, 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  ),
);
