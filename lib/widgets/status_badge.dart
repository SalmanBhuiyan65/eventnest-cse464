import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final lower = label.toLowerCase();
    final Color fg;
    final Color bg;
    if (lower.contains('cancel') || lower.contains('full')) {
      fg = AppTheme.error;
      bg = const Color(0xFFFEE2E2);
    } else if (lower.contains('wait')) {
      fg = AppTheme.warning;
      bg = const Color(0xFFFEF3C7);
    } else if (lower.contains('ended')) {
      fg = AppTheme.textSecondary;
      bg = const Color(0xFFE2E8F0);
    } else {
      fg = AppTheme.success;
      bg = const Color(0xFFDCFCE7);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
