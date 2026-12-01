import 'dart:async';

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
//   List<ResepObatModel> daftar
//   int halamanSekarang, halamanTerakhir, total
//   Future<bool> muat({String? pemeriksaanId, int halaman = 1, String? cari})
//        -> memanggil GET /bidan/resep?pemeriksaan_id=&page=&search=
//   Future<bool> hapus(ResepObatModel item)
//        -> memanggil DELETE /bidan/resep/detail?pemeriksaan_id=&obat_id=
//
// ResepObatModel (kolom tabel resep_obat)
//   int id, pemeriksaanId, obatId
//   String dosis
//   int jumlah
//   double hargaSatuan
//   String? namaObat      <- dikirim API lewat join obat (opsional; bila null
//                            ditampilkan "Obat #id")
// =============================================================================

/// Halaman daftar Resep Obat (Bidan).
///
/// Mengikuti CRUD_DESIGN.md: header, 4 kartu KPI, pencarian, tabel full-width,
/// footer paginasi, serta state loading / kosong / error.
/// Layar lebar (>= md) memakai tabel; layar sempit memakai daftar kartu.
class BidanResepIndex extends StatelessWidget {
  /// Opsional: bila diisi, daftar hanya menampilkan resep milik pemeriksaan ini.
  final String? pemeriksaanId;

  const BidanResepIndex({super.key, this.pemeriksaanId});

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
      child: _ResepIsi(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _ResepIsi extends StatefulWidget {
  final String? pemeriksaanId;

  const _ResepIsi({this.pemeriksaanId});

  @override
  State<_ResepIsi> createState() => _ResepIsiState();
}

class _ResepIsiState extends State<_ResepIsi> {
  final TextEditingController _cariCtrl = TextEditingController();
  Timer? _tundaCari;

  bool get _terfilter =>
      widget.pemeriksaanId != null && widget.pemeriksaanId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Muat setelah frame pertama agar notifyListeners aman.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BidanReferensiViewModel>().muatObat(); // untuk nama obat
      _muat();
    });
  }

  @override
  void didUpdateWidget(covariant _ResepIsi lama) {
    super.didUpdateWidget(lama);
    if (lama.pemeriksaanId != widget.pemeriksaanId) {
      _muat();
    }
  }

  @override
  void dispose() {
    _tundaCari?.cancel();
    _cariCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) async {
    if (!mounted) return;
    await context.read<BidanResepViewModel>().muat(
          pemeriksaanId: widget.pemeriksaanId,
          halaman: halaman,
          cari: _cariCtrl.text.trim(),
        );
  }

  /// Pencarian ditunda 400 ms agar tidak memanggil API di setiap ketukan.
  void _saatCariBerubah(String _) {
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () => _muat());
    setState(() {}); // untuk tombol hapus teks
  }

  void _tambah() {
    context.go(AppRoutes.toBidanResepCreate(pemeriksaanId: widget.pemeriksaanId));
  }

  void _lihat(ResepObatModel r) {
    context.go(AppRoutes.toBidanResepShow('${r.pemeriksaanId}', '${r.obatId}'));
  }

  void _ubah(ResepObatModel r) {
    context.go(AppRoutes.toBidanResepEdit('${r.pemeriksaanId}', '${r.obatId}'));
  }

  Future<void> _hapus(ResepObatModel r) async {
    final vm = context.read<BidanResepViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: _namaObat(r));
    if (!yakin || !mounted) return;

    final bool berhasil = await vm.hapus(r);
    if (!mounted) return;

    if (berhasil) {
      Notifier.sukses(context, 'Resep "${_namaObat(r)}" berhasil dihapus.');
      // Bila halaman jadi kosong, mundur satu halaman.
      final int halaman = (vm.daftar.isEmpty && vm.halamanSekarang > 1)
          ? vm.halamanSekarang - 1
          : vm.halamanSekarang;
      await _muat(halaman: halaman);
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

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // aturan full-width
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(onTambah: _tambah, terfilter: _terfilter, pemeriksaanId: widget.pemeriksaanId),
                const SizedBox(height: AppSpacing.s6),
                _BarisKpi(vm: vm),
                const SizedBox(height: AppSpacing.s6),
                _BarPencarian(
                  controller: _cariCtrl,
                  onChanged: _saatCariBerubah,
                  onBersihkan: () {
                    _cariCtrl.clear();
                    _muat();
                    setState(() {});
                  },
                ),
                const SizedBox(height: AppSpacing.s4),
                _KartuDaftar(
                  vm: vm,
                  onCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                  onTambah: _tambah,
                  onLihat: _lihat,
                  onUbah: _ubah,
                  onHapus: _hapus,
                  onPindahHalaman: (h) => _muat(halaman: h),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;
  final bool terfilter;
  final String? pemeriksaanId;

  const _Header({
    required this.onTambah,
    required this.terfilter,
    required this.pemeriksaanId,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Resep Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          terfilter
              ? 'Obat yang diresepkan pada pemeriksaan #$pemeriksaanId.'
              : 'Daftar obat yang diresepkan pada setiap pemeriksaan pasien.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        if (terfilter) ...[
          const SizedBox(height: AppSpacing.s2),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => context.go(AppRoutes.bidanResep),
            child: Chip(
              avatar: const Icon(Icons.filter_alt_outlined, size: 16),
              label: Text('Pemeriksaan #$pemeriksaanId'),
              deleteIcon: const Icon(Icons.close, size: 16),
              onDeleted: () => context.go(AppRoutes.bidanResep),
              deleteButtonTooltipMessage: 'Hapus filter',
            ),
          ),
        ],
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Tambah Resep'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < Breakpoints.md) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              judul,
              const SizedBox(height: AppSpacing.s4),
              SizedBox(width: double.infinity, child: tombol),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: judul),
            const SizedBox(width: AppSpacing.s4),
            tombol,
          ],
        );
      },
    );
  }
}

// =============================================================================
// KARTU KPI (ikon di kiri, warna pastel)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final BidanResepViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool muat = vm.sedangMemuat && vm.daftar.isEmpty;

    int totalUnit = 0;
    double totalNilai = 0;
    double tertinggi = 0;
    for (final r in vm.daftar) {
      totalUnit += r.jumlah;
      totalNilai += r.jumlah * r.hargaSatuan;
      if (r.hargaSatuan > tertinggi) tertinggi = r.hargaSatuan;
    }

    String nilai(String teks) => muat ? '…' : teks;

    final List<_DataKpi> kartu = [
      _DataKpi(
        label: 'Total Resep',
        nilai: nilai('${vm.total}'),
        ikon: Icons.receipt_long_outlined,
        latar: const Color(0xFFE0F2FE), // sky-100
        warnaIkon: const Color(0xFF0284C7), // sky-600
      ),
      _DataKpi(
        label: 'Unit Obat (halaman ini)',
        nilai: nilai('$totalUnit'),
        ikon: Icons.medication_outlined,
        latar: const Color(0xFFD1FAE5), // emerald-100
        warnaIkon: const Color(0xFF059669), // emerald-600
      ),
      _DataKpi(
        label: 'Nilai Resep (halaman ini)',
        nilai: nilai(_rupiah(totalNilai)),
        ikon: Icons.payments_outlined,
        latar: const Color(0xFFFEF3C7), // amber-100
        warnaIkon: const Color(0xFFD97706), // amber-600
      ),
      _DataKpi(
        label: 'Harga Satuan Tertinggi',
        nilai: nilai(vm.daftar.isEmpty ? '-' : _rupiah(tertinggi)),
        ikon: Icons.trending_up,
        latar: const Color(0xFFFCE7F3), // pink-100
        warnaIkon: const Color(0xFFDB2777), // pink-600
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= Breakpoints.lg
            ? 4
            : (c.maxWidth >= Breakpoints.sm ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: _KartuKpi(data: k)),
          ],
        );
      },
    );
  }
}

class _DataKpi {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;

  const _DataKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '${data.label}: ${data.nilai}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: data.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warnaIkon),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.nilai,
                      style: tema.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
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
// PENCARIAN
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onBersihkan;

  const _BarPencarian({
    required this.controller,
    required this.onChanged,
    required this.onBersihkan,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama obat atau dosis...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Bersihkan pencarian',
                icon: const Icon(Icons.close),
                onPressed: onBersihkan,
              ),
      ),
    );
  }
}

// =============================================================================
// KARTU DAFTAR (tabel / kartu, state, footer)
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final BidanResepViewModel vm;
  final VoidCallback onCobaLagi;
  final VoidCallback onTambah;
  final void Function(ResepObatModel) onLihat;
  final void Function(ResepObatModel) onUbah;
  final void Function(ResepObatModel) onHapus;
  final void Function(int) onPindahHalaman;

  const _KartuDaftar({
    required this.vm,
    required this.onCobaLagi,
    required this.onTambah,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.onPindahHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const _Skeleton();
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _StateTengah(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        aksiLabel: 'Coba Lagi',
        onAksi: onCobaLagi,
      );
    } else if (vm.daftar.isEmpty) {
      isi = _StateTengah(
        ikon: Icons.receipt_long_outlined,
        judul: 'Belum ada resep',
        pesan: 'Resep obat yang Anda tambahkan akan tampil di sini.',
        aksiLabel: 'Tambah Resep',
        onAksi: onTambah,
      );
    } else {
      isi = LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= Breakpoints.md) {
            return _Tabel(
              data: vm.daftar,
              onLihat: onLihat,
              onUbah: onUbah,
              onHapus: onHapus,
            );
          }
          return _DaftarKartu(
            data: vm.daftar,
            onLihat: onLihat,
            onUbah: onUbah,
            onHapus: onHapus,
          );
        },
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator tipis saat memuat ulang (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (vm.daftar.isNotEmpty) ...[
            const Divider(height: 1),
            _Footer(vm: vm, onPindahHalaman: onPindahHalaman),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// TABEL (layar lebar)
// =============================================================================

class _Tabel extends StatelessWidget {
  final List<ResepObatModel> data;
  final void Function(ResepObatModel) onLihat;
  final void Function(ResepObatModel) onUbah;
  final void Function(ResepObatModel) onHapus;

  const _Tabel({
    required this.data,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  // Lebar kolom proporsional (flex) agar tabel selalu mengisi 100%.
  static const int _fObat = 28;
  static const int _fPemeriksaan = 14;
  static const int _fDosis = 18;
  static const int _fJumlah = 10;
  static const int _fHarga = 16;
  static const int _fSubtotal = 16;
  static const double _lebarAksi = 144;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? kepala = tema.dataTableTheme.headingTextStyle;

    Widget sel(int flex, Widget child, {Alignment rata = Alignment.centerLeft}) {
      return Expanded(
        flex: flex,
        child: Align(alignment: rata, child: child),
      );
    }

    return Semantics(
      container: true,
      label: 'Tabel resep obat',
      child: Column(
        children: [
          // ---- Kepala tabel
          Container(
            color: tema.colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                sel(_fObat, Text('OBAT', style: kepala)),
                sel(_fPemeriksaan, Text('PEMERIKSAAN', style: kepala)),
                sel(_fDosis, Text('DOSIS', style: kepala)),
                sel(_fJumlah, Text('JUMLAH', style: kepala), rata: Alignment.centerRight),
                sel(_fHarga, Text('HARGA SATUAN', style: kepala), rata: Alignment.centerRight),
                sel(_fSubtotal, Text('SUBTOTAL', style: kepala), rata: Alignment.centerRight),
                SizedBox(
                  width: _lebarAksi,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('AKSI', style: kepala),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // ---- Baris data
          for (int i = 0; i < data.length; i++) ...[
            InkWell(
              onTap: () => onLihat(data[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s2,
                ),
                child: Row(
                  children: [
                    sel(
                      _fObat,
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: tema.colorScheme.primaryContainer,
                            foregroundColor: tema.colorScheme.onPrimaryContainer,
                            child: const Icon(Icons.medication_outlined, size: 18),
                          ),
                          const SizedBox(width: AppSpacing.s3),
                          Flexible(
                            child: Text(
                              _namaObat(data[i]),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: tema.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    sel(
                      _fPemeriksaan,
                      _Lencana(
                        teks: '#${data[i].pemeriksaanId}',
                        latar: const Color(0xFFE0F2FE),
                        warna: const Color(0xFF0369A1),
                      ),
                    ),
                    sel(
                      _fDosis,
                      Text(
                        data[i].dosis.isEmpty ? '-' : data[i].dosis,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                    sel(
                      _fJumlah,
                      Text('${data[i].jumlah}', style: tema.textTheme.bodyMedium),
                      rata: Alignment.centerRight,
                    ),
                    sel(
                      _fHarga,
                      Text(_rupiah(data[i].hargaSatuan), style: tema.textTheme.bodyMedium),
                      rata: Alignment.centerRight,
                    ),
                    sel(
                      _fSubtotal,
                      Text(
                        _rupiah(data[i].jumlah * data[i].hargaSatuan),
                        style: tema.textTheme.titleSmall,
                      ),
                      rata: Alignment.centerRight,
                    ),
                    SizedBox(
                      width: _lebarAksi,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _AksiBaris(
                          onLihat: () => onLihat(data[i]),
                          onUbah: () => onUbah(data[i]),
                          onHapus: () => onHapus(data[i]),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (i < data.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// DAFTAR KARTU (layar sempit)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<ResepObatModel> data;
  final void Function(ResepObatModel) onLihat;
  final void Function(ResepObatModel) onUbah;
  final void Function(ResepObatModel) onHapus;

  const _DaftarKartu({
    required this.data,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget baris(String label, String nilai) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s1),
        child: Row(
          children: [
            Expanded(child: Text(label, style: tema.textTheme.bodySmall)),
            Text(nilai, style: tema.textTheme.bodyMedium),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < data.length; i++) ...[
          InkWell(
            onTap: () => onLihat(data[i]),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _namaObat(data[i]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                      _Lencana(
                        teks: '#${data[i].pemeriksaanId}',
                        latar: const Color(0xFFE0F2FE),
                        warna: const Color(0xFF0369A1),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  baris('Dosis', data[i].dosis.isEmpty ? '-' : data[i].dosis),
                  baris('Jumlah', '${data[i].jumlah}'),
                  baris('Harga satuan', _rupiah(data[i].hargaSatuan)),
                  baris('Subtotal', _rupiah(data[i].jumlah * data[i].hargaSatuan)),
                  const SizedBox(height: AppSpacing.s2),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _AksiBaris(
                      onLihat: () => onLihat(data[i]),
                      onUbah: () => onUbah(data[i]),
                      onHapus: () => onHapus(data[i]),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < data.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Ikon mata, pensil, dan titik tiga (hapus). Area sentuh minimal 48 dp.
class _AksiBaris extends StatelessWidget {
  final VoidCallback onLihat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _AksiBaris({
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: onLihat,
        ),
        IconButton(
          tooltip: 'Ubah',
          icon: const Icon(Icons.edit_outlined),
          onPressed: onUbah,
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya',
          icon: const Icon(Icons.more_vert),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
          onSelected: (nilai) {
            if (nilai == 'hapus') onHapus();
          },
          itemBuilder: (_) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                  SizedBox(width: AppSpacing.s2),
                  Text('Hapus', style: TextStyle(color: AppColors.danger)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Badge berbentuk kapsul.
class _Lencana extends StatelessWidget {
  final String teks;
  final Color latar;
  final Color warna;

  const _Lencana({required this.teks, required this.latar, required this.warna});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3, vertical: 4),
      decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(999)),
      child: Text(
        teks,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warna),
      ),
    );
  }
}

/// Footer: info jumlah data (kiri) + tombol panah paginasi (kanan).
class _Footer extends StatelessWidget {
  final BidanResepViewModel vm;
  final void Function(int) onPindahHalaman;

  const _Footer({required this.vm, required this.onPindahHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool awal = vm.halamanSekarang <= 1;
    final bool akhir = vm.halamanSekarang >= vm.halamanTerakhir;
    final bool sibuk = vm.sedangMemuat;

    final Widget info = Text(
      'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data',
      style: tema.textTheme.bodySmall,
    );

    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: (awal || sibuk) ? null : () => onPindahHalaman(vm.halamanSekarang - 1),
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: (akhir || sibuk) ? null : () => onPindahHalaman(vm.halamanSekarang + 1),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: AppSpacing.s2,
        children: [info, tombol],
      ),
    );
  }
}

/// Tampilan tengah untuk state kosong / error.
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
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.s12,
        horizontal: AppSpacing.s4,
      ),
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

/// Skeleton loader berbentuk baris tabel, selebar 100%.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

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

    return Semantics(
      label: 'Memuat data',
      child: Column(
        children: [
          for (int i = 0; i < 5; i++) ...[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(flex: 3, child: batang()),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(flex: 2, child: batang()),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(flex: 2, child: batang()),
                ],
              ),
            ),
            if (i < 4) const Divider(height: 1),
          ],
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