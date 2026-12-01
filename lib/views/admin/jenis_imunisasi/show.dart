import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/jenis_imunisasi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/jenis_imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Detail Jenis Imunisasi (Admin).
///
/// Mengikuti CRUD_DESIGN.md (bagian Show): header ringkasan full-width
/// (ikon, nama, status, tombol Ubah/Hapus) + grid informasi 2 kolom.
///
/// KONTRAK VIEW MODEL (JenisImunisasiViewModel extends BaseViewModel):
///   JenisImunisasiModel? detail
///   Future<bool> ambil(int id)   // pakai jalankan(), mengisi detail
///   Future<bool> hapus(int id)   // pakai kirim()
/// KONTRAK MODEL: int id, String namaImunisasi, double harga
class AdminJenisImunisasiShow extends StatelessWidget {
  final String id; // dari path parameter router

  const AdminJenisImunisasiShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final int? idAngka = int.tryParse(id);

    return ChangeNotifierProvider<JenisImunisasiViewModel>(
      create: (_) {
        final vm = JenisImunisasiViewModel();
        if (idAngka != null) {
          vm.ambil(idAngka);
        }
        return vm;
      },
      child: _IsiHalaman(id: idAngka),
    );
  }
}

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    final int sisa = angka.length - i;
    hasil.write(angka[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return 'Rp $hasil';
}

class _IsiHalaman extends StatelessWidget {
  final int? id; // null = id di URL bukan angka
  const _IsiHalaman({required this.id});

  void _kembali(BuildContext context) => context.go(AppRoutes.adminJenisImunisasi);

  Future<void> _muat(BuildContext context) async {
    if (id != null) {
      await context.read<JenisImunisasiViewModel>().ambil(id!);
    }
  }

  Future<void> _hapus(BuildContext context, JenisImunisasiModel data) async {
    final vm = context.read<JenisImunisasiViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: data.namaImunisasi);
    if (!yakin || !context.mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(data.id);
    if (!context.mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, '"${data.namaImunisasi}" berhasil dihapus.');
      _kembali(context);
    } else {
      // 409 = masih dipakai data lain; pesannya sudah siap dari ApiException.
      Notifier.gagal(context, vm.pesanError ?? 'Data tidak dapat dihapus. Silakan coba lagi.');
      // Muat ulang agar data yang tampil tetap sesuai server.
      await vm.ambil(data.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JenisImunisasiViewModel>();
    final data = vm.detail;

    return RefreshIndicator(
      onRefresh: () => _muat(context),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BarisAtas(onKembali: () => _kembali(context)),
              const SizedBox(height: AppSpacing.s6),
              _isi(context, vm, data),
            ],
          ),
        ),
      ),
    );
  }

  Widget _isi(BuildContext context, JenisImunisasiViewModel vm, JenisImunisasiModel? data) {
    if (id == null) {
      return _KeadaanGagal(
        ikon: Icons.search_off_outlined,
        judul: 'Data tidak ditemukan',
        pesan: 'Alamat halaman tidak valid. Kembali ke daftar dan pilih data lagi.',
        teksTombol: 'Kembali ke Daftar',
        onTombol: () => _kembali(context),
      );
    }

    if (data == null) {
      if (vm.adaError && !vm.sedangMemuat) {
        final bool hilang = vm.error?.tidakDitemukan ?? false;
        return _KeadaanGagal(
          ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
          judul: hilang ? 'Data tidak ditemukan' : 'Data gagal dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          teksTombol: hilang ? 'Kembali ke Daftar' : 'Coba Lagi',
          onTombol: hilang ? () => _kembali(context) : () => _muat(context),
        );
      }
      return const _SkeletonDetail();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuRingkasan(
          data: data,
          sibuk: vm.sedangMenyimpan,
          onUbah: () => context.go(AppRoutes.toAdminJenisImunisasiEdit('${data.id}')),
          onHapus: () => _hapus(context, data),
        ),
        const SizedBox(height: AppSpacing.s6),
        _KartuInformasi(data: data),
      ],
    );
  }
}

// =============================================================================
// BARIS ATAS (kembali + judul halaman)
// =============================================================================

class _BarisAtas extends StatelessWidget {
  final VoidCallback onKembali;
  const _BarisAtas({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar jenis imunisasi',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Jenis Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Informasi lengkap vaksin dan harganya.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// HEADER DETAIL (ringkasan + aksi), full-width
// =============================================================================

class _KartuRingkasan extends StatelessWidget {
  final JenisImunisasiModel data;
  final bool sibuk;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _KartuRingkasan({
    required this.data,
    required this.sibuk,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool seluler = context.isMobile;

    final profil = Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: tema.colorScheme.primaryContainer,
          foregroundColor: tema.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.vaccines_outlined, size: 28),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data.namaImunisasi, style: tema.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.s2),
              _LencanaStatus(diatur: data.harga > 0),
            ],
          ),
        ),
      ],
    );

    final tombolUbah = FilledButton.icon(
      onPressed: sibuk ? null : onUbah,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );
    final tombolHapus = OutlinedButton.icon(
      onPressed: sibuk ? null : onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
      ),
      icon: sibuk
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.delete_outline),
      label: Text(sibuk ? 'Memproses...' : 'Hapus'),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: seluler
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profil,
                const SizedBox(height: AppSpacing.s4),
                tombolUbah,
                const SizedBox(height: AppSpacing.s2),
                tombolHapus,
              ],
            )
          : Row(
              children: [
                Expanded(child: profil),
                const SizedBox(width: AppSpacing.s4),
                tombolHapus,
                const SizedBox(width: AppSpacing.s3),
                tombolUbah,
              ],
            ),
    );
  }
}

// =============================================================================
// GRID INFORMASI (2 kolom di >= md, 1 kolom di mobile)
// =============================================================================

class _KartuInformasi extends StatelessWidget {
  final JenisImunisasiModel data;
  const _KartuInformasi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final butir = <_Butir>[
      _Butir(Icons.vaccines_outlined, 'Nama Imunisasi', data.namaImunisasi),
      _Butir(
        Icons.payments_outlined,
        'Harga',
        data.harga > 0 ? _rupiah(data.harga) : 'Rp 0 (belum ditentukan)',
      ),
      _Butir(
        Icons.fact_check_outlined,
        'Status Harga',
        data.harga > 0 ? 'Harga sudah diatur' : 'Harga belum diatur',
      ),
      _Butir(Icons.tag, 'ID Data', '${data.id}'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Informasi Imunisasi', style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s5),
          LayoutBuilder(
            builder: (context, c) {
              const double jarak = AppSpacing.s6;
              final int kolom = c.maxWidth >= Breakpoints.md ? 2 : 1;
              final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom - 0.5;
              return Wrap(
                spacing: jarak,
                runSpacing: AppSpacing.s5,
                children: [
                  for (final b in butir) SizedBox(width: lebar, child: _BarisInfo(butir: b)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Butir {
  final IconData ikon;
  final String label;
  final String nilai;
  const _Butir(this.ikon, this.label, this.nilai);
}

class _BarisInfo extends StatelessWidget {
  final _Butir butir;
  const _BarisInfo({required this.butir});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${butir.label}: ${butir.nilai}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Icon(butir.ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(butir.label, style: tema.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  butir.nilai,
                  style: tema.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// BADGE STATUS (warna + ikon + teks)
// =============================================================================

class _LencanaStatus extends StatelessWidget {
  final bool diatur;
  const _LencanaStatus({required this.diatur});

  @override
  Widget build(BuildContext context) {
    final Color warna = diatur ? AppColors.success : AppColors.warning;
    final Color teks = diatur ? const Color(0xFF15803D) : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(diatur ? Icons.check_circle : Icons.error_outline, size: 14, color: teks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            diatur ? 'Harga diatur' : 'Belum diatur',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: teks),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: GAGAL / TIDAK DITEMUKAN
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final VoidCallback onTombol;

  const _KeadaanGagal({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: Icon(ikon, size: 32),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s2),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s5),
              OutlinedButton(onPressed: onTombol, child: Text(teksTombol)),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// LOADING: SKELETON (bentuk sama dengan header + grid informasi)
// =============================================================================

class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  BoxDecoration _dekor(ThemeData tema) => BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: 'Memuat data',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.s6),
            decoration: _dekor(tema),
            child: const Row(
              children: [
                _Kerangka(lebar: 56, tinggi: 56, bulat: true),
                SizedBox(width: AppSpacing.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Kerangka(lebar: 200, tinggi: 20),
                      SizedBox(height: AppSpacing.s2),
                      _Kerangka(lebar: 96, tinggi: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          Container(
            padding: const EdgeInsets.all(AppSpacing.s6),
            decoration: _dekor(tema),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kerangka(lebar: 160, tinggi: 18),
                SizedBox(height: AppSpacing.s5),
                SizedBox(width: double.infinity, child: _Kerangka(tinggi: 40)),
                SizedBox(height: AppSpacing.s5),
                SizedBox(width: double.infinity, child: _Kerangka(tinggi: 40)),
                SizedBox(height: AppSpacing.s5),
                SizedBox(width: double.infinity, child: _Kerangka(tinggi: 40)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Kerangka extends StatefulWidget {
  final double? lebar;
  final double tinggi;
  final bool bulat;
  const _Kerangka({this.lebar, required this.tinggi, this.bulat = false});

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
      child: Container(
        width: widget.lebar,
        height: widget.tinggi,
        decoration: BoxDecoration(
          color: warna,
          shape: widget.bulat ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: widget.bulat ? null : AppRadius.smAll,
        ),
      ),
    );
  }
}