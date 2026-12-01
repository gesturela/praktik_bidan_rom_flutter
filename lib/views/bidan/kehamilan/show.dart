import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class BidanKehamilanShow extends StatelessWidget {
  final String id;
  const BidanKehamilanShow({
    super.key,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['BidanKehamilanShow', 'id: $id'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
