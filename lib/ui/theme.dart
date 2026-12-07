import 'package:flutter/material.dart';

/// One place for colours, so the whole app stays consistent.
/// Calm light surfaces, a deep navy for headers and two soft agency colours.
class AppColors {
  static const Color ink = Color(0xFF0F1B2D); // main text
  static const Color muted = Color(0xFF6B7789); // secondary text
  static const Color faint = Color(0xFF9AA5B5); // hints, chevrons
  static const Color bg = Color(0xFFF4F6FA); // screen background
  static const Color card = Color(0xFFFFFFFF);
  static const Color line = Color(0xFFE6EAF0);

  static const Color navy = Color(0xFF14223B); // header gradient start
  static const Color navy2 = Color(0xFF28458F); // header gradient end

  static const Color primary = Color(0xFF3558E0);
  static const Color primarySoft = Color(0xFFE9EEFF);

  static const Color amts = Color(0xFFE5484D); // AMTS red
  static const Color amtsSoft = Color(0xFFFDECEC);
  static const Color amtsTrack = Color(0xFFF3C4C6);

  static const Color brts = Color(0xFF13A579); // BRTS (Janmarg) green
  static const Color brtsSoft = Color(0xFFE2F5EE);
  static const Color brtsTrack = Color(0xFFB7E3D2);

  static const Color live = Color(0xFF16A34A); // "live" indicator
  static const Color warn = Color(0xFFB25E00);
}

Color agencyColor(String agency) => agency == 'BRTS' ? AppColors.brts : AppColors.amts;
Color agencySoft(String agency) => agency == 'BRTS' ? AppColors.brtsSoft : AppColors.amtsSoft;
Color agencyTrack(String agency) => agency == 'BRTS' ? AppColors.brtsTrack : AppColors.amtsTrack;

/// Soft shadow used by every card.
const List<BoxShadow> softShadow = [
  BoxShadow(color: Color(0x120F1B2D), blurRadius: 20, offset: Offset(0, 8)),
];

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
    scaffoldBackgroundColor: AppColors.bg,
    // smooth slide when opening a stop or a route (same on Android and iPhone)
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.primarySoft,
      surfaceTintColor: Colors.transparent,
      height: 66,
    ),
  );
}
