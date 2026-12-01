import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanRiwayatKunjunganIndex extends StatelessWidget {
  const BidanRiwayatKunjunganIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanRiwayatKunjunganIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
