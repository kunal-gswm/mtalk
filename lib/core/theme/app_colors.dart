import 'package:flutter/material.dart';

/// Color tokens for MoneyTalks' dark grey neomorphic visual identity.
abstract final class AppColors {
  // Core surfaces
  static const Color background = Color(0xFF292A2E);
  static const Color elevatedSurface = Color(0xFF32343A);
  static const Color secondarySurface = Color(0xFF25262A);

  // Subtle neomorphic light/shadow tones (restrained elevation)
  static const Color shadowLight = Color(0xFF373940);
  static const Color shadowDark = Color(0xFF1D1E22);
  static const Color borderSubtle = Color(0xFF3A3C44);

  // Text
  static const Color textPrimary = Color(0xFFF0F0F0);
  static const Color textSecondary = Color(0xFFA5A7B0);
  static const Color textMuted = Color(0xFF7B7D86);

  // Semantic accents
  static const Color accent = Color(0xFFA49AC7); // Muted violet
  static const Color positive = Color(0xFF72B99B);
  static const Color negative = Color(0xFFD98585);
}
