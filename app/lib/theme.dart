part of 'main.dart';

/// TeamFinder visual tokens. API, authentication and navigation stay in their
/// existing modules; this library owns presentation only.
abstract final class _TF {
  static const background = Color(0xFF0B0B0B);
  static const surface = Color(0xFF171717);
  static const elevated = Color(0xFF252525);
  static const text = Color(0xFFF5F5F2);
  static const muted = Color(0xFFA6A6A6);
  static const line = Color(0xFF363636);
  static const lime = Color(0xFFC8F169);
  static const danger = Color(0xFFFFB4AB);

  static ThemeData get theme {
    const scheme = ColorScheme.dark(
      primary: lime,
      onPrimary: background,
      secondary: text,
      onSecondary: background,
      surface: surface,
      onSurface: text,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
    );
    final base = ThemeData(
        useMaterial3: true, colorScheme: scheme, fontFamily: 'Manrope');
    final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF666666)));
    return base.copyWith(
      scaffoldBackgroundColor: background,
      textTheme: base.textTheme
          .apply(
            bodyColor: text,
            displayColor: text,
          )
          .copyWith(
            displaySmall: const TextStyle(
                fontSize: 36,
                height: 1.15,
                letterSpacing: -1.4,
                color: text,
                fontWeight: FontWeight.w500),
            headlineMedium: const TextStyle(
                fontSize: 28,
                height: 1.2,
                letterSpacing: -.8,
                color: text,
                fontWeight: FontWeight.w500),
            headlineSmall: const TextStyle(
                fontSize: 22,
                height: 1.25,
                letterSpacing: -.5,
                color: text,
                fontWeight: FontWeight.w500),
            titleMedium: const TextStyle(
                fontSize: 20,
                height: 1.3,
                letterSpacing: -.5,
                color: text,
                fontWeight: FontWeight.w500),
            bodyMedium: const TextStyle(fontSize: 16, height: 1.6, color: text),
            labelSmall: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: muted,
                fontWeight: FontWeight.w500),
          ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.all(16),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: lime, width: 2)),
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: muted, fontSize: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
            fontFamily: 'Manrope', fontSize: 14, fontWeight: FontWeight.w500),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
        foregroundColor: text,
        minimumSize: const Size(48, 48),
        side: const BorderSide(color: Color(0xFF666666)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      )),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: text, minimumSize: const Size(44, 44))),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: elevated,
        height: 80,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? lime : muted)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12,
            color: s.contains(WidgetState.selected) ? lime : muted)),
      ),
      cardTheme: CardThemeData(
          color: surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: line))),
      chipTheme: base.chipTheme.copyWith(
          backgroundColor: elevated,
          selectedColor: elevated,
          labelStyle: const TextStyle(color: text),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          side: const BorderSide(color: line)),
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: text,
          surfaceTintColor: Colors.transparent),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: surface, surfaceTintColor: Colors.transparent),
      snackBarTheme: const SnackBarThemeData(
          backgroundColor: elevated, contentTextStyle: TextStyle(color: text)),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _TeamFinderPageTransitionsBuilder(),
        TargetPlatform.iOS: _TeamFinderPageTransitionsBuilder(),
        TargetPlatform.linux: _TeamFinderPageTransitionsBuilder(),
        TargetPlatform.macOS: _TeamFinderPageTransitionsBuilder(),
        TargetPlatform.windows: _TeamFinderPageTransitionsBuilder(),
      }),
    );
  }
}

class _BrandWordmark extends StatelessWidget {
  const _BrandWordmark();
  @override
  Widget build(BuildContext context) =>
      const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.join_inner_rounded, color: _TF.lime, size: 24),
        SizedBox(width: 10),
        Flexible(
            child: Text('teamfinder',
                style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 20,
                    letterSpacing: -.8,
                    fontWeight: FontWeight.w500))),
      ]);
}

class _AuthBrandPanel extends StatelessWidget {
  const _AuthBrandPanel();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(48),
        decoration: BoxDecoration(
            color: _TF.surface,
            border: Border.all(color: _TF.line),
            borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
              const _BrandWordmark(),
              const SizedBox(height: 64),
              const Text('Идея есть.\nНужна команда.',
                  style: TextStyle(
                      fontSize: 56,
                      height: 1.12,
                      letterSpacing: -2,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 24),
              const Text(
                  'Хакатоны, pet-проекты и люди,\nс которыми можно начать.',
                  style:
                      TextStyle(fontSize: 18, height: 1.6, color: _TF.muted)),
              const SizedBox(height: 48),
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['Проект', 'Навыки', 'Команда']
                      .map((s) => Chip(label: Text(s)))
                      .toList()),
              const SizedBox(height: 48),
              const Icon(Icons.join_inner_rounded, size: 120, color: _TF.lime),
            ])),
      );
}
