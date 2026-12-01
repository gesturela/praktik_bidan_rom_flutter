import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafAntrianIndex extends StatelessWidget {
  const StafAntrianIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafAntrianIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
