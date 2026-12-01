import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafPembelianObatShow extends StatelessWidget {
  final String id;
  const StafPembelianObatShow({
    super.key,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafPembelianObatShow', 'id: $id'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
