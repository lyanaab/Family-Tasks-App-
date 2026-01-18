import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFFEF6A57);
  static const Color accent = Color(0xFFF7B500);

  // Background gradient
  static const Color bgTop = Color(0xFFFFF3E3);
  static const Color bgBottom = Color(0xFFFFE3C2);

  static const LinearGradient appGradient = LinearGradient(
    colors: [bgTop, bgBottom],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  // Surfaces
  static const Color surface = Colors.white; // cards/fields
  static const Color sheet = Color(0xFFFFFBF3); // bottom sheet

  // Text
  static const Color textDark = Color(0xFF222222);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSoft = Color(0xFF9AA0A6);

  // Lines
  static const Color border = Color(0xFFEFEFEF);
  static const Color fieldBorder = Color(0xFFE9E9E9);
  static const Color divider = Color(0xFFE9E2D8);
  static const Color handle = Color(0xFFE5E5E5);

  // Status
  static const Color danger = Color(0xFFE53935);
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFFFA000);

  static const Color errorBg = Color(0xFFFFE6E6);
  static const Color errorText = Color(0xFFB00020);

  // Decorative
  static const Color pinkDot = Color(0xFFFF5A76);
  static const Color purpleDot = Color(0xFF6D4CFF);
}
