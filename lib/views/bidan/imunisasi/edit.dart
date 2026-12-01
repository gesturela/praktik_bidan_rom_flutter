import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanImunisasiEdit extends StatelessWidget {
  final String pemeriksaanId;
  final String jenisImunisasiId;
  const BidanImunisasiEdit({
    super.key,
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanImunisasiEdit', 'pemeriksaanId: $pemeriksaanId', 'jenisImunisasiId: $jenisImunisasiId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
