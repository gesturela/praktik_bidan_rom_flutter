import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanResepIndex extends StatelessWidget {
  final String? pemeriksaanId;
  const BidanResepIndex({
    super.key,
    this.pemeriksaanId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanResepIndex', 'pemeriksaanId: $pemeriksaanId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
