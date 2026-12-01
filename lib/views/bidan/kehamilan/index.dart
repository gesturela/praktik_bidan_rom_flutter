import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanKehamilanIndex extends StatelessWidget {
  const BidanKehamilanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanKehamilanIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
