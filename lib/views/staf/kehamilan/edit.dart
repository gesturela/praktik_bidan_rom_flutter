import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafKehamilanEdit extends StatelessWidget {
  final String id;
  const StafKehamilanEdit({
    super.key,
    required this.id,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafKehamilanEdit', 'id: $id'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
