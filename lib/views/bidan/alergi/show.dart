import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanAlergiShow extends StatelessWidget {
  final String pasienId;
  final String namaAlergi;
  const BidanAlergiShow({
    super.key,
    required this.pasienId,
    required this.namaAlergi,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanAlergiShow', 'pasienId: $pasienId', 'namaAlergi: $namaAlergi'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
