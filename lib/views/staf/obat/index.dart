import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafObatIndex extends StatelessWidget {
  const StafObatIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafObatIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
