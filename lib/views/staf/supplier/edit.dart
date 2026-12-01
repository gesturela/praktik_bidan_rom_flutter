import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafSupplierEdit extends StatelessWidget {
  final String id;
  const StafSupplierEdit({
    super.key,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafSupplierEdit', 'id: $id'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
