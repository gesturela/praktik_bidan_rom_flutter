import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanKbIndex extends StatelessWidget {
  const BidanKbIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanKbIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
