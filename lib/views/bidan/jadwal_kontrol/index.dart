import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanJadwalKontrolIndex extends StatelessWidget {
  const BidanJadwalKontrolIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanJadwalKontrolIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
