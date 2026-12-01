import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app_theme.dart';
import '../../../../routes/app_routes.dart';
import '../../../partials/charts.dart';

// =============================================================================
// RINGKASAN LAPORAN OWNER
// =============================================================================
// View ini TIDAK memanggil API sendiri dan TIDAK membuat model baru. Data
// masuk sebagai Map (hasil LaporanService.ambilRingkasan) lewat parameter:
//
//   Consumer<LaporanRingkasanViewModel>(
//     builder: (_, vm, __) => OwnerLaporanRingkasanIndex(
//       data: vm.data,
//       sedangMemuat: vm.sedangMemuat,
//       pesanError: vm.pesanError,
//       onCobaLagi: vm.muat,
//       onUbahPeriode: (dari, sampai) => vm.muat(dari: dari, sampai: sampai),
//     ),
//   )
//
// KUNCI DATA YANG DIBACA (semua opsional; yang tidak ada ditampilkan 0 / "Belum ada data"):
//   periode               : {dari: 'yyyy-MM-dd', sampai: 'yyyy-MM-dd'}
//   pendapatan            : angka (rupiah)
//   pengeluaran           : angka (rupiah)
//   laba                  : angka (rupiah, boleh negatif)
//   jumlah_kunjungan      : angka
//   pasien_baru           : angka
//   transaksi_batal       : angka
//   stok_menipis          : angka
//   pendapatan_harian     : [{label: '1 Des', nilai: 150000}, ...]
//   kunjungan_per_layanan : [{label: 'Imunisasi', nilai: 12}, ...]
//   metode_bayar          : [{label: 'Tunai', nilai: 20}, ...]
// Angka boleh int, double, atau String desimal ("150000.00") dari Laravel.
// =============================================================================

class OwnerLaporanRingkasanIndex extends StatefulWidget {
  /// Data ringkasan dari view model. Null + tidak memuat -> empty state.
  final Map<String, dynamic>? data;

  /// true -> tampilkan skeleton.
  final bool sedangMemuat;

  /// Tidak null -> tampilkan error state.
  final String? pesanError;

  /// Dipanggil saat tombol "Coba Lagi" ditekan.
  final VoidCallback? onCobaLagi;

  /// Dipanggil saat periode diganti. Format tanggal 'yyyy-MM-dd'.
  final void Function(String dari, String sampai)? onUbahPeriode;

  const OwnerLaporanRingkasanIndex({
    super.key,
    this.data,
    this.sedangMemuat = false,
    this.pesanError,
    this.onCobaLagi,
    this.onUbahPeriode,
  });

  @override
  State<OwnerLaporanRingkasanIndex> createState() =>
      _OwnerLaporanRingkasanIndexState();
}

class _OwnerLaporanRingkasanIndexState
    extends State<OwnerLaporanRingkasanIndex> {
  String _preset = 'bulan'; // '7' | '30' | 'bulan' | 'custom'

  // ---------------------------------------------------------------------------
  // PERIODE
  // ---------------------------------------------------------------------------

  String _fmt(DateTime t) {
    final String b = t.month.toString().padLeft(2, '0');
    final String h = t.day.toString().padLeft(2, '0');
    return '${t.year}-$b-$h';
  }

  void _pilihPreset(String kunci) {
    final DateTime sekarang = DateTime.now();
    DateTime dari;

    if (kunci == '7') {
      dari = sekarang.subtract(const Duration(days: 6));
    } else if (kunci == '30') {
      dari = sekarang.subtract(const Duration(days: 29));
    } else {
      dari = DateTime(sekarang.year, sekarang.month, 1);
    }

    setState(() => _preset = kunci);
    widget.onUbahPeriode?.call(_fmt(dari), _fmt(sekarang));
  }

  Future<void> _pilihRentang() async {
    final DateTime sekarang = DateTime.now();
    final DateTimeRange? hasil = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: sekarang,
      initialDateRange: DateTimeRange(
        start: DateTime(sekarang.year, sekarang.month, 1),
        end: sekarang,
      ),
    );
    if (hasil == null) {
      return;
    }
    setState(() => _preset = 'custom');
    widget.onUbahPeriode?.call(_fmt(hasil.start), _fmt(hasil.end));
  }

  // ---------------------------------------------------------------------------
  // PEMBACA DATA
  // ---------------------------------------------------------------------------

  Map<String, dynamic> get _d => widget.data ?? const <String, dynamic>{};

  double _angka(dynamic nilai) {
    if (nilai is num) {
      return nilai.toDouble();
    }
    if (nilai is String) {
      return double.tryParse(nilai) ?? 0;
    }
    return 0;
  }

  String _teksPeriode() {
    final dynamic p = _d['periode'];
    if (p is Map && p['dari'] != null && p['sampai'] != null) {
      return 'Periode: ${p['dari']} s/d ${p['sampai']}';
    }
    return '';
  }

  ({List<String> label, List<double> nilai}) _deret(dynamic mentah) {
    final List<String> label = [];
    final List<double> nilai = [];
    if (mentah is List) {
      for (final item in mentah) {
        if (item is Map) {
          label.add('${item['label'] ?? ''}');
          nilai.add(_angka(item['nilai']));
        }
      }
    }
    return (label: label, nilai: nilai);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AppContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double lebar = constraints.maxWidth;

            if (widget.pesanError != null) {
              return _KeadaanKosong(
                ikon: Icons.error_outline,
                judul: 'Ringkasan gagal dimuat',
                pesan: widget.pesanError!,
                teksTombol: 'Coba Lagi',
                onTombol: widget.onCobaLagi,
              );
            }

            if (!widget.sedangMemuat && widget.data == null) {
              return _KeadaanKosong(
                ikon: Icons.insights_outlined,
                judul: 'Belum ada data ringkasan',
                pesan: 'Data akan muncul setelah ada transaksi dan kunjungan.',
                teksTombol: 'Muat Ulang',
                onTombol: widget.onCobaLagi,
              );
            }

            final bool memuat = widget.sedangMemuat;
            final String periode = _teksPeriode();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- A. Header
                _Header(lebar: lebar),
                const SizedBox(height: AppSpacing.s4),

                // ---------- B. Periode
                _BarPeriode(
                  dipilih: _preset,
                  onPreset: _pilihPreset,
                  onRentang: _pilihRentang,
                ),
                if (periode.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s2),
                  Text(periode, style: Theme.of(context).textTheme.bodySmall),
                ],
                const SizedBox(height: AppSpacing.s6),

                // ---------- C. KPI utama
                _grid(
                  lebar: lebar,
                  kolom: _kolom(lebar, sempit: 1, sedang: 2, penuh: 4, batasSedang: 480, batasPenuh: 900),
                  jarak: AppSpacing.s4,
                  anak: [
                    _KartuKpi(
                      label: 'Pendapatan',
                      nilai: memuat ? '...' : _rupiah(_angka(_d['pendapatan'])),
                      ikon: Icons.payments_outlined,
                      warna: _Pastel.emerald,
                    ),
                    _KartuKpi(
                      label: 'Pengeluaran',
                      nilai: memuat ? '...' : _rupiah(_angka(_d['pengeluaran'])),
                      ikon: Icons.shopping_cart_outlined,
                      warna: _Pastel.amber,
                    ),
                    _KartuKpi(
                      label: 'Laba',
                      nilai: memuat ? '...' : _rupiah(_angka(_d['laba'])),
                      ikon: _angka(_d['laba']) < 0
                          ? Icons.trending_down_outlined
                          : Icons.trending_up_outlined,
                      warna: _Pastel.sky,
                    ),
                    _KartuKpi(
                      label: 'Jumlah Kunjungan',
                      nilai: memuat ? '...' : _bulat(_angka(_d['jumlah_kunjungan'])),
                      ikon: Icons.format_list_numbered,
                      warna: _Pastel.pink,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),

                // ---------- D. KPI pendukung
                _grid(
                  lebar: lebar,
                  kolom: _kolom(lebar, sempit: 1, sedang: 3, penuh: 3, batasSedang: 640, batasPenuh: 900),
                  jarak: AppSpacing.s4,
                  anak: [
                    _KartuKpi(
                      label: 'Pasien Baru',
                      nilai: memuat ? '...' : _bulat(_angka(_d['pasien_baru'])),
                      ikon: Icons.person_add_alt_outlined,
                      warna: _Pastel.sky,
                    ),
                    _KartuKpi(
                      label: 'Transaksi Batal',
                      nilai: memuat ? '...' : _bulat(_angka(_d['transaksi_batal'])),
                      ikon: Icons.cancel_outlined,
                      warna: _Pastel.amber,
                    ),
                    _KartuKpi(
                      label: 'Stok Menipis',
                      nilai: memuat ? '...' : _bulat(_angka(_d['stok_menipis'])),
                      ikon: Icons.warning_amber_outlined,
                      warna: _Pastel.pink,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s6),

                // ---------- E. Grafik
                if (memuat)
                  _SkeletonGrafik(lebar: lebar)
                else
                  _bagianGrafik(lebar),
                const SizedBox(height: AppSpacing.s6),

                // ---------- F. Tautan ke laporan rinci
                const _LaporanRinci(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _bagianGrafik(double lebar) {
    final harian = _deret(_d['pendapatan_harian']);
    final layanan = _deret(_d['kunjungan_per_layanan']);
    final metode = _deret(_d['metode_bayar']);

    final List<PieItem> irisan = [];
    for (int i = 0; i < metode.label.length; i++) {
      irisan.add(PieItem(metode.label[i], metode.nilai[i]));
    }

    return Column(
      children: [
        // 1 grafik besar 100% lebar
        LineChartCard(
          judul: 'Pendapatan Harian',
          labels: harian.label,
          nilai: harian.nilai,
        ),
        const SizedBox(height: AppSpacing.s4),
        // 2 grafik sejajar (50%) pada layar lebar
        _grid(
          lebar: lebar,
          kolom: _kolom(lebar, sempit: 1, sedang: 1, penuh: 2, batasSedang: 640, batasPenuh: 900),
          jarak: AppSpacing.s4,
          anak: [
            BarChartCard(
              judul: 'Kunjungan per Layanan',
              labels: layanan.label,
              nilai: layanan.nilai,
            ),
            PieChartCard(judul: 'Metode Pembayaran', data: irisan),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 1500000 -> "Rp 1.500.000"
String _rupiah(double angka) {
  final bool negatif = angka < 0;
  return '${negatif ? '-' : ''}Rp ${_pisah(angka.abs().round())}';
}

/// 1500 -> "1.500"
String _bulat(double angka) => _pisah(angka.round());

String _pisah(int n) {
  final String s = n.toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    final int sisa = s.length - i;
    hasil.write(s[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return hasil.toString();
}

int _kolom(
  double lebar, {
  required int sempit,
  required int sedang,
  required int penuh,
  double batasSedang = 640,
  double batasPenuh = 1000,
}) {
  if (lebar >= batasPenuh) {
    return penuh;
  }
  if (lebar >= batasSedang) {
    return sedang;
  }
  return sempit;
}

Widget _grid({
  required double lebar,
  required int kolom,
  required double jarak,
  required List<Widget> anak,
}) {
  final double lebarSel = (lebar - jarak * (kolom - 1)) / kolom;
  return Wrap(
    spacing: jarak,
    runSpacing: jarak,
    children: [
      for (final a in anak) SizedBox(width: lebarSel, child: a),
    ],
  );
}

/// Warna pastel kartu KPI (CRUD_DESIGN.md bagian 3.B).
class _Pastel {
  final Color latar;
  final Color ikon;
  const _Pastel(this.latar, this.ikon);

  static const sky = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7));
  static const emerald = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669));
  static const amber = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706));
  static const pink = _Pastel(Color(0xFFFCE7F3), Color(0xFFDB2777));
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final double lebar;
  const _Header({required this.lebar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Ringkasan Laporan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Gambaran singkat keuangan dan layanan klinik pada periode terpilih.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget aksi = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: () => context.go(AppRoutes.ownerLaporan),
          icon: const Icon(Icons.grid_view_outlined, size: 18),
          label: const Text('Semua Laporan'),
        ),
        FilledButton.icon(
          onPressed: () => context.go(AppRoutes.ownerLaporanEkspor),
          icon: const Icon(Icons.file_download_outlined, size: 18),
          label: const Text('Ekspor Laporan'),
        ),
      ],
    );

    if (lebar >= Breakpoints.md) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: teks),
          const SizedBox(width: AppSpacing.s4),
          aksi,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [teks, const SizedBox(height: AppSpacing.s4), aksi],
    );
  }
}

// =============================================================================
// BAR PERIODE
// =============================================================================

class _BarPeriode extends StatelessWidget {
  final String dipilih;
  final ValueChanged<String> onPreset;
  final VoidCallback onRentang;

  const _BarPeriode({
    required this.dipilih,
    required this.onPreset,
    required this.onRentang,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('7 hari'),
            selected: dipilih == '7',
            onSelected: (_) => onPreset('7'),
          ),
          const SizedBox(width: AppSpacing.s2),
          ChoiceChip(
            label: const Text('30 hari'),
            selected: dipilih == '30',
            onSelected: (_) => onPreset('30'),
          ),
          const SizedBox(width: AppSpacing.s2),
          ChoiceChip(
            label: const Text('Bulan ini'),
            selected: dipilih == 'bulan',
            onSelected: (_) => onPreset('bulan'),
          ),
          const SizedBox(width: AppSpacing.s2),
          ChoiceChip(
            avatar: const Icon(Icons.date_range_outlined, size: 16),
            label: const Text('Pilih tanggal'),
            selected: dipilih == 'custom',
            onSelected: (_) => onRentang(),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU KPI
// =============================================================================

class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Pastel warna;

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
                  color: warna.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: warna.ikon),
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
      ),
    );
  }
}

// =============================================================================
// TAUTAN KE LAPORAN RINCI
// =============================================================================

class _LaporanRinci extends StatelessWidget {
  const _LaporanRinci();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Lihat Laporan Rinci', style: tema.textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.s3),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: [
              OutlinedButton.icon(
                onPressed: () =>
                    context.go(AppRoutes.ownerLaporanKeuanganPendapatanHarian),
                icon: const Icon(Icons.today_outlined, size: 18),
                label: const Text('Pendapatan Harian'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.go(AppRoutes.ownerLaporanKeuanganLabaRugi),
                icon: const Icon(Icons.trending_up_outlined, size: 18),
                label: const Text('Laba Rugi'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    context.go(AppRoutes.ownerLaporanKunjunganHarian),
                icon: const Icon(Icons.format_list_numbered, size: 18),
                label: const Text('Kunjungan Harian'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go(AppRoutes.ownerLaporanObatStokMenipis),
                icon: const Icon(Icons.warning_amber_outlined, size: 18),
                label: const Text('Stok Menipis'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SKELETON & KEADAAN KOSONG
// =============================================================================

class _SkeletonGrafik extends StatelessWidget {
  final double lebar;
  const _SkeletonGrafik({required this.lebar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget kartu(double tinggi) {
      return Container(
        height: tinggi,
        width: double.infinity,
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerHighest,
          borderRadius: AppRadius.xlAll,
        ),
      );
    }

    return Semantics(
      label: 'Memuat grafik',
      child: ExcludeSemantics(
        child: Column(
          children: [
            kartu(300),
            const SizedBox(height: AppSpacing.s4),
            _grid(
              lebar: lebar,
              kolom: _kolom(lebar, sempit: 1, sedang: 1, penuh: 2, batasSedang: 640, batasPenuh: 900),
              jarak: AppSpacing.s4,
              anak: [kartu(300), kartu(300)],
            ),
          ],
        ),
      ),
    );
  }
}

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String? teksTombol;
  final VoidCallback? onTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.teksTombol,
    this.onTombol,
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
      child: Column(
        children: [
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          if (teksTombol != null && onTombol != null) ...[
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton(onPressed: onTombol, child: Text(teksTombol!)),
          ],
        ],
      ),
    );
  }
}