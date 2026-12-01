import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanKbShow extends StatelessWidget {
  final String pemeriksaanId;
  const BidanKbShow({
    super.key,
    required this.pemeriksaanId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanKbShow', 'pemeriksaanId: $pemeriksaanId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
