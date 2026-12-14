import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';

import '../operation_fee/operation_fee_style.dart';

/// Opens a month-only picker for the Finance tabs.
///
/// A calendar date picker makes the user choose a day that the report then
/// throws away. This dialog shows a year switcher and the twelve months, so the
/// only choice is the month itself.
Future<DateTime?> showMonthPicker({
  required BuildContext context,
  required DateTime initialMonth,
  required DateTime firstMonth,
  required DateTime lastMonth,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (context) => _MonthPickerDialog(
      initialMonth: initialMonth,
      firstMonth: firstMonth,
      lastMonth: lastMonth,
    ),
  );
}

class _MonthPickerDialog extends StatefulWidget {
  final DateTime initialMonth;
  final DateTime firstMonth;
  final DateTime lastMonth;

  const _MonthPickerDialog({
    required this.initialMonth,
    required this.firstMonth,
    required this.lastMonth,
  });

  @override
  State<_MonthPickerDialog> createState() => _MonthPickerDialogState();
}

class _MonthPickerDialogState extends State<_MonthPickerDialog> {
  late int _year = widget.initialMonth.year;

  bool get _canGoBack => _year > widget.firstMonth.year;

  bool get _canGoForward => _year < widget.lastMonth.year;

  bool _isDisabled(int month) {
    if (_year < widget.firstMonth.year || _year > widget.lastMonth.year) {
      return true;
    }
    if (_year == widget.firstMonth.year && month < widget.firstMonth.month) {
      return true;
    }
    if (_year == widget.lastMonth.year && month > widget.lastMonth.month) {
      return true;
    }
    return false;
  }

  bool _isSelected(int month) =>
      _year == widget.initialMonth.year && month == widget.initialMonth.month;

  void _changeYear(int delta) {
    final next = _year + delta;
    if (next < widget.firstMonth.year || next > widget.lastMonth.year) return;
    setState(() => _year = next);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Dialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.t('Select a month'),
                      style: ofText(
                        size: 15,
                        weight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 19, color: p.textMuted),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    _YearButton(
                      icon: Icons.chevron_left_rounded,
                      enabled: _canGoBack,
                      onTap: () => _changeYear(-1),
                    ),
                    Expanded(
                      child: Text(
                        '$_year',
                        textAlign: TextAlign.center,
                        style: ofText(
                          size: 13,
                          weight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    _YearButton(
                      icon: Icons.chevron_right_rounded,
                      enabled: _canGoForward,
                      onTap: () => _changeYear(1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.5,
                children: [
                  for (var month = 1; month <= 12; month++)
                    _MonthCell(
                      label: DateFormat('MMM').format(DateTime(_year, month)),
                      selected: _isSelected(month),
                      disabled: _isDisabled(month),
                      onTap: () =>
                          Navigator.of(context).pop(DateTime(_year, month)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YearButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _YearButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      onPressed: enabled ? onTap : null,
      icon: Icon(
        icon,
        size: 20,
        color: enabled ? p.textPrimary : p.textMuted.withValues(alpha: 0.35),
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _MonthCell extends StatelessWidget {
  final String label;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  const _MonthCell({
    required this.label,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final background = selected
        ? p.primary
        : disabled
        ? p.surfaceAlt.withValues(alpha: 0.4)
        : p.surfaceAlt;
    final foreground = selected
        ? Colors.white
        : disabled
        ? p.textMuted.withValues(alpha: 0.45)
        : p.textPrimary;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(9),
        child: Center(
          child: Text(
            label,
            style: ofText(
              size: 12,
              weight: selected ? FontWeight.w700 : FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}
