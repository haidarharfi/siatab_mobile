import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Shared metric and geospatial formatting helpers using Indonesian dot thousand
/// separators (e.g. `10.959`, `1.117`) and tabular numeral font features.
class NumberFormatters {
  NumberFormatters._();

  static final NumberFormat _intFormat = NumberFormat('#,##0', 'id_ID');
  static final NumberFormat _decimalFormat = NumberFormat('#,##0.##', 'id_ID');
  static final NumberFormat _oneDecimalFormat = NumberFormat(
    '#,##0.0',
    'id_ID',
  );

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  static String formatInt(num value) => _intFormat.format(value);

  static String formatDecimal(double value) {
    if (value == 0) return '0';
    return _decimalFormat.format(value);
  }

  static String formatOneDecimal(double value) =>
      _oneDecimalFormat.format(value);

  static String formatPercent(int part, int total) {
    if (total <= 0) return '0%';
    final pct = (part / total) * 100;
    if (pct > 0 && pct < 1) {
      return '${_oneDecimalFormat.format(pct)}%';
    }
    return '${_oneDecimalFormat.format(pct).replaceAll(',0', '')}%';
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    return '${_oneDecimalFormat.format(km).replaceAll(',0', '')} km';
  }
}
