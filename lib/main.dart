import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'dart:io' show Platform;
import 'state.dart';
import 'home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Skip background audio init on Android for now to prevent hanging
  // Audio will still work, just without lock screen controls
  if (!Platform.isAndroid) {
    try {
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.example.background_noise_player.channel.audio',
        androidNotificationChannelName: 'Background Noise',
        androidNotificationOngoing: true,
      );
    } catch (e) {
      debugPrint('JustAudioBackground.init failed: $e');
    }
  }
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Theme Data Builder
  ThemeData _buildTheme(String themeKey) {
    Color primaryBg, secondaryBg, tileBg, activeTile, textPrimary, textSecondary, accent;

    switch (themeKey) {
      case 'moss':
        primaryBg = const Color(0xFFE3E8E0);
        secondaryBg = const Color(0xFFD1D9CC);
        tileBg = const Color(0xFFF0F4ED);
        activeTile = const Color(0xFF7A8F70);
        textPrimary = const Color(0xFF2F3A2D);
        textSecondary = const Color(0xFF5A6556);
        accent = const Color(0xFF6B7F62);
        break;
      case 'stone':
        primaryBg = const Color(0xFFE6E4E1);
        secondaryBg = const Color(0xFFD5D2CE);
        tileBg = const Color(0xFFF2F1EF);
        activeTile = const Color(0xFF8A8179);
        textPrimary = const Color(0xFF3A3733);
        textSecondary = const Color(0xFF605C57);
        accent = const Color(0xFF726B63);
        break;
      case 'clay':
        primaryBg = const Color(0xFFE7E0D8);
        secondaryBg = const Color(0xFFD6CEC4);
        tileBg = const Color(0xFFF3EDE5);
        activeTile = const Color(0xFFA08876);
        textPrimary = const Color(0xFF3C3530);
        textSecondary = const Color(0xFF635A52);
        accent = const Color(0xFF8D7A68);
        break;
      case 'mist':
        primaryBg = const Color(0xFFE1E7EB);
        secondaryBg = const Color(0xFFD2DCE3);
        tileBg = const Color(0xFFEDF2F5);
        activeTile = const Color(0xFF6B8CA3);
        textPrimary = const Color(0xFF2D3A42);
        textSecondary = const Color(0xFF566772);
        accent = const Color(0xFF5A7A8F);
        break;
      case 'earth':
      default:
        primaryBg = const Color(0xFFE8E5DD);
        secondaryBg = const Color(0xFFD4CFC4);
        tileBg = const Color(0xFFF5F3ED);
        activeTile = const Color(0xFF9D8B6C);
        textPrimary = const Color(0xFF3D3935);
        textSecondary = const Color(0xFF6B635A);
        accent = const Color(0xFF8F7A5E);
        break;
    }

    return ThemeData(
      primaryColor: accent,
      scaffoldBackgroundColor: primaryBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent, 
        background: primaryBg,
        surface: tileBg,
        onSurface: textPrimary,
      ),
      textTheme: GoogleFonts.outfitTextTheme().apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      cardColor: tileBg,
      canvasColor: secondaryBg, // used for header/panels
      highlightColor: activeTile, // used for playing state
      indicatorColor: accent,
      useMaterial3: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    
    return MaterialApp(
      title: 'Background Noise Player',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(state.currentTheme),
      home: const HomeScreen(),
    );
  }
}
