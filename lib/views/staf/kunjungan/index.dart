import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafKunjunganIndex extends StatelessWidget {
  const StafKunjunganIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafKunjunganIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
