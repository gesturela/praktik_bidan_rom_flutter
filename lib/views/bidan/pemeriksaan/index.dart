import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanPemeriksaanIndex extends StatelessWidget {
  const BidanPemeriksaanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanPemeriksaanIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
