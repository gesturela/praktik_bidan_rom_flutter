import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafKunjunganCreate extends StatelessWidget {
  final String? pasienId;
  const StafKunjunganCreate({
    super.key,
    this.pasienId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafKunjunganCreate', 'pasienId: $pasienId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
