import 'package:flutter/material.dart';

/// Standardized spacing, radii, and typography tokens for MoneyTalks.
abstract final class AppTokens {
  // Spacing scale
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double spaceXxl = 24;

  // Corner radii
  static const double radiusSm = 8;
  static const double radiusMd = 10;
  static const double radiusLg = 12;
  static const double radiusXl = 14;

  // Icon sizes
  static const double iconSm = 14;
  static const double iconMd = 18;
  static const double iconLg = 20;

  // Standard tabular numeral feature list for aligned financial figures.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];
}
