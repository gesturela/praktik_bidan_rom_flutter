import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanPasienIndex extends StatelessWidget {
  const BidanPasienIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanPasienIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
