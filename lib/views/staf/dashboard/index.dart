import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafDashboardIndex extends StatelessWidget {
  const StafDashboardIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafDashboardIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
