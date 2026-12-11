import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The icon for Google's store. Apple's builds use a neutral storefront:
/// App Review guideline 2.3.10 bars other mobile platforms' imagery (the
/// Android robot) from iOS and macOS apps. Android, web and desktop keep it.
IconData get googleStoreIcon =>
    !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)
    ? Icons.storefront_rounded
    : Icons.android;

/// Accent colors for store row icons (Play / App Store).
abstract final class StoreBrandIconColors {
  /// Android brand green.
  static const Color androidGreen = Color(0xFF3DDC84);

  /// iOS-style blue for the Apple icon.
  static const Color appleBlue = Color(0xFF007AFF);
}

Color? storeBrandIconTint(String? store) {
  switch (store) {
    case 'App Store':
      return StoreBrandIconColors.appleBlue;
    case 'Play Store':
      return StoreBrandIconColors.androidGreen;
    default:
      return null;
  }
}
