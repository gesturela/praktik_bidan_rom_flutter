import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanResepEdit extends StatelessWidget {
  final String pemeriksaanId;
  final String obatId;
  const BidanResepEdit({
    super.key,
    required this.pemeriksaanId,
    required this.obatId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanResepEdit', 'pemeriksaanId: $pemeriksaanId', 'obatId: $obatId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
