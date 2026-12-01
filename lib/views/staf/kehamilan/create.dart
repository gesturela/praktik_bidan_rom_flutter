import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafKehamilanCreate extends StatelessWidget {
  final String? pasienId;
  const StafKehamilanCreate({
    super.key,
    this.pasienId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafKehamilanCreate', 'pasienId: $pasienId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
