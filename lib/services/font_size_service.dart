import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FontSizeService {
  static final FontSizeService _instance = FontSizeService._internal();
  factory FontSizeService() => _instance;
  FontSizeService._internal();

  static const String _prefKey = 'todoaldia_font_scale';

  // Notificador reactivo que actualiza toda la app al instante
  final ValueNotifier<double> scaleNotifier = ValueNotifier<double>(1.0);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    scaleNotifier.value = prefs.getDouble(_prefKey) ?? 1.0;
  }

  Future<void> setScale(double newScale) async {
    scaleNotifier.value = newScale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefKey, newScale);
  }
}
