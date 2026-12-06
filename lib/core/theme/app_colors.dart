import 'package:flutter/material.dart';

enum AppColorPaletteId { ocean, sunset, amethyst, forest }

class AppPalette {
  final AppColorPaletteId id;
  final String name;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color softTint;
  final Color softBg;
  final Color darkPrimary;
  final LinearGradient lightGradient;
  final LinearGradient darkGradient;

  const AppPalette({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.softTint,
    required this.softBg,
    required this.darkPrimary,
    required this.lightGradient,
    required this.darkGradient,
  });
}

class AppColors {
  // Constantes base (compatibilidad y paleta Océano por defecto)
  static const Color primaryBlue = Color(0xFF0F4C81);
  static const Color royalBlue = Color(0xFF1D6FA5);
  static const Color skyBlue = Color(0xFF0EA5E9);
  static const Color lightSky = Color(0xFFE0F2FE);
  static const Color softMintBg = Color(0xFFF0F9FF);

  static const Color emeraldGreen = Color(0xFF059669);
  static const Color tealGreen = Color(0xFF0D9488);
  static const Color mintGreen = Color(0xFFD1FAE5);

  // Superficies Modo Oscuro
  static const Color darkBg = Color(0xFF0B1120);
  static const Color darkCard = Color(0xFF162032);
  static const Color darkSurface = Color(0xFF1E293B);

  static const LinearGradient fullScreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B3C6D), Color(0xFF0284C7), Color(0xFF0D9488)],
  );

  static const LinearGradient darkFullScreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF061629), Color(0xFF0C2D48), Color(0xFF083B3A)],
  );

  static const Map<AppColorPaletteId, AppPalette> palettes = {
    AppColorPaletteId.ocean: AppPalette(
      id: AppColorPaletteId.ocean,
      name: 'Océano y Esmeralda',
      primary: Color(0xFF0F4C81),
      secondary: Color(0xFF0284C7),
      accent: Color(0xFF059669),
      softTint: Color(0xFFE0F2FE),
      softBg: Color(0xFFF0F9FF),
      darkPrimary: Color(0xFF38BDF8),
      lightGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0B3C6D), Color(0xFF0284C7), Color(0xFF0D9488)],
      ),
      darkGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF061629), Color(0xFF0C2D48), Color(0xFF083B3A)],
      ),
    ),
    AppColorPaletteId.sunset: AppPalette(
      id: AppColorPaletteId.sunset,
      name: 'Atardecer Cálido',
      primary: Color(0xFF991B1B),
      secondary: Color(0xFFEA580C),
      accent: Color(0xFFD97706),
      softTint: Color(0xFFFFEDD5),
      softBg: Color(0xFFFFF7ED),
      darkPrimary: Color(0xFFFB923C),
      lightGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF7F1D1D), Color(0xFFDC2626), Color(0xFFEA580C)],
      ),
      darkGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1F0A0A), Color(0xFF451212), Color(0xFF431D0B)],
      ),
    ),
    AppColorPaletteId.amethyst: AppPalette(
      id: AppColorPaletteId.amethyst,
      name: 'Amatista y Rosa',
      primary: Color(0xFF581C87),
      secondary: Color(0xFF9333EA),
      accent: Color(0xFFDB2777),
      softTint: Color(0xFFF3E8FF),
      softBg: Color(0xFFFAF5FF),
      darkPrimary: Color(0xFFC084FC),
      lightGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF4C1D95), Color(0xFF7E22CE), Color(0xFFDB2777)],
      ),
      darkGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF170B29), Color(0xFF2E1065), Color(0xFF4A0E2E)],
      ),
    ),
    AppColorPaletteId.forest: AppPalette(
      id: AppColorPaletteId.forest,
      name: 'Bosque y Salvia',
      primary: Color(0xFF064E3B),
      secondary: Color(0xFF0D9488),
      accent: Color(0xFF16A34A),
      softTint: Color(0xFFD1FAE5),
      softBg: Color(0xFFECFDF5),
      darkPrimary: Color(0xFF34D399),
      lightGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF0D9488)],
      ),
      darkGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF041D17), Color(0xFF063729), Color(0xFF083A35)],
      ),
    ),
  };

  static AppColorPaletteId activePaletteId = AppColorPaletteId.ocean;

  static AppPalette get palette =>
      palettes[activePaletteId] ?? palettes[AppColorPaletteId.ocean]!;
}
