import 'package:flutter/material.dart';

class AppColors {
  // Azules principales
  static const Color primaryBlue = Color(0xFF0F4C81); // Azul profundo
  static const Color royalBlue = Color(0xFF1D6FA5); // Azul medio

  // Celestes / Cian
  static const Color skyBlue = Color(0xFF0EA5E9); // Celeste vibrante
  static const Color lightSky = Color(0xFFE0F2FE); // Celeste muy suave
  static const Color softMintBg = Color(0xFFF0F9FF); // Fondo claro azulado

  // Verdes / Esmeralda / Teal
  static const Color emeraldGreen = Color(0xFF059669); // Verde esmeralda
  static const Color tealGreen = Color(0xFF0D9488); // Verde azulado (Teal)
  static const Color mintGreen = Color(0xFFD1FAE5); // Verde menta suave

  // Degradado principal de pantalla completa (Azul -> Celeste -> Verde azulado)
  static const LinearGradient fullScreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0B3C6D), // Azul marino intenso
      Color(0xFF0284C7), // Celeste profundo
      Color(0xFF0D9488), // Verde azulado
    ],
  );
}
