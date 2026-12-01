import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafPasienIndex extends StatelessWidget {
  const StafPasienIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafPasienIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
