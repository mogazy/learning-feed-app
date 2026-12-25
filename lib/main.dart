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
    final appState = context.watch<AppState>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LAVEXA',
      theme: AppTheme.buildTheme(
        mode: appState.themeMode,
        fontPair: appState.fontPair,
        isArabic: appState.isArabic,
      ),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(appState.textScale)),
          child: Directionality(
            textDirection:
                appState.isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: !appState.initialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : appState.onboardingComplete
              ? const MainShell()
              : const OnboardingScreen(),
    );
  }
}
