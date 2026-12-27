import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../cocoly_chat.dart';

abstract final class CocolyChatTheme {
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSecondary = Color(0xFFEDE8FF);
  static const foreground = Color(0xFF171421);
  static const secondaryText = Color(0xFF726C80);
  static const metadataText = Color(0xFF5D566B);
  static const border = Color(0xFFE9E6F1);
  static const error = Color(0xFFB42318);

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = foreground,
    double? height,
  }) => TextStyle(
    fontFamily: CocolyBrand.fontFamily,
    package: CocolyBrand.fontPackage,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );

  static Color accent(String? hex) {
    if (hex == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) {
      return CocolyBrand.primary;
    }
    return Color(int.parse('FF${hex.substring(1)}', radix: 16));
  }

  static Color primary(BuildContext context) =>
      _CocolyChatColorScope.maybeOf(context)?.primary ?? CocolyBrand.primary;

  static Color primaryText(BuildContext context) =>
      _CocolyChatColorScope.maybeOf(context)?.primaryText ??
      CocolyBrand.primaryText;

  static Color launcher(BuildContext context) =>
      _CocolyChatColorScope.maybeOf(context)?.launcher ??
      _darkenToLuminance(CocolyBrand.primary, 0.30, 0.98);
}

/// Applies a single installation's brand color only inside its chat UI.
class CocolyChatColorScope extends StatelessWidget {
  const CocolyChatColorScope({
    super.key,
    required this.color,
    required this.child,
  });

  final String? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final valid =
        color != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color!);
    return _CocolyChatColorScope(
      primary: valid ? CocolyChatTheme.accent(color) : CocolyBrand.primary,
      primaryText: valid
          ? _readableAccent(CocolyChatTheme.accent(color))
          : CocolyBrand.primaryText,
      launcher: _darkenToLuminance(CocolyChatTheme.accent(color), 0.30, 0.98),
      child: child,
    );
  }
}

class _CocolyChatColorScope extends InheritedWidget {
  const _CocolyChatColorScope({
    required this.primary,
    required this.primaryText,
    required this.launcher,
    required super.child,
  });

  final Color primary;
  final Color primaryText;
  final Color launcher;

  static _CocolyChatColorScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CocolyChatColorScope>();

  @override
  bool updateShouldNotify(_CocolyChatColorScope oldWidget) =>
      primary != oldWidget.primary ||
      primaryText != oldWidget.primaryText ||
      launcher != oldWidget.launcher;
}

Color _readableAccent(Color color) => _darkenToLuminance(color, 0.179, 0.9);

Color _darkenToLuminance(Color color, double maximum, double factor) {
  var red = (color.r * 255).round();
  var green = (color.g * 255).round();
  var blue = (color.b * 255).round();
  double luminance() {
    double linear(int channel) {
      final value = channel / 255;
      return value <= 0.04045
          ? value / 12.92
          : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    }

    return linear(red) * 0.2126 +
        linear(green) * 0.7152 +
        linear(blue) * 0.0722;
  }

  while (luminance() > maximum) {
    red = (red * factor).floor();
    green = (green * factor).floor();
    blue = (blue * factor).floor();
  }
  return Color.fromARGB(255, red, green, blue);
}
