import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tourism_app/providers/app_state_provider.dart';
import 'package:tourism_app/providers/auth_provider.dart';
import 'package:tourism_app/providers/onboarding_provider.dart';
import 'package:tourism_app/screens/admin/admin_panel_screen.dart';
import 'package:tourism_app/screens/auth/forgot_password_screen.dart';
import 'package:tourism_app/screens/auth/onboarding1_screen.dart';
import 'package:tourism_app/screens/auth/sign_in_screen.dart';
import 'package:tourism_app/screens/auth/sign_up_screen.dart';
import 'package:tourism_app/screens/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://cvekxoitzrwmqmgizwfw.supabase.co',
    anonKey: 'sb_publishable_VKmoyD166Uuf9dncSXGzJQ_88IlY4ns',
  );
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => OnboardingProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => AppStateProvider()..load()),
      ],
      child: Consumer<AppStateProvider>(
        builder: (context, appState, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Traveller',
            themeMode: appState.themeMode,
            theme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.light,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.blueAccent,
                brightness: Brightness.light,
              ),
              scaffoldBackgroundColor: const Color(0xFFF8FAFC),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFFF8FAFC),
                foregroundColor: Color(0xFF111827),
                elevation: 0,
                surfaceTintColor: Colors.transparent,
              ),
              cardTheme: const CardThemeData(color: Colors.white),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFFF4F7FB),
                hintStyle: GoogleFonts.poppins(
                  color: const Color(0xFF9CA3AF),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            darkTheme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.blueAccent,
                brightness: Brightness.dark,
                surface: const Color(0xFF111827),
                onSurface: const Color(0xFFE5E7EB),
              ),
              scaffoldBackgroundColor: const Color(0xFF0F172A),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF0F172A),
                foregroundColor: Color(0xFFE5E7EB),
                elevation: 0,
                surfaceTintColor: Colors.transparent,
              ),
              cardTheme: const CardThemeData(color: Color(0xFF111827)),
              bottomSheetTheme: const BottomSheetThemeData(
                backgroundColor: Color(0xFF111827),
                surfaceTintColor: Colors.transparent,
              ),
              dialogTheme: const DialogThemeData(
                backgroundColor: Color(0xFF111827),
                surfaceTintColor: Colors.transparent,
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: const Color(0xFF1F2937),
                hintStyle: GoogleFonts.poppins(
                  color: const Color(0xFF9CA3AF),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            home: appState.isInitialized
                ? appState.isSignedIn
                      ? appState.isAdminAccount
                            ? const AdminPanelScreen()
                            : const HomeScreen()
                      : const OnboardingScreen()
                : const _AppLoadingScreen(),
            routes: {
              '/sign-up': (_) => const SignUpScreen(),
              '/sign-in': (_) => const SignInScreen(),
              '/forgot-password': (_) => const ForgotPasswordScreen(),
              '/home': (_) => const HomeScreen(),
              '/admin': (_) => const AdminPanelScreen(),
            },
          );
        },
      ),
    );
  }
}

class _AppLoadingScreen extends StatelessWidget {
  const _AppLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
