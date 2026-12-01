import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/tagihan_view_model.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL
// =============================================================================
//
// View ini mengasumsikan StafTagihanViewModel (extends BaseViewModel) punya:
//
//   List<Map<String, dynamic>> daftar      // isi halaman yang sedang dibuka
//   int halamanSekarang                    // mulai dari 1
//   int halamanTerakhir
//   int total                              // total tagihan di server (semua halaman)
//
//   Future<bool> muat({
//     int halaman = 1,
//     String? cari,                        // nama pasien / no. antrian
//   })                                     // -> GET /staf/tagihan, pakai jalankan()
//
// Tagihan = kunjungan yang menunggu pembayaran. Tidak ada model tagihan,
// jadi tiap baris adalah JSON mentah (pola sama dengan staf/transaksi/create.dart).
// Kunci yang dibaca (semua opsional kecuali id; kosong -> "-"):
//
//   id (id kunjungan), no_antrian, nama_pasien, tanggal, total,
//   jumlah_item, rincian: [ { subtotal, jumlah, harga_satuan } ]
//
// Bila nama di VM / JSON Anda berbeda, ubah di bagian bertanda [SESUAIKAN]
// dan di _DataTagihan.dariMap.
// =============================================================================

/// Halaman daftar tagihan (peran Staf). Route: AppRoutes.stafTagihan.
///
/// Anatomi (CRUD_DESIGN.md): header, kartu KPI, pencarian, tabel full-width
/// (kartu daftar di layar sempit), footer paginasi. Read-only: aksi utama
/// per baris adalah "Bayar" yang membuka form transaksi.
class StafTagihanIndex extends StatelessWidget {
  const StafTagihanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StafTagihanViewModel>( // [SESUAIKAN]
      create: (_) => StafTagihanViewModel(),
      child: const _HalamanTagihan(),
    );
  }
}

// =============================================================================
// DATA TAMPILAN (JSON dibaca di satu tempat saja)
// =============================================================================

class _DataTagihan {
  final String id;
  final String noAntrian;
  final String pasien;
  final String tanggal;
  final int jumlahItem;
  final double total;

  const _DataTagihan({
    required this.id,
    required this.noAntrian,
    required this.pasien,
    required this.tanggal,
    required this.jumlahItem,
    required this.total,
  });

  factory _DataTagihan.dariMap(Map<String, dynamic> m) {
    int jumlahItem = 0;
    double total = _keDouble(m['total']);
    double jumlahan = 0;

    final dynamic mentah = m['rincian'];
    if (mentah is List) {
      jumlahItem = mentah.length;
      for (final item in mentah) {
        if (item is Map) {
          double sub = _keDouble(item['subtotal']);
          if (sub == 0) {
            sub = _keDouble(item['jumlah']) * _keDouble(item['harga_satuan']);
          }
          jumlahan += sub;
        }
      }
    }
    if (m['jumlah_item'] != null) {
      jumlahItem = _keDouble(m['jumlah_item']).toInt();
    }
    if (total == 0) {
      total = jumlahan;
    }

    return _DataTagihan(
      id: '${m['id']}',
      noAntrian: '${m['no_antrian'] ?? '-'}',
      pasien: '${m['nama_pasien'] ?? 'Pasien'}',
      tanggal: '${m['tanggal'] ?? ''}',
      jumlahItem: jumlahItem,
      total: total,
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanTagihan extends StatefulWidget {
  const _HalamanTagihan();

  @override
  State<_HalamanTagihan> createState() => _HalamanTagihanState();
}

class _HalamanTagihanState extends State<_HalamanTagihan> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _penundaCari;
  String _cari = '';

  bool get _adaFilter => _cari.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat(1);
      }
    });
  }

  @override
  void dispose() {
    _penundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat(int halaman) {
    return context.read<StafTagihanViewModel>().muat( // [SESUAIKAN]
          halaman: halaman,
          cari: _cari.isEmpty ? null : _cari,
        );
  }

  /// Pencarian ditunda 400 ms setelah berhenti mengetik (hemat request).
  void _saatCariBerubah(String teks) {
    _penundaCari?.cancel();
    _penundaCari = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) {
        return;
      }
      setState(() => _cari = teks.trim());
      _muat(1);
    });
  }

  void _resetFilter() {
    _penundaCari?.cancel();
    _kolomCari.clear();
    setState(() => _cari = '');
    _muat(1);
  }

  void _lihat(_DataTagihan d) {
    context.go(AppRoutes.toStafTagihanShow(d.id));
  }

  void _bayar(_DataTagihan d) {
    context.go(AppRoutes.toStafTransaksiCreate(kunjunganId: d.id));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StafTagihanViewModel>();

    final List<_DataTagihan> daftar = [];
    for (final m in vm.daftar) {
      daftar.add(_DataTagihan.dariMap(m));
    }

    return RefreshIndicator(
      onRefresh: () => _muat(1),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onRiwayat: () => context.go(AppRoutes.stafTransaksi)),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(
                daftar: daftar,
                total: vm.total,
                memuat: vm.sedangMemuat && daftar.isEmpty,
              ),
              const SizedBox(height: AppSpacing.s6),
              _BarFilter(
                kolomCari: _kolomCari,
                adaFilter: _adaFilter,
                onCari: _saatCariBerubah,
                onReset: _resetFilter,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuDaftar(
                vm: vm,
                daftar: daftar,
                adaFilter: _adaFilter,
                onLihat: _lihat,
                onBayar: _bayar,
                onCobaLagi: () => _muat(vm.halamanSekarang),
                onReset: _resetFilter,
                onRiwayat: () => context.go(AppRoutes.stafTransaksi),
                onHalaman: _muat,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ZONA 1: HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onRiwayat;

  const _Header({required this.onRiwayat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Tagihan Pasien', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kunjungan yang sudah selesai dan menunggu pembayaran di kasir.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = OutlinedButton.icon(
      onPressed: onRiwayat,
      icon: const Icon(Icons.receipt_long_outlined),
      label: const Text('Riwayat Transaksi'),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s4), tombol],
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
  }
}

// =============================================================================
// ZONA 2: KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final List<_DataTagihan> daftar;
  final int total;
  final bool memuat;

  const _BarisKpi({
    required this.daftar,
    required this.total,
    required this.memuat,
  });

  @override
  Widget build(BuildContext context) {
    // Total = seluruh data di server. Lainnya dihitung dari halaman yang
    // tampil (diberi label jelas agar tidak menyesatkan).
    double nilai = 0;
    double terbesar = 0;
    for (final d in daftar) {
      nilai += d.total;
      if (d.total > terbesar) {
        terbesar = d.total;
      }
    }

    String angka(String teks) => memuat ? '…' : teks;

    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Menunggu Pembayaran',
        nilai: angka('$total'),
        ikon: Icons.hourglass_empty_outlined,
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _KartuKpi(
        label: 'Tampil di Halaman Ini',
        nilai: angka('${daftar.length}'),
        ikon: Icons.list_alt_outlined,
        warna: const Color(0xFF059669), // emerald-600
      ),
      _KartuKpi(
        label: 'Nilai Tagihan (halaman ini)',
        nilai: angka(_rupiah(nilai)),
        ikon: Icons.payments_outlined,
        warna: const Color(0xFFD97706), // amber-600
      ),
      _KartuKpi(
        label: 'Terbesar (halaman ini)',
        nilai: angka(daftar.isEmpty ? '-' : _rupiah(terbesar)),
        ikon: Icons.trending_up,
        warna: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 360 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: k),
          ],
        );
      },
    );
  }
}

/// Kartu KPI: kotak ikon pastel di kiri, label + angka di kanan.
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
      container: true,
      label: '$label: $nilai',
      child: ExcludeSemantics(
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nilai,
                        style: tema.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


// =============================================================================
// ZONA 3: PENCARIAN
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController kolomCari;
  final bool adaFilter;
  final ValueChanged<String> onCari;
  final VoidCallback onReset;

  const _BarFilter({
    required this.kolomCari,
    required this.adaFilter,
    required this.onCari,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: kolomCari,
      onChanged: onCari,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau no. antrian...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kolomCari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: () {
                  kolomCari.clear();
                  onCari('');
                },
              ),
      ),
    );

    final Widget reset = TextButton.icon(
      onPressed: adaFilter ? onReset : null,
      icon: const Icon(Icons.filter_alt_off_outlined),
      label: const Text('Reset'),
    );

    if (context.isDesktop) {
      return Row(
        children: [
          Expanded(child: cari),
          const SizedBox(width: AppSpacing.s2),
          reset,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        cari,
        Align(alignment: Alignment.centerRight, child: reset),
      ],
    );
  }
}

// =============================================================================
// ZONA 4 & 5: KARTU DAFTAR (tabel / kartu) + FOOTER PAGINASI
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final StafTagihanViewModel vm;
  final List<_DataTagihan> daftar;
  final bool adaFilter;
  final ValueChanged<_DataTagihan> onLihat;
  final ValueChanged<_DataTagihan> onBayar;
  final VoidCallback onCobaLagi;
  final VoidCallback onReset;
  final VoidCallback onRiwayat;
  final ValueChanged<int> onHalaman;

  const _KartuDaftar({
    required this.vm,
    required this.daftar,
    required this.adaFilter,
    required this.onLihat,
    required this.onBayar,
    required this.onCobaLagi,
    required this.onReset,
    required this.onRiwayat,
    required this.onHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool desktop = context.isDesktop;

    Widget isi;
    if (vm.sedangMemuat && daftar.isEmpty) {
      isi = _Skeleton(desktop: desktop);
    } else if (vm.adaError && daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTekan: onCobaLagi,
      );
    } else if (daftar.isEmpty) {
      isi = adaFilter
          ? _KeadaanKosong(
              ikon: Icons.search_off_outlined,
              judul: 'Tidak ada hasil',
              pesan: 'Tidak ada tagihan yang cocok dengan pencarian.',
              label: 'Reset pencarian',
              ikonTombol: Icons.filter_alt_off_outlined,
              onTekan: onReset,
            )
          : _KeadaanKosong(
              ikon: Icons.task_alt_outlined,
              judul: 'Tidak ada tagihan',
              pesan: 'Semua kunjungan sudah dibayar. Tagihan baru muncul '
                  'setelah pemeriksaan pasien selesai.',
              label: 'Riwayat Transaksi',
              ikonTombol: Icons.receipt_long_outlined,
              onTekan: onRiwayat,
            );
    } else if (desktop) {
      isi = _Tabel(daftar: daftar, onLihat: onLihat, onBayar: onBayar);
    } else {
      isi = _DaftarKartu(daftar: daftar, onLihat: onLihat, onBayar: onBayar);
    }

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Umpan balik saat pindah halaman / cari (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: vm.sedangMemuat && daftar.isNotEmpty
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (daftar.isNotEmpty) ...[
            const Divider(),
            _Paginasi(vm: vm, onHalaman: onHalaman),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar lebar). Kolom memakai flex agar selalu penuh 100% lebar.
// -----------------------------------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<_DataTagihan> daftar;
  final ValueChanged<_DataTagihan> onLihat;
  final ValueChanged<_DataTagihan> onBayar;

  const _Tabel({
    required this.daftar,
    required this.onLihat,
    required this.onBayar,
  });

  static const double _lebarAksi = 190;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaHeader = tema.dataTableTheme.headingTextStyle;

    Widget sel(int flex, Widget anak) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s3),
            child: anak,
          ),
        );

    Widget header(String teks, {TextAlign rata = TextAlign.left}) =>
        Text(teks.toUpperCase(), style: gayaHeader, textAlign: rata);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              sel(4, header('Pasien')),
              sel(2, header('Antrian')),
              sel(3, header('Tanggal')),
              sel(2, header('Item')),
              sel(3, header('Total', rata: TextAlign.right)),
              sel(3, header('Status')),
              SizedBox(
                width: _lebarAksi,
                child: header('Aksi', rata: TextAlign.right),
              ),
            ],
          ),
        ),
        const Divider(),
        for (int i = 0; i < daftar.length; i++) ...[
          InkWell(
            onTap: () => onLihat(daftar[i]),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s3,
              ),
              child: Row(
                children: [
                  sel(
                    4,
                    Text(
                      daftar[i].pasien,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  sel(2, Text(daftar[i].noAntrian)),
                  sel(
                    3,
                    Text(daftar[i].tanggal.isEmpty
                        ? '-'
                        : _tanggal(daftar[i].tanggal)),
                  ),
                  sel(2, Text('${daftar[i].jumlahItem} item')),
                  sel(
                    3,
                    Text(
                      _rupiah(daftar[i].total),
                      textAlign: TextAlign.right,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  sel(
                    3,
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _BadgeBelumBayar(),
                    ),
                  ),
                  SizedBox(
                    width: _lebarAksi,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Lihat detail tagihan ${daftar[i].pasien}',
                          icon: const Icon(Icons.visibility_outlined),
                          onPressed: () => onLihat(daftar[i]),
                        ),
                        const SizedBox(width: AppSpacing.s1),
                        FilledButton.icon(
                          onPressed: () => onBayar(daftar[i]),
                          icon: const Icon(Icons.payments_outlined, size: 18),
                          label: const Text('Bayar'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// DAFTAR KARTU (layar sempit)
// -----------------------------------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<_DataTagihan> daftar;
  final ValueChanged<_DataTagihan> onLihat;
  final ValueChanged<_DataTagihan> onBayar;

  const _DaftarKartu({
    required this.daftar,
    required this.onLihat,
    required this.onBayar,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          InkWell(
            onTap: () => onLihat(daftar[i]),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          daftar[i].pasien,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                      const _BadgeBelumBayar(),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    'Antrian ${daftar[i].noAntrian}'
                    '${daftar[i].tanggal.isEmpty ? '' : ' · ${_tanggal(daftar[i].tanggal)}'}'
                    ' · ${daftar[i].jumlahItem} item',
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _rupiah(daftar[i].total),
                          style: tema.textTheme.titleMedium,
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => onBayar(daftar[i]),
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Bayar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// FOOTER PAGINASI
// -----------------------------------------------------------------------------

class _Paginasi extends StatelessWidget {
  final StafTagihanViewModel vm;
  final ValueChanged<int> onHalaman;

  const _Paginasi({required this.vm, required this.onHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;

    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: AppSpacing.s1,
        children: [
          Text(
            'Halaman $sekarang dari $terakhir · Total ${vm.total} data',
            style: tema.textTheme.bodySmall,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Tombol redup (disabled) di halaman batas.
              IconButton.outlined(
                tooltip: 'Halaman sebelumnya',
                icon: const Icon(Icons.chevron_left),
                onPressed: bisaMundur ? () => onHalaman(sekarang - 1) : null,
              ),
              const SizedBox(width: AppSpacing.s2),
              IconButton.outlined(
                tooltip: 'Halaman berikutnya',
                icon: const Icon(Icons.chevron_right),
                onPressed: bisaMaju ? () => onHalaman(sekarang + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// BADGE (status & metode): selalu ikon + teks, tidak hanya warna
// =============================================================================

class _Badge extends StatelessWidget {
  final String teks;
  final IconData ikon;
  final Color warna;

  const _Badge({required this.teks, required this.ikon, required this.warna});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: teks,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s2,
            vertical: AppSpacing.s1,
          ),
          decoration: BoxDecoration(
            color: warna.withValues(alpha: 0.12),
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
        ),
      ),
    );
  }
}


/// Semua tagihan berstatus sama; badge ikon + teks agar tidak hanya warna.
class _BadgeBelumBayar extends StatelessWidget {
  const _BadgeBelumBayar();

  @override
  Widget build(BuildContext context) {
    return const _Badge(
      teks: 'Belum dibayar',
      ikon: Icons.hourglass_empty_outlined,
      warna: AppColors.warning,
    );
  }
}

// =============================================================================
// KEADAAN KOSONG / ERROR
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String label;
  final IconData ikonTombol;
  final VoidCallback onTekan;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.label,
    required this.ikonTombol,
    required this.onTekan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  ikon,
                  size: 36,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTekan,
                icon: Icon(ikonTombol),
                label: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADER (mengikuti bentuk tabel / kartu agar tidak "loncat")
// =============================================================================

class _Skeleton extends StatefulWidget {
  final bool desktop;

  const _Skeleton({required this.desktop});

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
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

  Widget _batang({double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data tagihan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s4,
                    vertical: AppSpacing.s4,
                  ),
                  child: widget.desktop
                      ? Row(
                          children: [
                            Expanded(flex: 3, child: _batang(lebar: 120)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 80)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 70)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 3, child: _batang(lebar: 110)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 80)),
                            const SizedBox(width: AppSpacing.s3),
                            Expanded(flex: 2, child: _batang(lebar: 60)),
                            const SizedBox(width: AppSpacing.s3),
                            _batang(lebar: 100),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _batang(lebar: 160, tinggi: 16),
                            const SizedBox(height: AppSpacing.s2),
                            _batang(lebar: 220),
                            const SizedBox(height: AppSpacing.s2),
                            _batang(lebar: 100),
                          ],
                        ),
                ),
                if (i < 5) const Divider(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

/// Mengubah nilai apa pun (num / String / null) menjadi double.
double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double angka) {
  final String digit = angka.round().abs().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil.write(digit[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  return '${angka < 0 ? '-' : ''}Rp $hasil';
}

/// "2026-12-02" -> "02 Des 2026". Gagal diparse -> teks asli.
String _tanggal(String nilai) {
  final DateTime? w = DateTime.tryParse(nilai);
  if (w == null) {
    return nilai;
  }

  const List<String> bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  final String hari = w.day.toString().padLeft(2, '0');

  return '$hari ${bulan[w.month - 1]} ${w.year}';
}