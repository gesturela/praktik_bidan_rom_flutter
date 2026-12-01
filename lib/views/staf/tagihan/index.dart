import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafTagihanIndex extends StatelessWidget {
  const StafTagihanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafTagihanIndex'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
