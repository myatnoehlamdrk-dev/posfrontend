import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';

/// The row drawn under a lazy-loaded table while the next page is in flight.
///
/// It keeps the table's 54 px row height so the scroll position does not jump
/// when the page arrives.
class BiLoadingMoreRow extends StatelessWidget {
  final AppPalette palette;

  const BiLoadingMoreRow({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.primary,
          ),
        ),
      ),
    );
  }
}
