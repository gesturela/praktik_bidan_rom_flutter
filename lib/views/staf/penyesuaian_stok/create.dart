import 'package:flutter/material.dart';

/// Halaman sementara. Ganti isinya saat halaman ini dikerjakan.
class StafPenyesuaianStokCreate extends StatelessWidget {
  final String? obatId;
  const StafPenyesuaianStokCreate({
    super.key,
    this.obatId,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          ['StafPenyesuaianStokCreate', 'obatId: $obatId'].join('\n'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
