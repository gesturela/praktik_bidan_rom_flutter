import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/resep_obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/referensi_view_model.dart';
import '../../../view_models/bidan/resep_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK YANG DIANGGAP ADA (sesuaikan nama jika di proyek berbeda)
// =============================================================================
//
// BidanResepViewModel extends BaseViewModel   (view_models/bidan/resep_view_model.dart)
//   ResepObatModel? detail
//   Future<bool> muatDetail(String pemeriksaanId, String obatId)
//        -> GET /bidan/resep/detail?pemeriksaan_id=&obat_id=
//   Future<bool> hapus(ResepObatModel item)
//        -> DELETE /bidan/resep/detail?pemeriksaan_id=&obat_id=
//
// ResepObatModel (kolom tabel resep_obat)
//   int id, pemeriksaanId, obatId
//   String dosis
//   int jumlah
//   double hargaSatuan
//   String? namaObat   <- opsional; bila null ditampilkan "Obat #id"
// =============================================================================

/// Halaman detail Resep Obat (Bidan).
///
/// Mengikuti CRUD_DESIGN.md: header detail full-width, 3 kartu ringkasan
/// (ikon di kiri, warna pastel), kartu informasi dalam grid 2 kolom,
/// serta state loading (skeleton), error, dan tidak ditemukan.
class BidanResepShow extends StatelessWidget {
  final String pemeriksaanId;
  final String obatId;

  const BidanResepShow({
    super.key,
    required this.pemeriksaanId,
    required this.obatId,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BidanResepViewModel>(
          create: (_) => BidanResepViewModel(),
        ),
        ChangeNotifierProvider<BidanReferensiViewModel>(
          create: (_) => BidanReferensiViewModel(),
        ),
      ],
      child: _DetailResep(pemeriksaanId: pemeriksaanId, obatId: obatId),
    );
  }
}

enum _Tahap { memuat, siap, gagal }

class _DetailResep extends StatefulWidget {
  final String pemeriksaanId;
  final String obatId;

  const _DetailResep({required this.pemeriksaanId, required this.obatId});

  @override
  State<_DetailResep> createState() => _DetailResepState();
}

class _DetailResepState extends State<_DetailResep> {
  _Tahap _tahap = _Tahap.memuat;
  ResepObatModel? _resep;

  bool get _parameterValid =>
      int.tryParse(widget.pemeriksaanId) != null &&
      int.tryParse(widget.obatId) != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BidanReferensiViewModel>().muatObat(); // untuk nama obat
      _muat();
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    if (!mounted) return;

    if (!_parameterValid) {
      setState(() => _tahap = _Tahap.gagal);
      return;
    }

    setState(() => _tahap = _Tahap.memuat);

    final vm = context.read<BidanResepViewModel>();
    final bool berhasil = await vm.muatDetail(widget.pemeriksaanId, widget.obatId);
    if (!mounted) return;

    final ResepObatModel? data = vm.detail;
    if (!berhasil || data == null) {
      setState(() => _tahap = _Tahap.gagal);
      return;
    }

    setState(() {
      _resep = data;
      _tahap = _Tahap.siap;
    });
  }

  void _keDaftar() {
    context.go(AppRoutes.toBidanResep(pemeriksaanId: widget.pemeriksaanId));
  }

  void _ubah() {
    context.go(AppRoutes.toBidanResepEdit(widget.pemeriksaanId, widget.obatId));
  }

  Future<void> _hapus() async {
    final ResepObatModel? resep = _resep;
    if (resep == null) return;

    final vm = context.read<BidanResepViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: _namaObat(resep));
    if (!yakin || !mounted) return;

    final bool berhasil = await vm.hapus(resep);
    if (!mounted) return;

    if (berhasil) {
      Notifier.sukses(context, 'Resep "${_namaObat(resep)}" berhasil dihapus.');
      _keDaftar();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Resep gagal dihapus.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanResepViewModel>();
    context.watch<BidanReferensiViewModel>(); // rebuild saat nama obat selesai dimuat
    final tema = Theme.of(context);
    final bool sibuk = vm.sedangMenyimpan;

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // aturan full-width
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: sibuk ? null : _keDaftar,
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('Kembali ke daftar resep'),
                ),
                const SizedBox(height: AppSpacing.s2),
                _Header(
                  resep: _tahap == _Tahap.siap ? _resep : null,
                  sibuk: sibuk,
                  onUbah: _ubah,
                  onHapus: _hapus,
                ),
                const SizedBox(height: AppSpacing.s6),
                _isi(vm, tema),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _isi(BidanResepViewModel vm, ThemeData tema) {
    switch (_tahap) {
      case _Tahap.memuat:
        return const _SkeletonDetail();

      case _Tahap.gagal:
        final bool tidakAda = !_parameterValid || (vm.error?.tidakDitemukan ?? false);
        return _KartuBingkai(
          child: _StateTengah(
            ikon: tidakAda ? Icons.search_off_outlined : Icons.cloud_off_outlined,
            judul: tidakAda ? 'Resep tidak ditemukan' : 'Data gagal dimuat',
            pesan: !_parameterValid
                ? 'Alamat halaman tidak lengkap. Buka lagi dari daftar resep.'
                : (vm.pesanError ?? 'Terjadi kesalahan saat memuat resep.'),
            aksiLabel: tidakAda ? 'Kembali ke daftar' : 'Coba lagi',
            onAksi: tidakAda ? _keDaftar : _muat,
          ),
        );

      case _Tahap.siap:
        final ResepObatModel r = _resep!;
        final int harga = r.hargaSatuan.round();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---- Kartu ringkasan (ikon di kiri, pastel)
            _GridKolom(
              minLebar: 220,
              maksKolom: 3,
              anak: [
                _KartuKpi(
                  label: 'Jumlah',
                  nilai: '${r.jumlah}',
                  ikon: Icons.numbers,
                  warna: AppColors.info,
                ),
                _KartuKpi(
                  label: 'Harga Satuan',
                  nilai: _rupiah(harga),
                  ikon: Icons.payments_outlined,
                  warna: AppColors.success,
                ),
                _KartuKpi(
                  label: 'Subtotal',
                  nilai: _rupiah(r.jumlah * harga),
                  ikon: Icons.calculate_outlined,
                  warna: AppColors.warning,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s6),

            // ---- Kartu informasi
            _KartuBingkai(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Informasi Resep', style: tema.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.s4),
                  _GridKolom(
                    minLebar: 320,
                    maksKolom: 2,
                    anak: [
                      _Info(
                        label: 'Obat',
                        nilai: _namaObat(r),
                        ikon: Icons.medication_outlined,
                      ),
                      _Info(
                        label: 'Pemeriksaan',
                        nilai: '#${r.pemeriksaanId}',
                        ikon: Icons.monitor_heart_outlined,
                      ),
                      _Info(
                        label: 'Dosis / Aturan Pakai',
                        nilai: r.dosis.isEmpty ? '-' : r.dosis,
                        ikon: Icons.schedule_outlined,
                      ),
                      _Info(
                        label: 'Kode Resep',
                        nilai: '#${r.pemeriksaanId}-${r.obatId}',
                        ikon: Icons.tag,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

// =============================================================================
// HEADER
// =============================================================================

/// Judul halaman (kiri) + tombol Ubah / Hapus (kanan). Di layar sempit
/// tombol turun ke bawah judul dan membentang penuh.
class _Header extends StatelessWidget {
  final ResepObatModel? resep;
  final bool sibuk;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _Header({
    required this.resep,
    required this.sibuk,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            resep == null ? 'Detail Resep Obat' : _namaObat(resep!),
            style: tema.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          resep == null
              ? 'Rincian obat yang diresepkan pada pemeriksaan.'
              : 'Resep pada pemeriksaan #${resep!.pemeriksaanId}.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    // Tombol hanya muncul bila data sudah ada.
    final bool adaAksi = resep != null;

    final Widget ubah = FilledButton.icon(
      onPressed: sibuk ? null : onUbah,
      icon: const Icon(Icons.edit_outlined, size: 20),
      label: const Text('Ubah'),
    );

    final Widget hapus = OutlinedButton.icon(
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
          : const Icon(Icons.delete_outline, size: 20),
      label: Text(sibuk ? 'Menghapus...' : 'Hapus'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < Breakpoints.md) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              judul,
              if (adaAksi) ...[
                const SizedBox(height: AppSpacing.s4),
                ubah,
                const SizedBox(height: AppSpacing.s2),
                hapus,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: judul),
            if (adaAksi) ...[
              const SizedBox(width: AppSpacing.s4),
              hapus,
              const SizedBox(width: AppSpacing.s3),
              ubah,
            ],
          ],
        );
      },
    );
  }
}

// =============================================================================
// KOMPONEN
// =============================================================================

/// Bingkai kartu putih bersih, sudut melengkung, border halus.
class _KartuBingkai extends StatelessWidget {
  final Widget child;

  const _KartuBingkai({required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: child,
    );
  }
}

/// Kartu KPI: kotak ikon pastel di kiri, label kecil di atas angka tebal.
class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color warna;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.14),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warna),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: tema.textTheme.bodySmall
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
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

/// Satu pasang label-nilai dengan ikon kecil. Teks bisa dipilih / disalin.
class _Info extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;

  const _Info({required this.label, required this.nilai, required this.ikon});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                SelectableText(nilai, style: tema.textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid responsif: jumlah kolom menyesuaikan lebar, selalu mengisi 100%.
class _GridKolom extends StatelessWidget {
  final List<Widget> anak;
  final double minLebar;
  final int maksKolom;

  const _GridKolom({
    required this.anak,
    required this.minLebar,
    required this.maksKolom,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const double jarak = AppSpacing.s4;

        int kolom = ((c.maxWidth + jarak) / (minLebar + jarak)).floor();
        if (kolom < 1) kolom = 1;
        if (kolom > maksKolom) kolom = maksKolom;

        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final w in anak) SizedBox(width: lebar, child: w),
          ],
        );
      },
    );
  }
}

/// Tampilan tengah untuk state error / tidak ditemukan.
class _StateTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String aksiLabel;
  final VoidCallback onAksi;

  const _StateTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.aksiLabel,
    required this.onAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              foregroundColor: tema.colorScheme.onPrimaryContainer,
              child: Icon(ikon, size: 30),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton(onPressed: onAksi, child: Text(aksiLabel)),
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader: bentuknya sama dengan layout asli (3 kartu + kartu info).
class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang({double? lebar, double tinggi = 14}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    Widget kartuKpi() {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  batang(lebar: 70, tinggi: 12),
                  const SizedBox(height: AppSpacing.s2),
                  batang(lebar: 110, tinggi: 20),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label: 'Memuat detail resep',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GridKolom(
            minLebar: 220,
            maksKolom: 3,
            anak: [kartuKpi(), kartuKpi(), kartuKpi()],
          ),
          const SizedBox(height: AppSpacing.s6),
          _KartuBingkai(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                batang(lebar: 150, tinggi: 18),
                const SizedBox(height: AppSpacing.s4),
                _GridKolom(
                  minLebar: 320,
                  maksKolom: 2,
                  anak: [
                    for (int i = 0; i < 4; i++) batang(tinggi: 40),
                  ],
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
// FUNGSI BANTU
// =============================================================================

/// ResepObatModel tidak punya nama obat, jadi dicari dari daftar obat yang
/// dimuat BidanReferensiViewModel. Bila belum ada: "Obat #id".
String _namaObat(ResepObatModel r) {
  return BidanReferensiViewModel.namaObatDari(r.obatId);
}

/// 1500000 -> "Rp 1.500.000"
String _rupiah(int nilai) {
  final String angka = nilai.toString();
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