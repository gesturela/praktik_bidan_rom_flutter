import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class OwnerLaporanRingkasanIndex extends StatelessWidget {
  const OwnerLaporanRingkasanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['OwnerLaporanRingkasanIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
