import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanImunisasiIndex extends StatelessWidget {
  final String? pemeriksaanId;
  const BidanImunisasiIndex({
    super.key,
    this.pemeriksaanId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanImunisasiIndex', 'pemeriksaanId: $pemeriksaanId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
