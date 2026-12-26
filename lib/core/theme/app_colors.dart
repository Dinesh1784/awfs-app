import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const plum = Color(0xFF6D28D9);
  static const plumLight = Color(0xFFA855F7);
  static const plumDark = Color(0xFF3B0764);
  static const rose = Color(0xFFF472B6);

  static const background = Color(0xFFF8F7FB);
  static const surface = Colors.white;
  static const border = Color(0xFFECE9F3);
  static const textPrimary = Color(0xFF1E1B2E);
  static const textMuted = Color(0xFF7A7590);

  static const success = Color(0xFF16A34A);
  static const danger = Color(0xFFDC2626);

  static const primaryGradient = LinearGradient(
    colors: [plum, plumLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Pastel (background, foreground) pairs for badges.
class Pastel {
  const Pastel(this.bg, this.fg);
  final Color bg;
  final Color fg;

  static const rose = Pastel(Color(0xFFFDE7F1), Color(0xFFBE185D));
  static const violet = Pastel(Color(0xFFEDE4FE), Color(0xFF6D28D9));
  static const teal = Pastel(Color(0xFFDDF6F1), Color(0xFF0F766E));
  static const green = Pastel(Color(0xFFDCFCE7), Color(0xFF15803D));
  static const grey = Pastel(Color(0xFFF1F0F5), Color(0xFF6B6680));
  static const amber = Pastel(Color(0xFFFEF3C7), Color(0xFFB45309));
}
