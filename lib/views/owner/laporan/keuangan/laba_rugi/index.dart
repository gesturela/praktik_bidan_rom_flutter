import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app_theme.dart';
import '../../../../../routes/app_routes.dart';
import '../../../../partials/charts.dart';

// =============================================================================
// LAPORAN LABA RUGI (Owner)
// =============================================================================
//
// View ini "bodoh": hanya menampilkan data yang diberikan view model.
// Pola parameternya sama dengan OwnerLaporanRingkasanIndex.
//
// Pemasangan di app_router.dart:
//
//   GoRoute(
//     path: AppRoutes.ownerLaporanKeuanganLabaRugi,
//     builder: (context, state) => ChangeNotifierProvider(
//       create: (_) => LabaRugiViewModel()..muat(),
//       child: Consumer<LabaRugiViewModel>(
//         builder: (_, vm, __) => OwnerLaporanKeuanganLabaRugiIndex(
//           data: vm.data,                      // Map<String, dynamic>?
//           sedangMemuat: vm.sedangMemuat,
//           pesanError: vm.pesanError,
//           onCobaLagi: vm.muat,
//           onUbahPeriode: (dari, sampai) => vm.muat(dari: dari, sampai: sampai),
//         ),
//       ),
//     ),
//   ),
//
// Bentuk [data] yang dibaca (semua kunci opsional, yang kosong dihitung/diabaikan):
//
//   {
//     "periode": {"dari": "2026-11-01", "sampai": "2026-11-30"},
//     "pendapatan_layanan": 4500000,
//     "pendapatan_obat": 1200000,
//     "total_pendapatan": 5700000,      // bila kosong = layanan + obat
//     "pengeluaran_pembelian": 2000000,
//     "laba_rugi": 3700000,             // bila kosong = pendapatan - pengeluaran
//     "rincian": [                      // satu baris per hari/bulan
//       {"periode": "Nov 2026", "pendapatan": 5700000,
//        "pengeluaran": 2000000, "laba": 3700000}
//     ]
//   }
//
// Tanggal pada [onUbahPeriode] berformat 'yyyy-MM-dd' (siap jadi query API).
// =============================================================================

class OwnerLaporanKeuanganLabaRugiIndex extends StatefulWidget {
  /// Data dari view model (null = belum ada / belum termuat).
  final Map<String, dynamic>? data;

  /// true selama view model mengambil data.
  final bool sedangMemuat;

  /// Pesan error terakhir dari view model (null = tidak ada error).
  final String? pesanError;

  /// Dipanggil saat pengguna menekan "Coba Lagi".
  final VoidCallback? onCobaLagi;

  /// Dipanggil saat pengguna mengganti periode. Format: 'yyyy-MM-dd'.
  final void Function(String dari, String sampai)? onUbahPeriode;

  const OwnerLaporanKeuanganLabaRugiIndex({
    super.key,
    this.data,
    this.sedangMemuat = false,
    this.pesanError,
    this.onCobaLagi,
    this.onUbahPeriode,
  });

  @override
  State<OwnerLaporanKeuanganLabaRugiIndex> createState() =>
      _OwnerLaporanKeuanganLabaRugiIndexState();
}

enum _Preset { bulanIni, bulanLalu, tigaBulan, tahunIni, kustom }

class _OwnerLaporanKeuanganLabaRugiIndexState
    extends State<OwnerLaporanKeuanganLabaRugiIndex> {
  _Preset? _preset; // null = periode bawaan dari server

  // ---------------------------------------------------------------------------
  // PERIODE
  // ---------------------------------------------------------------------------

  Future<void> _pilihPreset(_Preset preset) async {
    if (widget.onUbahPeriode == null) {
      return;
    }

    final DateTime sekarang = DateTime.now();
    DateTime dari;
    DateTime sampai;

    switch (preset) {
      case _Preset.bulanIni:
        dari = DateTime(sekarang.year, sekarang.month, 1);
        sampai = DateTime(sekarang.year, sekarang.month + 1, 0);
        break;
      case _Preset.bulanLalu:
        dari = DateTime(sekarang.year, sekarang.month - 1, 1);
        sampai = DateTime(sekarang.year, sekarang.month, 0);
        break;
      case _Preset.tigaBulan:
        dari = DateTime(sekarang.year, sekarang.month - 2, 1);
        sampai = DateTime(sekarang.year, sekarang.month + 1, 0);
        break;
      case _Preset.tahunIni:
        dari = DateTime(sekarang.year, 1, 1);
        sampai = DateTime(sekarang.year, 12, 31);
        break;
      case _Preset.kustom:
        final DateTimeRange? hasil = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime(sekarang.year + 1, 12, 31),
          helpText: 'Pilih periode laporan',
          saveText: 'Terapkan',
        );
        if (hasil == null) {
          return; // dibatalkan: pilihan sebelumnya tidak berubah
        }
        dari = hasil.start;
        sampai = hasil.end;
        break;
    }

    setState(() => _preset = preset);
    widget.onUbahPeriode!(_iso(dari), _iso(sampai));
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final _LabaRugi? d =
        widget.data == null ? null : _LabaRugi.dariMap(widget.data!);

    final bool errorTanpaData = widget.pesanError != null && d == null;
    final bool memuatAwal = widget.sedangMemuat && d == null;

    Widget isi;
    if (memuatAwal) {
      isi = const _Kerangka();
    } else if (errorTanpaData) {
      isi = _StatusKosong(
        ikon: Icons.error_outline,
        warna: AppColors.danger,
        judul: 'Laporan gagal dimuat',
        pesan: widget.pesanError!,
        aksi: widget.onCobaLagi == null
            ? null
            : FilledButton.icon(
                onPressed: widget.onCobaLagi,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
      );
    } else if (d == null || d.kosong) {
      isi = const _StatusKosong(
        ikon: Icons.balance_outlined,
        warna: AppColors.info,
        judul: 'Belum ada data laba rugi',
        pesan: 'Tidak ada transaksi atau pembelian obat pada periode ini. '
            'Coba pilih periode lain.',
      );
    } else {
      isi = _Isi(d: d);
    }

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Header(),
            const SizedBox(height: AppSpacing.s4),

            // Status sistem: bar tipis saat memuat ulang (data lama tetap tampil).
            if (widget.sedangMemuat && d != null) ...[
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
                child: LinearProgressIndicator(minHeight: 3),
              ),
              const SizedBox(height: AppSpacing.s3),
            ],

            // Error saat data lama masih ada: tampil sebagai banner.
            if (widget.pesanError != null && d != null) ...[
              _BannerError(
                pesan: widget.pesanError!,
                onCobaLagi: widget.onCobaLagi,
              ),
              const SizedBox(height: AppSpacing.s3),
            ],

            _BarFilter(
              terpilih: _preset,
              periode: d == null ? null : d.labelPeriode,
              sibuk: widget.sedangMemuat,
              aktif: widget.onUbahPeriode != null,
              onPilih: _pilihPreset,
            ),
            const SizedBox(height: AppSpacing.s4),
            isi,
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Laporan Laba Rugi', style: tema.textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Selisih pendapatan dan pengeluaran pembelian obat pada periode terpilih.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: () => context.go(AppRoutes.ownerLaporanEkspor),
      icon: const Icon(Icons.download_outlined, size: 18),
      label: const Text('Ekspor Laporan'),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s3), tombol],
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
// BAR FILTER PERIODE
// =============================================================================

class _BarFilter extends StatelessWidget {
  final _Preset? terpilih;
  final String? periode;
  final bool sibuk;
  final bool aktif;
  final Future<void> Function(_Preset) onPilih;

  const _BarFilter({
    required this.terpilih,
    required this.periode,
    required this.sibuk,
    required this.aktif,
    required this.onPilih,
  });

  static const Map<_Preset, String> _nama = {
    _Preset.bulanIni: 'Bulan Ini',
    _Preset.bulanLalu: 'Bulan Lalu',
    _Preset.tigaBulan: '3 Bulan Terakhir',
    _Preset.tahunIni: 'Tahun Ini',
    _Preset.kustom: 'Pilih Tanggal',
  };

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final ColorScheme skema = tema.colorScheme;
    final bool bisa = aktif && !sibuk;

    final List<Widget> chip = [];
    for (final _Preset p in _Preset.values) {
      chip.add(
        ChoiceChip(
          avatar: p == _Preset.kustom
              ? const Icon(Icons.date_range_outlined, size: 16)
              : null,
          label: Text(_nama[p]!),
          selected: terpilih == p,
          showCheckmark: false,
          onSelected: bisa ? (_) => onPilih(p) : null,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: skema.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: skema.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: chip,
          ),
          if (periode != null) ...[
            const SizedBox(height: AppSpacing.s3),
            Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    size: 14, color: skema.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    'Periode: $periode',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// ISI UTAMA (KPI + GRAFIK + TABEL)
// =============================================================================

class _Isi extends StatelessWidget {
  final _LabaRugi d;
  const _Isi({required this.d});

  @override
  Widget build(BuildContext context) {
    final bool untung = d.laba >= 0;

    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Pendapatan',
        nilai: _rupiah(d.totalPendapatan),
        ikon: Icons.trending_up,
        nada: _Nada.sky,
      ),
      _KartuKpi(
        label: 'Pengeluaran Pembelian',
        nilai: _rupiah(d.pengeluaran),
        ikon: Icons.shopping_cart_outlined,
        nada: _Nada.amber,
      ),
      _KartuKpi(
        label: untung ? 'Laba Bersih' : 'Rugi Bersih',
        nilai: _rupiah(d.laba),
        ikon: untung ? Icons.savings_outlined : Icons.trending_down,
        nada: untung ? _Nada.emerald : _Nada.red,
        keterangan: d.laba == 0 ? 'Impas' : (untung ? 'Untung' : 'Rugi'),
      ),
      _KartuKpi(
        label: 'Margin Laba',
        nilai: '${_desimal(d.margin)}%',
        ikon: Icons.percent,
        nada: _Nada.pink,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GridKpi(kartu: kartu),
        const SizedBox(height: AppSpacing.s4),
        _BarisGrafik(d: d),
        _TabelRincian(d: d),
      ],
    );
  }
}

// =============================================================================
// KARTU KPI (ikon pastel di kiri, sesuai CRUD_DESIGN.md)
// =============================================================================

class _Nada {
  final Color terang; // latar pada tema terang
  final Color ikon;
  const _Nada(this.terang, this.ikon);

  static const sky = _Nada(Color(0xFFE0F2FE), Color(0xFF0284C7));
  static const emerald = _Nada(Color(0xFFD1FAE5), Color(0xFF059669));
  static const amber = _Nada(Color(0xFFFEF3C7), Color(0xFFD97706));
  static const pink = _Nada(Color(0xFFFCE7F3), Color(0xFFDB2777));
  static const red = _Nada(Color(0xFFFEE2E2), Color(0xFFDC2626));
}

/// Menyusun kartu KPI menjadi grid responsif (1 - 4 kolom), selalu 100% lebar.
class _GridKpi extends StatelessWidget {
  final List<Widget> kartu;
  const _GridKpi({required this.kartu});

  @override
  Widget build(BuildContext context) {
    final int kolom = context.gridColumns;
    const double jarak = AppSpacing.s4;

    return LayoutBuilder(
      builder: (context, batas) {
        final double lebar = (batas.maxWidth - jarak * (kolom - 1)) / kolom;
        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final Widget k in kartu) SizedBox(width: lebar, child: k),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Nada nada;
  final String? keterangan;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.nada,
    this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final ColorScheme skema = tema.colorScheme;
    final bool gelap = tema.brightness == Brightness.dark;

    return Semantics(
      container: true,
      label: '$label: $nilai${keterangan == null ? '' : ', $keterangan'}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s4),
          decoration: BoxDecoration(
            color: skema.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: skema.outlineVariant),
            boxShadow: AppShadows.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: gelap ? nada.ikon.withValues(alpha: 0.2) : nada.terang,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: nada.ikon),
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
                        style: tema.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (keterangan != null)
                      Text(
                        keterangan!,
                        style: tema.textTheme.labelSmall
                            ?.copyWith(color: nada.ikon),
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
// GRAFIK (2 kolom sejajar di layar lebar, 1 kolom di layar sempit)
// =============================================================================

class _BarisGrafik extends StatelessWidget {
  final _LabaRugi d;
  const _BarisGrafik({required this.d});

  @override
  Widget build(BuildContext context) {
    final List<Widget> grafik = [];

    // Tren pendapatan. (LineChartCard mulai dari 0, jadi laba negatif tidak
    // digambar di sini; angka laba/rugi lengkap ada di tabel.)
    if (d.rincian.isNotEmpty) {
      grafik.add(
        LineChartCard(
          judul: 'Tren Pendapatan',
          labels: [for (final _Baris b in d.rincian) b.periode],
          nilai: [for (final _Baris b in d.rincian) b.pendapatan],
        ),
      );
    }

    grafik.add(
      PieChartCard(
        judul: 'Komposisi Pendapatan',
        data: [
          PieItem('Layanan', d.pendapatanLayanan),
          PieItem('Obat', d.pendapatanObat),
        ],
      ),
    );

    Widget isi;
    if (context.isDesktop && grafik.length > 1) {
      isi = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < grafik.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s4),
            Expanded(child: grafik[i]),
          ],
        ],
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < grafik.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s4),
            grafik[i],
          ],
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s4),
      child: isi,
    );
  }
}

// =============================================================================
// TABEL RINCIAN (full width, kolom angka rata kanan, baris total di bawah)
// =============================================================================

class _TabelRincian extends StatelessWidget {
  final _LabaRugi d;
  const _TabelRincian({required this.d});

  static const double _lebarMinimum = 640;

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final ColorScheme skema = tema.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: skema.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: skema.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Text(
              'Rincian per Periode',
              style: tema.textTheme.titleMedium,
            ),
          ),
          Divider(color: skema.outlineVariant),
          if (d.rincian.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.s8),
              child: Center(child: Text('Belum ada rincian per periode.')),
            )
          else
            LayoutBuilder(
              builder: (context, batas) {
                final double lebar = batas.maxWidth < _lebarMinimum
                    ? _lebarMinimum
                    : batas.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: lebar,
                    child: Column(
                      children: [
                        const _BarisTabel(
                          teks: [
                            'PERIODE',
                            'PENDAPATAN',
                            'PENGELUARAN',
                            'LABA / RUGI',
                            'MARGIN',
                          ],
                          kepala: true,
                        ),
                        for (final _Baris b in d.rincian)
                          _BarisTabel(
                            teks: [
                              b.periode,
                              _rupiah(b.pendapatan),
                              _rupiah(b.pengeluaran),
                              _rupiah(b.laba),
                              '${_desimal(b.margin)}%',
                            ],
                            laba: b.laba,
                          ),
                        _BarisTabel(
                          teks: [
                            'TOTAL',
                            _rupiah(d.totalPendapatan),
                            _rupiah(d.pengeluaran),
                            _rupiah(d.laba),
                            '${_desimal(d.margin)}%',
                          ],
                          laba: d.laba,
                          total: true,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          Divider(color: skema.outlineVariant),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Text(
              d.rincian.isEmpty
                  ? 'Laba = Total Pendapatan − Pengeluaran Pembelian'
                  : '${d.rincian.length} periode  •  '
                      'Laba = Total Pendapatan − Pengeluaran Pembelian',
              style: tema.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris tabel. [teks] berisi 5 sel: periode, pendapatan, pengeluaran,
/// laba/rugi, margin. Sel laba/rugi diberi ikon + warna (bukan warna saja,
/// supaya tetap terbaca oleh pengguna buta warna).
class _BarisTabel extends StatelessWidget {
  final List<String> teks;
  final bool kepala;
  final bool total;
  final double? laba;

  const _BarisTabel({
    required this.teks,
    this.kepala = false,
    this.total = false,
    this.laba,
  });

  static const List<int> _flex = [3, 2, 2, 2, 1];

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final ColorScheme skema = tema.colorScheme;

    final TextStyle? gaya = kepala
        ? tema.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)
        : tema.textTheme.bodyMedium?.copyWith(
            fontWeight: total ? FontWeight.w700 : FontWeight.w400,
          );

    final List<Widget> sel = [];
    for (int i = 0; i < teks.length; i++) {
      Widget isi = Text(
        teks[i],
        style: gaya,
        textAlign: i == 0 ? TextAlign.left : TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );

      // Sel laba/rugi: tambahkan ikon + warna.
      if (i == 3 && !kepala && laba != null) {
        final bool untung = laba! > 0;
        final bool impas = laba! == 0;
        final Color warna = impas
            ? skema.onSurfaceVariant
            : (untung ? AppColors.success : AppColors.danger);
        isi = Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(
              impas
                  ? Icons.remove
                  : (untung ? Icons.arrow_upward : Icons.arrow_downward),
              size: 14,
              color: warna,
            ),
            const SizedBox(width: AppSpacing.s1),
            Flexible(
              child: Text(
                teks[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: gaya?.copyWith(
                  color: warna,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      }

      sel.add(Expanded(flex: _flex[i], child: isi));
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: kepala
            ? skema.surfaceContainerLow
            : (total ? skema.surfaceContainer : null),
        border: Border(bottom: BorderSide(color: skema.outlineVariant)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < sel.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s4),
            sel[i],
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: KOSONG / ERROR / BANNER / LOADING
// =============================================================================

class _StatusKosong extends StatelessWidget {
  final IconData ikon;
  final Color warna;
  final String judul;
  final String pesan;
  final Widget? aksi;

  const _StatusKosong({
    required this.ikon,
    required this.warna,
    required this.judul,
    required this.pesan,
    this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    final ColorScheme skema = tema.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: skema.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: skema.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: warna.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(ikon, size: 32, color: warna),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(judul,
              style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.s2),
          Text(pesan,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: skema.onSurfaceVariant),
              textAlign: TextAlign.center),
          if (aksi != null) ...[
            const SizedBox(height: AppSpacing.s4),
            aksi!,
          ],
        ],
      ),
    );
  }
}

class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback? onCobaLagi;

  const _BannerError({required this.pesan, this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan, style: tema.textTheme.bodyMedium)),
          if (onCobaLagi != null)
            TextButton(onPressed: onCobaLagi, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}

/// Skeleton loader: bentuknya meniru grid KPI + grafik + tabel (100% lebar).
class _Kerangka extends StatefulWidget {
  const _Kerangka();

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _kotak(double tinggi) {
    final ColorScheme skema = Theme.of(context).colorScheme;
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: skema.surfaceContainerHighest,
        borderRadius: AppRadius.xlAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int kolom = context.gridColumns;
    const double jarak = AppSpacing.s4;

    return Semantics(
      label: 'Memuat laporan laba rugi',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, batas) {
                final double lebar =
                    (batas.maxWidth - jarak * (kolom - 1)) / kolom;
                return Wrap(
                  spacing: jarak,
                  runSpacing: jarak,
                  children: [
                    for (int i = 0; i < 4; i++)
                      SizedBox(width: lebar, child: _kotak(88)),
                  ],
                );
              },
            ),
            const SizedBox(height: jarak),
            context.isDesktop
                ? Row(
                    children: [
                      Expanded(child: _kotak(300)),
                      const SizedBox(width: jarak),
                      Expanded(child: _kotak(300)),
                    ],
                  )
                : _kotak(300),
            const SizedBox(height: jarak),
            _kotak(280),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// MODEL DATA INTERNAL (membaca Map dari view model dengan aman)
// =============================================================================

class _Baris {
  final String periode;
  final double pendapatan;
  final double pengeluaran;
  final double laba;

  const _Baris({
    required this.periode,
    required this.pendapatan,
    required this.pengeluaran,
    required this.laba,
  });

  double get margin => pendapatan == 0 ? 0 : laba / pendapatan * 100;
}

class _LabaRugi {
  final double pendapatanLayanan;
  final double pendapatanObat;
  final double totalPendapatan;
  final double pengeluaran;
  final double laba;
  final DateTime? dari;
  final DateTime? sampai;
  final List<_Baris> rincian;

  const _LabaRugi({
    required this.pendapatanLayanan,
    required this.pendapatanObat,
    required this.totalPendapatan,
    required this.pengeluaran,
    required this.laba,
    required this.dari,
    required this.sampai,
    required this.rincian,
  });

  double get margin => totalPendapatan == 0 ? 0 : laba / totalPendapatan * 100;

  bool get kosong =>
      totalPendapatan == 0 && pengeluaran == 0 && rincian.isEmpty;

  String? get labelPeriode {
    if (dari == null || sampai == null) {
      return null;
    }
    return '${_tanggal(dari!)} – ${_tanggal(sampai!)}';
  }

  factory _LabaRugi.dariMap(Map<String, dynamic> m) {
    final double layanan = _angka(m['pendapatan_layanan']);
    final double obat = _angka(m['pendapatan_obat']);
    final double total = m['total_pendapatan'] != null
        ? _angka(m['total_pendapatan'])
        : layanan + obat;
    final double keluar =
        _angka(m['pengeluaran_pembelian'] ?? m['total_pengeluaran']);
    final double laba =
        m['laba_rugi'] != null ? _angka(m['laba_rugi']) : total - keluar;

    // Periode bisa di dalam 'periode' atau langsung di root.
    Map<String, dynamic> info = m;
    if (m['periode'] is Map) {
      info = Map<String, dynamic>.from(m['periode'] as Map);
    }

    final List<_Baris> rincian = [];
    final dynamic mentah = m['rincian'];
    if (mentah is List) {
      for (final dynamic item in mentah) {
        if (item is! Map) {
          continue;
        }
        final double p = _angka(item['pendapatan']);
        final double k = _angka(item['pengeluaran']);
        rincian.add(
          _Baris(
            periode: (item['periode'] ?? item['label'] ?? '-').toString(),
            pendapatan: p,
            pengeluaran: k,
            laba: item['laba'] != null ? _angka(item['laba']) : p - k,
          ),
        );
      }
    }

    return _LabaRugi(
      pendapatanLayanan: layanan,
      pendapatanObat: obat,
      totalPendapatan: total,
      pengeluaran: keluar,
      laba: laba,
      dari: DateTime.tryParse((info['dari'] ?? '').toString()),
      sampai: DateTime.tryParse((info['sampai'] ?? '').toString()),
      rincian: rincian,
    );
  }
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

/// int / double / String / null -> double.
double _angka(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// 1250000 -> "Rp 1.250.000"  |  -50000 -> "-Rp 50.000"
String _rupiah(double nilai) {
  final String digit = nilai.abs().round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < digit.length; i++) {
    if (i > 0 && (digit.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(digit[i]);
  }
  return '${nilai < 0 ? '-' : ''}Rp $hasil';
}

/// 12.0 -> "12" | 12.34 -> "12,3"
String _desimal(double nilai) {
  if (nilai == nilai.roundToDouble()) {
    return nilai.toStringAsFixed(0);
  }
  return nilai.toStringAsFixed(1).replaceAll('.', ',');
}

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// DateTime -> "1 Nov 2026"
String _tanggal(DateTime t) => '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

/// DateTime -> "2026-11-01"
String _iso(DateTime t) {
  final String b = t.month.toString().padLeft(2, '0');
  final String h = t.day.toString().padLeft(2, '0');
  return '${t.year}-$b-$h';
}