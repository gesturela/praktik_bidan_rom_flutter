import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/obat_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Detail Obat (peran Admin). Dipakai oleh app_router.dart:
///   GoRoute(
///     path: AppRoutes.adminObatShow,
///     builder: (_, state) => AdminObatShow(id: state.pathParameters['id']!),
///   )
///
/// Mengikuti CRUD_DESIGN.md bagian 4.B:
///   header ringkasan profil selebar area kerja, lalu grid informasi.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (AdminObatViewModel, sama dengan edit.dart)
/// ---------------------------------------------------------------------------
///   ObatModel? get obat                   -> detail obat (null jika belum / gagal dimuat)
///   Future<void> muatDetail(String id)    -> pakai jalankan(); mengisi `obat`
///   Future<bool> hapus(String id)         -> pakai kirim(); true jika berhasil
///
/// ObatModel dipakai lewat: id, namaObat, hargaJual (num atau String desimal).

// =============================================================================
// WARNA LOKAL (pastel sesuai CRUD_DESIGN.md bagian 3.B)
// =============================================================================

class _Pastel {
  _Pastel._();

  static const Color skyLatar = Color(0xFFE0F2FE); // sky-100
  static const Color skyIkon = Color(0xFF0284C7); // sky-600
  static const Color hijauLatar = Color(0xFFD1FAE5); // emerald-100
  static const Color hijauIkon = Color(0xFF059669); // emerald-600
  static const Color kuningLatar = Color(0xFFFEF3C7); // amber-100
  static const Color kuningIkon = Color(0xFFD97706); // amber-600

  // Teks badge dibuat lebih gelap agar kontras terhadap latar (WCAG AA).
  static const Color hijauTeks = Color(0xFF166534); // green-800
  static const Color kuningTeks = Color(0xFF92400E); // amber-800
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Decimal dari Laravel sering datang sebagai String ("15000.00").
double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// 15000 -> "Rp 15.000"
String _rupiah(double angka) {
  final String bulat = angka.round().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < bulat.length; i++) {
    final int sisa = bulat.length - i;
    hasil.write(bulat[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return 'Rp $hasil';
}

/// 7 -> "OBT-007"
String _kode(ObatModel obat) {
  return 'OBT-${obat.id.toString().padLeft(3, '0')}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class AdminObatShow extends StatelessWidget {
  final String id; // dari path /admin/obat/:id

  const AdminObatShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // View model khusus halaman ini; langsung memuat data obat.
    return ChangeNotifierProvider<AdminObatViewModel>(
      create: (_) => AdminObatViewModel()..muatDetail(id),
      child: _HalamanDetail(id: id),
    );
  }
}

class _HalamanDetail extends StatefulWidget {
  final String id;

  const _HalamanDetail({required this.id});

  @override
  State<_HalamanDetail> createState() => _HalamanDetailState();
}

class _HalamanDetailState extends State<_HalamanDetail> {
  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() {
    context.go(AppRoutes.adminObat);
  }

  void _ubah() {
    context.go(AppRoutes.toAdminObatEdit(widget.id));
  }

  Future<void> _hapus(ObatModel obat) async {
    final AdminObatViewModel vm = context.read<AdminObatViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: obat.namaObat,
    );
    if (yakin == false) {
      return;
    }
    if (!mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(widget.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Obat "${obat.namaObat}" berhasil dihapus.');
      context.go(AppRoutes.adminObat);
    } else if (vm.error != null && vm.error!.konflik) {
      // 409: obat sudah dipakai di resep / pembelian / transaksi.
      Notifier.peringatan(
        context,
        vm.pesanError ?? 'Obat ini sudah dipakai sehingga tidak dapat dihapus.',
      );
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Obat gagal dihapus.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AdminObatViewModel vm = context.watch<AdminObatViewModel>();
    final ObatModel? obat = vm.obat;

    // Tarik ke bawah untuk memuat ulang (berguna di layar sentuh).
    return RefreshIndicator(
      onRefresh: () => vm.muatDetail(widget.id),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                onKembali: _kembali,
                // Tombol aksi hanya muncul setelah data tersedia.
                onUbah: obat == null || vm.sibuk ? null : _ubah,
                onHapus: obat == null || vm.sibuk ? null : () => _hapus(obat),
                tampilAksi: obat != null,
                menghapus: vm.sedangMenyimpan,
              ),
              const SizedBox(height: AppSpacing.s6),
              _isiHalaman(vm, obat),
            ],
          ),
        ),
      ),
    );
  }

  /// Memilih tampilan: memuat -> error -> detail.
  Widget _isiHalaman(AdminObatViewModel vm, ObatModel? obat) {
    // 1) Sedang memuat -> skeleton seukuran detail.
    if (obat == null && vm.sedangMemuat) {
      return const _SkeletonDetail();
    }

    // 2) Gagal memuat / tidak ditemukan.
    if (obat == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;

      return Card(
        child: _KeadaanError(
          ikon: hilang
              ? Icons.search_off
              : (vm.error != null && vm.error!.masalahJaringan
                  ? Icons.wifi_off_outlined
                  : Icons.error_outline),
          judul: hilang ? 'Obat tidak ditemukan' : 'Data obat gagal dimuat',
          pesan: hilang
              ? 'Data obat ini mungkin sudah dihapus. Kembali ke daftar untuk melihat data terbaru.'
              : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
          teksTombol: hilang ? 'Kembali ke Daftar' : 'Coba Lagi',
          ikonTombol: hilang ? Icons.arrow_back : Icons.refresh,
          onTombol: hilang ? _kembali : () => vm.muatDetail(widget.id),
        ),
      );
    }

    // 3) Detail.
    final double harga = _keDouble(obat.hargaJual);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfilObat(obat: obat, sudahDiatur: harga > 0),
        const SizedBox(height: AppSpacing.s4),
        _BarisRingkasan(
          harga: harga,
          onLihatStok: () => context.go(AppRoutes.adminObatStok),
        ),
        const SizedBox(height: AppSpacing.s4),
        _Catatan(sudahDiatur: harga > 0),
      ],
    );
  }
}

// =============================================================================
// HEADER (judul + tombol aksi)
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onKembali;
  final VoidCallback? onUbah;
  final VoidCallback? onHapus;
  final bool tampilAksi;
  final bool menghapus;

  const _Header({
    required this.onKembali,
    required this.onUbah,
    required this.onHapus,
    required this.tampilAksi,
    required this.menghapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar obat',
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
                child: Text('Detail Obat', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Informasi lengkap obat dan harga jualnya.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (!tampilAksi) {
      return judul;
    }

    // Hapus memakai warna bahaya + ikon + teks (tidak hanya warna) dan berada
    // terpisah dari tombol utama agar tidak tertekan tanpa sengaja.
    final Widget tombolHapus = OutlinedButton.icon(
      onPressed: onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: const BorderSide(color: AppColors.danger),
      ),
      icon: menghapus
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.danger,
              ),
            )
          : const Icon(Icons.delete_outline, size: 20),
      label: Text(menghapus ? 'Menghapus...' : 'Hapus'),
    );

    final Widget tombolUbah = FilledButton.icon(
      onPressed: onUbah,
      icon: const Icon(Icons.edit_outlined, size: 20),
      label: const Text('Ubah'),
    );

    // Layar sempit: judul di atas, tombol selebar layar di bawahnya.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombolUbah,
          const SizedBox(height: AppSpacing.s2),
          tombolHapus,
        ],
      );
    }

    // Layar lebar: judul di kiri, tombol aksi di kanan.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        tombolHapus,
        const SizedBox(width: AppSpacing.s3),
        tombolUbah,
      ],
    );
  }
}

// =============================================================================
// PROFIL OBAT (header ringkasan)
// =============================================================================

class _ProfilObat extends StatelessWidget {
  final ObatModel obat;
  final bool sudahDiatur;

  const _ProfilObat({required this.obat, required this.sudahDiatur});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tema.colorScheme.primaryContainer,
                borderRadius: AppRadius.xlAll,
              ),
              child: Icon(
                Icons.medication_outlined,
                size: 32,
                color: tema.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: AppSpacing.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      obat.namaObat,
                      style: tema.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Wrap(
                    spacing: AppSpacing.s3,
                    runSpacing: AppSpacing.s2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        _kode(obat),
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      _BadgeHarga(sudahDiatur: sudahDiatur),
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

// =============================================================================
// RINGKASAN (3 kartu: harga, status harga, stok)
// =============================================================================

class _BarisRingkasan extends StatelessWidget {
  final double harga;
  final VoidCallback onLihatStok;

  const _BarisRingkasan({required this.harga, required this.onLihatStok});

  @override
  Widget build(BuildContext context) {
    final bool sudahDiatur = harga > 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        const double jarak = AppSpacing.s4;
        final int kolom = constraints.maxWidth >= 720 ? 3 : 1;
        final double lebar =
            (constraints.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            _KartuInfo(
              lebar: lebar,
              label: 'Harga Jual',
              nilai: sudahDiatur ? _rupiah(harga) : '-',
              ikon: Icons.payments_outlined,
              latarIkon: AppColors.pink[100]!,
              warnaIkon: AppColors.pink[600]!,
            ),
            _KartuInfo(
              lebar: lebar,
              label: 'Status Harga',
              nilai: sudahDiatur ? 'Sudah diatur' : 'Belum diatur',
              ikon: sudahDiatur
                  ? Icons.check_circle_outline
                  : Icons.warning_amber_rounded,
              latarIkon: sudahDiatur ? _Pastel.hijauLatar : _Pastel.kuningLatar,
              warnaIkon: sudahDiatur ? _Pastel.hijauIkon : _Pastel.kuningIkon,
            ),
            _KartuInfo(
              lebar: lebar,
              label: 'Stok Obat',
              nilai: 'Lihat rincian',
              ikon: Icons.inventory_2_outlined,
              latarIkon: _Pastel.skyLatar,
              warnaIkon: _Pastel.skyIkon,
              onTap: onLihatStok,
            ),
          ],
        );
      },
    );
  }
}

/// Kartu informasi: kotak ikon pastel di kiri, label di atas, nilai tebal di bawah.
/// Jika [onTap] diisi, seluruh kartu bisa ditekan dan menampilkan panah.
class _KartuInfo extends StatelessWidget {
  final double lebar;
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latarIkon;
  final Color warnaIkon;
  final VoidCallback? onTap;

  const _KartuInfo({
    required this.lebar,
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latarIkon,
    required this.warnaIkon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget isi = Padding(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: latarIkon,
              borderRadius: AppRadius.lgAll,
            ),
            child: Icon(ikon, color: warnaIkon, size: 24),
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.s1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    nilai,
                    maxLines: 1,
                    style: tema.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
        ],
      ),
    );

    return SizedBox(
      width: lebar,
      child: Semantics(
        container: true,
        button: onTap != null,
        excludeSemantics: true,
        label: '$label: $nilai',
        onTap: onTap,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: onTap == null ? isi : InkWell(onTap: onTap, child: isi),
        ),
      ),
    );
  }
}

/// Penjelasan singkat sesuai kondisi harga (membantu admin memutuskan langkah berikutnya).
class _Catatan extends StatelessWidget {
  final bool sudahDiatur;

  const _Catatan({required this.sudahDiatur});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String teks = sudahDiatur
        ? 'Harga jual ini dipakai untuk transaksi dan resep berikutnya. '
            'Transaksi dan resep lama menyimpan salinan harganya sendiri sehingga tidak berubah.'
        : 'Harga jual belum ditetapkan (Rp 0). Tekan Ubah untuk mengisi harga '
            'sebelum obat dipakai pada resep atau transaksi.';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            sudahDiatur ? Icons.info_outline : Icons.warning_amber_rounded,
            size: 20,
            color: sudahDiatur ? AppColors.info : _Pastel.kuningIkon,
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(teks, style: tema.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

// =============================================================================
// BADGE
// =============================================================================

/// Badge status harga. Makna TIDAK hanya lewat warna: ada ikon dan teks
/// (agar jelas bagi pengguna buta warna).
class _BadgeHarga extends StatelessWidget {
  final bool sudahDiatur;

  const _BadgeHarga({required this.sudahDiatur});

  @override
  Widget build(BuildContext context) {
    final Color latar = sudahDiatur ? _Pastel.hijauLatar : _Pastel.kuningLatar;
    final Color warna = sudahDiatur ? _Pastel.hijauTeks : _Pastel.kuningTeks;
    final IconData ikon =
        sudahDiatur ? Icons.check_circle_outline : Icons.error_outline;
    final String teks = sudahDiatur ? 'Harga sudah diatur' : 'Harga belum diatur';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.s1),
          Text(
            teks,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warna,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN ERROR
// =============================================================================

class _KeadaanError extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _KeadaanError({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s10,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                ikon,
                size: 32,
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              judul,
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s5),
            OutlinedButton.icon(
              onPressed: onTombol,
              icon: Icon(ikonTombol, size: 20),
              label: Text(teksTombol),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON (loading state berbentuk halaman detail)
// =============================================================================

class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Memuat detail obat',
      child: _Kedip(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: const [
            Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.s6),
                child: Row(
                  children: [
                    _KotakSkeleton(lebar: 64, tinggi: 64),
                    SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _KotakSkeleton(lebar: 200, tinggi: 20),
                          SizedBox(height: AppSpacing.s3),
                          _KotakSkeleton(lebar: 140, tinggi: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: AppSpacing.s4),
            Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.s4),
                child: Row(
                  children: [
                    _KotakSkeleton(lebar: 44, tinggi: 44),
                    SizedBox(width: AppSpacing.s3),
                    Expanded(child: _KotakSkeleton(tinggi: 20)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KotakSkeleton extends StatelessWidget {
  final double? lebar;
  final double tinggi;

  const _KotakSkeleton({this.lebar, required this.tinggi});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.mdAll,
      ),
    );
  }
}

/// Efek berkedip lembut. Berhenti jika pengguna mematikan animasi di perangkatnya.
class _Kedip extends StatefulWidget {
  final Widget child;

  const _Kedip({required this.child});

  @override
  State<_Kedip> createState() => _KedipState();
}

class _KedipState extends State<_Kedip> with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _opasitas =
      Tween<double>(begin: 0.45, end: 1).animate(_kontrol);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _kontrol.stop();
    } else if (!_kontrol.isAnimating) {
      _kontrol.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _opasitas, child: widget.child);
  }
}