// lib/theme/app_theme.dart
import 'package:flutter/material.dart';

/// Thème principal de l'application TaskFlow
/// Toutes les couleurs et styles sont centralisés ici
class AppColors {
  // ── Couleurs principales ────────────────────────────────────────────────
  
  /// Couleur primaire - Indigo moderne
  static const Color primary = Color(0xFF5B67F2);
  
  /// Couleur secondaire - Violet doux
  static const Color secondary = Color(0xFF7C3AED);
  
  /// Dégradé primaire (début)
  static const Color gradientStart = Color(0xFF4E3FCC);
  
  /// Dégradé primaire (fin)
  static const Color gradientEnd = Color(0xFF9B5FC0);
  
  /// Dégradé secondaire (début)
  static const Color gradientSecondaryStart = Color(0xFF4F46E5);
  
  /// Dégradé secondaire (fin)
  static const Color gradientSecondaryEnd = Color(0xFF6366F1);
  
  /// Dégradé vocal (début)
  static const Color gradientVoiceStart = Color(0xFF4F3FCC);
  
  /// Dégradé vocal (fin)
  static const Color gradientVoiceEnd = Color(0xFF7B5EFF);
  
  // ── États et feedback ────────────────────────────────────────────────────
  
  /// Succès / Complété
  static const Color green = Color(0xFF22C55E);
  
  /// Erreur / Suppression
  static const Color red = Color(0xFFEF4444);
  
  /// Attention / Information
  static const Color amber = Color(0xFFF59E0B);
  
  /// Info / Rappel
  static const Color blue = Color(0xFF3B82F6);
  
  /// Notification / Alerte
  static const Color orange = Color(0xFFF97316);
  
  // ── Thème clair ─────────────────────────────────────────────────────────
  
  /// Fond principal (clair)
  static const Color bgLight = Color(0xFFF7F8FC);
  
  /// Surface / Cartes (clair)
  static const Color cardLight = Colors.white;
  
  /// Texte principal (clair)
  static const Color textLight = Color(0xFF1E293B);
  
  /// Texte secondaire / muted (clair)
  static const Color mutedLight = Color(0xFF64748B);
  
  /// Bordures / séparateurs (clair)
  static const Color borderLight = Color(0xFFE2E8F0);
  
  /// Bordure plus visible (clair)
  static const Color borderHiLight = Color(0xFFCBD5E1);
  
  /// Élément désactivé (clair)
  static const Color dimLight = Color(0xFFA0AEC0);
  
  // ── Thème sombre ─────────────────────────────────────────────────────────
  
  /// Fond principal (sombre)
  static const Color bgDark = Color(0xFF0F172A);
  
  /// Surface / Cartes (sombre)
  static const Color cardDark = Color(0xFF1E293B);
  
  /// Texte principal (sombre)
  static const Color textDark = Color(0xFFF1F5F9);
  
  /// Texte secondaire / muted (sombre)
  static const Color mutedDark = Color(0xFF94A3B8);
  
  /// Bordures / séparateurs (sombre)
  static const Color borderDark = Color(0xFF334155);
  
  /// Bordure plus visible (sombre)
  static const Color borderHiDark = Color(0xFF475569);
  
  /// Élément désactivé (sombre)
  static const Color dimDark = Color(0xFF475569);
  
  // ── Alias automatiques selon le thème ───────────────────────────────────
  
  static Brightness _brightness = Brightness.light;
  
  /// Met à jour la luminosité actuelle
  static void updateBrightness(Brightness brightness) {
    _brightness = brightness;
  }
  
  /// Indique si le thème sombre est actif
  static bool get isDark => _brightness == Brightness.dark;
  
  /// Fond principal (s'adapte au thème)
  static Color get bg => isDark ? bgDark : bgLight;
  
  /// Surface / Cartes (s'adapte au thème)
  static Color get card => isDark ? cardDark : cardLight;
  
  /// Surface alternative (s'adapte au thème)
  static Color get surface => isDark ? bgDark : bgLight;
  
  /// Texte principal (s'adapte au thème)
  static Color get text => isDark ? textDark : textLight;
  
  /// Texte secondaire (s'adapte au thème)
  static Color get muted => isDark ? mutedDark : mutedLight;
  
  /// Bordures (s'adapte au thème)
  static Color get border => isDark ? borderDark : borderLight;
  
  /// Bordure plus visible (s'adapte au thème)
  static Color get borderHi => isDark ? borderHiDark : borderHiLight;
  
  /// Élément désactivé (s'adapte au thème)
  static Color get dim => isDark ? dimDark : dimLight;
  
  // ── Couleurs spécifiques pour les fréquences ───────────────────────────
  
  /// Teal pour la fréquence quotidienne
  static const Color teal = Color(0xFF14B8A6);
  
  /// Violet pour la fréquence hebdomadaire
  static const Color purple = Color(0xFF8B5CF6);
  
  /// Rose pour la fréquence mensuelle
  static const Color pink = Color(0xFFEC4899);
  
  /// Indigo pour "Une fois"
  static const Color indigo = Color(0xFF6366F1);
}

/// Thème Material Design complet
class AppTheme {
  // ── Typographie ─────────────────────────────────────────────────────────
  
  /// Police par défaut (optionnelle - décommentez si vous avez une police personnalisée)
  // static const String fontFamily = 'Poppins';
  
  // ── Thème clair ─────────────────────────────────────────────────────────
  
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    
    // Couleurs
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: AppColors.cardLight,
      background: AppColors.bgLight,
      error: AppColors.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: AppColors.textLight,
      onBackground: AppColors.textLight,
      onError: Colors.white,
    ),
    
    // Scaffold
    scaffoldBackgroundColor: AppColors.bgLight,
    
    // AppBar
    appBarTheme: const AppBarTheme(
      elevation: 0,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.textLight,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textLight,
      ),
    ),
    
    // Cards
    cardTheme: CardTheme(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      color: AppColors.cardLight,
      surfaceTintColor: Colors.transparent,
    ),
    
    // Boutons
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    ),
    
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    ),
    
    // Inputs
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.borderLight.withOpacity(0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.red),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: AppColors.mutedLight),
      labelStyle: const TextStyle(color: AppColors.mutedLight),
    ),
    
    // Textes
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: AppColors.textLight,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: AppColors.textLight,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: AppColors.textLight,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.textLight,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.textLight,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        color: AppColors.textLight,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        color: AppColors.textLight,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: AppColors.mutedLight,
      ),
    ),
    
    // Navigation
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      elevation: 8,
      backgroundColor: AppColors.cardLight,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.primary.withOpacity(0.1),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600);
        }
        return const TextStyle(color: AppColors.mutedLight);
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: AppColors.primary);
        }
        return const IconThemeData(color: AppColors.mutedLight);
      }),
    ),
    
    // Dialog
    dialogTheme: DialogTheme(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      elevation: 4,
    ),
    
    // Chip
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.bgLight,
      selectedColor: AppColors.primary,
      labelStyle: const TextStyle(color: AppColors.textLight),
      secondaryLabelStyle: const TextStyle(color: Colors.white),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
    ),
    
    // Divider
    dividerTheme: const DividerThemeData(
      color: AppColors.borderLight,
      thickness: 1,
      space: 1,
    ),
    
    // SnackBar
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      backgroundColor: AppColors.cardLight,
      contentTextStyle: const TextStyle(color: AppColors.textLight),
    ),
  );
  
  // ── Thème sombre ─────────────────────────────────────────────────────────
  
  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    
    // Couleurs
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: AppColors.cardDark,
      background: AppColors.bgDark,
      error: AppColors.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: AppColors.textDark,
      onBackground: AppColors.textDark,
      onError: Colors.white,
    ),
    
    // Scaffold
    scaffoldBackgroundColor: AppColors.bgDark,
    
    // AppBar
    appBarTheme: const AppBarTheme(
      elevation: 0,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.textDark,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textDark,
      ),
    ),
    
    // Cards
    cardTheme: CardTheme(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      color: AppColors.cardDark,
      surfaceTintColor: Colors.transparent,
    ),
    
    // Boutons (sombre)
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    
    // Inputs (sombre)
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgDark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.borderDark.withOpacity(0.5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: const TextStyle(color: AppColors.mutedDark),
    ),
    
    // Textes (sombre)
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.textDark),
      displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.textDark),
      displaySmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.textDark),
      headlineMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textDark),
      bodyLarge: TextStyle(fontSize: 16, color: AppColors.textDark),
      bodyMedium: TextStyle(fontSize: 14, color: AppColors.textDark),
      bodySmall: TextStyle(fontSize: 12, color: AppColors.mutedDark),
    ),
    
    // Navigation (sombre)
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      elevation: 8,
      backgroundColor: AppColors.cardDark,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.primary.withOpacity(0.2),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600);
        }
        return const TextStyle(color: AppColors.mutedDark);
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: AppColors.primary);
        }
        return const IconThemeData(color: AppColors.mutedDark);
      }),
    ),
    
    // Divider (sombre)
    dividerTheme: const DividerThemeData(
      color: AppColors.borderDark,
      thickness: 1,
    ),
    
    // SnackBar (sombre)
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      backgroundColor: AppColors.cardDark,
      contentTextStyle: const TextStyle(color: AppColors.textDark),
    ),
  );
}

/// Extension pour faciliter l'utilisation du thème dans les widgets
extension ThemeContext on BuildContext {
  /// Couleurs du thème actuel
  AppColorsExt get colors => AppColorsExt(this);
  
  /// Style du thème actuel
  ThemeData get theme => Theme.of(this);
  
  /// Mode sombre actif
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  
  /// Espacements standardisés
  EdgeInsets get spacing {
    return EdgeInsets.all(MediaQuery.of(this).size.width * 0.04);
  }
}

/// Extension pour accéder facilement aux couleurs
class AppColorsExt {
  final BuildContext context;
  AppColorsExt(this.context);
  
  Color get primary => AppColors.primary;
  Color get secondary => AppColors.secondary;
  Color get green => AppColors.green;
  Color get red => AppColors.red;
  Color get amber => AppColors.amber;
  Color get teal => AppColors.teal;
  Color get pink => AppColors.pink;
  Color get purple => AppColors.purple;
  Color get blue => AppColors.blue;
  Color get orange => AppColors.orange;
  Color get indigo => AppColors.indigo;
  
  Color get background => Theme.of(context).scaffoldBackgroundColor;
  Color get surface => Theme.of(context).cardColor;
  Color get text => Theme.of(context).textTheme.bodyLarge?.color ?? AppColors.textLight;
  Color get muted => Theme.of(context).textTheme.bodySmall?.color ?? AppColors.mutedLight;
  Color get border => Theme.of(context).dividerTheme.color ?? AppColors.borderLight;
}

/// Espacements standardisés
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  
  static const EdgeInsets pagePadding = EdgeInsets.all(lg);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets listPadding = EdgeInsets.symmetric(horizontal: lg, vertical: sm);
}

/// Rayons de bordure standardisés
class AppBorderRadius {
  static const BorderRadius sm = BorderRadius.all(Radius.circular(8));
  static const BorderRadius md = BorderRadius.all(Radius.circular(12));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(16));
  static const BorderRadius xl = BorderRadius.all(Radius.circular(24));
  static const BorderRadius xxl = BorderRadius.all(Radius.circular(32));
  
  static const BorderRadius pill = BorderRadius.all(Radius.circular(100));
}