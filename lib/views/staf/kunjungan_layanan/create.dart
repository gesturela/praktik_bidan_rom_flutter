import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafKunjunganLayananCreate extends StatelessWidget {
  final String? kunjunganId;
  const StafKunjunganLayananCreate({
    super.key,
    this.kunjunganId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafKunjunganLayananCreate', 'kunjunganId: $kunjunganId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
