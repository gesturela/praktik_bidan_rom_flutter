import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafAntrianLayarIndex extends StatelessWidget {
  const StafAntrianLayarIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            ['StafAntrianLayarIndex'].join('\n'),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
