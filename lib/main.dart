import 'package:atiempo/core/theme/app_colors.dart';
import 'package:atiempo/core/theme/app_theme.dart';
import 'package:atiempo/screens/auth/login_screen.dart';
import 'package:atiempo/screens/home/home_screen.dart';
import 'package:atiempo/services/auth_service.dart';
import 'package:atiempo/services/font_size_service.dart';
import 'package:atiempo/services/notification_service.dart';
import 'package:atiempo/services/sound_service.dart';
import 'package:atiempo/services/theme_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Error inicializando Firebase: $e');
  }
  await FontSizeService().init();
  await ThemeService().init();
  await SoundService().init();
  try {
    await NotificationService().init();
  } catch (e) {
    debugPrint('Error inicializando notificaciones: $e');
  }
  runApp(const ATiempoApp());
}

class ATiempoApp extends StatelessWidget {
  const ATiempoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthService authService = AuthService();

    return ValueListenableBuilder<double>(
      valueListenable: FontSizeService().scaleNotifier,
      builder: (context, fontScale, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeService().themeModeNotifier,
          builder: (context, themeMode, _) {
            return ValueListenableBuilder<AppColorPaletteId>(
              valueListenable: ThemeService().paletteNotifier,
              builder: (context, paletteId, _) {
                final palette =
                    AppColors.palettes[paletteId] ??
                    AppColors.palettes[AppColorPaletteId.ocean]!;

                return MaterialApp(
                  title: 'TodoAlDia',
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.buildLightTheme(palette),
                  darkTheme: AppTheme.buildDarkTheme(palette),
                  themeMode: themeMode,
                  localizationsDelegates: const [
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  supportedLocales: const [
                    Locale('es', 'CL'),
                    Locale('es', 'ES'),
                  ],
                  builder: (context, child) {
                    final mediaQuery = MediaQuery.of(context);
                    return MediaQuery(
                      data: mediaQuery.copyWith(
                        textScaler: TextScaler.linear(fontScale),
                      ),
                      child: child!,
                    );
                  },
                  home: StreamBuilder(
                    stream: authService.authStateChanges,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Scaffold(
                          body: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (snapshot.hasData) {
                        return const HomeScreen();
                      }
                      return const LoginScreen();
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
