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

  // Superficies Modo Oscuro
  static const Color darkBg = Color(0xFF0B1120); // Fondo principal oscuro
  static const Color darkCard = Color(
    0xFF162032,
  ); // Tarjetas y formularios oscuros
  static const Color darkSurface = Color(
    0xFF1E293B,
  ); // Superficies elevadas / chips

  // Degradado principal Modo Claro (Azul -> Celeste -> Verde azulado)
  static const LinearGradient fullScreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0B3C6D), // Azul marino intenso
      Color(0xFF0284C7), // Celeste profundo
      Color(0xFF0D9488), // Verde azulado
    ],
  );

  // Degradado principal Modo Oscuro
  static const LinearGradient darkFullScreenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF061629), // Azul noche profundo
      Color(0xFF0C2D48), // Azul petróleo oscuro
      Color(0xFF083B3A), // Verde azulado oscuro
    ],
  );
}
