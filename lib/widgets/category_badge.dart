import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.categoryBg(category),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        category,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppTheme.categoryFg(category),
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
