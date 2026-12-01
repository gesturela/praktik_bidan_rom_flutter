import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafJadwalKontrolIndex extends StatelessWidget {
  const StafJadwalKontrolIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafJadwalKontrolIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
