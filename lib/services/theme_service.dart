import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:atiempo/core/theme/app_colors.dart';

class ThemeService {
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();

  static const String _prefDarkKey = 'todoaldia_dark_mode';
  static const String _prefPaletteKey = 'todoaldia_color_palette';

  final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  final ValueNotifier<AppColorPaletteId> paletteNotifier =
      ValueNotifier<AppColorPaletteId>(AppColorPaletteId.ocean);

  bool get isDarkMode => themeModeNotifier.value == ThemeMode.dark;
  AppColorPaletteId get currentPaletteId => paletteNotifier.value;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool(_prefDarkKey) ?? false;
    themeModeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

    final savedPaletteName = prefs.getString(_prefPaletteKey);
    final resolved = AppColorPaletteId.values.firstWhere(
      (e) => e.name == savedPaletteName,
      orElse: () => AppColorPaletteId.ocean,
    );
    paletteNotifier.value = resolved;
    AppColors.activePaletteId = resolved;
  }

  Future<void> setDarkMode(bool enabled) async {
    themeModeNotifier.value = enabled ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefDarkKey, enabled);
  }

  Future<void> setPalette(AppColorPaletteId id) async {
    AppColors.activePaletteId = id;
    paletteNotifier.value = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefPaletteKey, id.name);
  }
}
