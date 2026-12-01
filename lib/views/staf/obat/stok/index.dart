import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafObatStokIndex extends StatelessWidget {
  const StafObatStokIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafObatStokIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
