import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..init(),
      child: const LavexaApp(),
    ),
  );
}

class LavexaApp extends StatelessWidget {
  const LavexaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.select<
        AppState,
        ({
          bool initialized,
          bool onboardingComplete,
          AppThemeMode themeMode,
          AppFontPair fontPair,
          bool isArabic,
          double textScale,
        })>(
      (s) => (
        initialized: s.initialized,
        onboardingComplete: s.onboardingComplete,
        themeMode: s.themeMode,
        fontPair: s.fontPair,
        isArabic: s.isArabic,
        textScale: s.textScale,
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LAVEXA',
      theme: AppTheme.buildTheme(
        mode: config.themeMode,
        fontPair: config.fontPair,
        isArabic: config.isArabic,
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(config.textScale)),
          child: Directionality(
            textDirection:
                config.isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: !config.initialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : config.onboardingComplete
              ? const MainShell()
              : const OnboardingScreen(),
    );
  }
}
