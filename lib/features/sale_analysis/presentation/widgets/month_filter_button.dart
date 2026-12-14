import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'finance_chip.dart';

/// Compact month selector used by the Finance tabs.
///
/// It reads as part of the page rather than a form control: a soft surface
/// chip with a calendar glyph and a small chevron. Geometry comes from
/// [FinanceChip] so it stays the same size as the other toolbar chips.
class MonthFilterButton extends StatelessWidget {
  final DateTime month;
  final VoidCallback onPressed;

  const MonthFilterButton({
    super.key,
    required this.month,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FinanceChip(
      icon: Icons.calendar_month_outlined,
      label: DateFormat('MMMM yyyy').format(month),
      onTap: onPressed,
      trailingIcon: Icons.keyboard_arrow_down_rounded,
    );
  }
}
