import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_theme.dart';
import '../../../models/pengguna_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pengguna_view_model.dart';
import '../../partials/notifier.dart';
import 'create.dart';

/// Halaman detail pengguna (hanya baca) + aksi ubah / hapus.
class AdminPenggunaShow extends StatefulWidget {
  final String id;
  const AdminPenggunaShow({super.key, required this.id});

  @override
  State<AdminPenggunaShow> createState() => _AdminPenggunaShowState();
}

class _AdminPenggunaShowState extends State<AdminPenggunaShow> {
  final PenggunaViewModel _vm = PenggunaViewModel();

  @override
  void initState() {
    super.initState();
    _vm.muatDetail(widget.id);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _ubah() async {
    await context.push(AppRoutes.toAdminPenggunaEdit(widget.id));
    if (mounted) {
      _vm.muatDetail(widget.id); // data mungkin sudah berubah
    }
  }

  Future<void> _hapus(PenggunaModel p) async {
    final bool setuju = await Notifier.konfirmasiHapus(
      context,
      nama: p.nama,
    );
    if (!setuju || !mounted) return;

    final bool ok = await _vm.hapus(widget.id);
    if (!mounted) return;

    if (ok) {
      Notifier.sukses(context, 'Pengguna berhasil dihapus.');
      kembaliAtauKeDaftar(context, true);
    } else {
      // Contoh: 409 bila pengguna sudah punya riwayat kunjungan / transaksi.
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal menghapus pengguna.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AppContainer(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final p = _vm.detail;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PenggunaPageHeader(
                  judul: 'Detail Pengguna',
                  subjudul: 'Informasi lengkap akun pengguna.',
                  tampilkanKembali: true,
                  aksi: p == null
                      ? const []
                      : [
                          FilledButton.icon(
                            onPressed: _vm.sibuk ? null : _ubah,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Ubah'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _vm.sibuk ? null : () => _hapus(p),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                            ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Hapus'),
                          ),
                        ],
                ),
                const SizedBox(height: AppSpacing.s6),
                if (p == null && _vm.sedangMemuat)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.s12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (p == null)
                  _Gagal(
                    pesan: _vm.pesanError ?? 'Data pengguna tidak dapat dimuat.',
                    onCobaLagi: () => _vm.muatDetail(widget.id),
                  )
                else ...[
                  _KartuProfil(p: p),
                  const SizedBox(height: AppSpacing.s4),
                  _KartuRincian(p: p),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------

class _KartuProfil extends StatelessWidget {
  final PenggunaModel p;
  const _KartuProfil({required this.p});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String inisial = p.nama.trim().isEmpty ? '?' : p.nama.trim()[0].toUpperCase();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              child: Text(
                inisial,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nama, style: tema.textTheme.headlineSmall),
                  const SizedBox(height: 2),
                  Text('@${p.username}', style: tema.textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.s3),
                  Wrap(
                    spacing: AppSpacing.s2,
                    runSpacing: AppSpacing.s2,
                    children: [
                      PenggunaPeranBadge(peranId: p.peranId),
                      PenggunaStatusBadge(aktif: p.aktif),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuRincian extends StatelessWidget {
  final PenggunaModel p;
  const _KartuRincian({required this.p});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final peran = cariOpsiPeran(p.peranId);
    final String noHp = (p.noHp ?? '').trim();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Rincian akun', style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s2),
            _Baris(label: 'ID', nilai: '${p.id}'),
            const Divider(),
            _Baris(label: 'Nama lengkap', nilai: p.nama),
            const Divider(),
            _Baris(label: 'Username', nilai: p.username),
            const Divider(),
            _Baris(label: 'Nomor HP', nilai: noHp.isEmpty ? '-' : noHp),
            const Divider(),
            _Baris(
              label: 'Peran',
              nilai: peran == null ? '-' : '${peran.nama} - ${peran.keterangan}',
            ),
            const Divider(),
            _Baris(label: 'Status', nilai: p.aktif ? 'Aktif - dapat login' : 'Nonaktif - tidak dapat login'),
          ],
        ),
      ),
    );
  }
}

class _Baris extends StatelessWidget {
  final String label;
  final String nilai;
  const _Baris({required this.label, required this.nilai});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final labelTeks = Text(label, style: tema.textTheme.bodySmall);
    final nilaiTeks = Text(nilai, style: tema.textTheme.bodyMedium);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
      child: context.isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelTeks, const SizedBox(height: 2), nilaiTeks],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 180, child: labelTeks),
                Expanded(child: nilaiTeks),
              ],
            ),
    );
  }
}

class _Gagal extends StatelessWidget {
  final String pesan;
  final VoidCallback onCobaLagi;
  const _Gagal({required this.pesan, required this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s8),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.danger),
            const SizedBox(height: AppSpacing.s3),
            Text(pesan, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s4),
            FilledButton.icon(
              onPressed: onCobaLagi,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}