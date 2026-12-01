import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pembelian_obat_view_model.dart';
// Data dibawa kelas tampilan PembelianObatTampil (model tabel + nama supplier,
// nama pencatat, total) yang didefinisikan di service.
import '../../../services/admin/pembelian_obat_service.dart';

/// Halaman Admin > Pembelian Obat (INDEX, read-only).
///
/// Mengikuti CRUD_DESIGN.md: header -> 4 kartu KPI -> pencarian -> tabel
/// full-width -> footer paginasi. Admin hanya MELIHAT data (route: index, show),
/// sehingga tidak ada tombol "+ Tambah" dan kolom aksi hanya berisi ikon mata.
///
/// ---------------------------------------------------------------------------
/// KONTRAK YANG DIHARAPKAN DARI PembelianObatViewModel (extends BaseViewModel)
/// ---------------------------------------------------------------------------
///   List<PembelianObatTampil> daftar;
///   int    halamanSekarang, halamanTerakhir, total;   // dari ApiPage
///   int    jumlahBulanIni;                            // KPI
///   double totalNilai;                                // KPI (jumlah seluruh nilai)
///   double? nilaiTertinggi;                           // KPI (null -> tampil "-")
///   Future<void> muat({int halaman = 1, String? cari});
///
/// Field PembelianObatTampil yang dibaca di sini (id, noFaktur, tanggal diteruskan ke model tabel):
///   int id; String? noFaktur; DateTime tanggal;
///   String? namaSupplier; String? namaPencatat; double? total; String? catatan;
/// (Sesuaikan nama field di bagian "FUNGSI BANTU" bila model Anda berbeda.)
class AdminPembelianObatIndex extends StatelessWidget {
  const AdminPembelianObatIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PembelianObatViewModel>(
      create: (_) => PembelianObatViewModel()..muat(),
      child: const _Isi(),
    );
  }
}

// =============================================================================
// FUNGSI BANTU (format tampilan)
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// 2026-11-21 -> "21 Nov 2026"
String _tanggal(DateTime t) => '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

/// 1500000 -> "Rp 1.500.000"
String _rupiah(num? nilai) {
  if (nilai == null) {
    return '-';
  }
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

String _teks(String? nilai) {
  if (nilai == null || nilai.trim().isEmpty) {
    return '-';
  }
  return nilai;
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatefulWidget {
  const _Isi();

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final TextEditingController _cari = TextEditingController();
  Timer? _tunda;

  @override
  void dispose() {
    _tunda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  /// Menunggu pengguna berhenti mengetik 400 ms sebelum memanggil API.
  void _saatMengetik(String _) {
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), _cariSekarang);
  }

  void _cariSekarang() {
    context.read<PembelianObatViewModel>().muat(
          halaman: 1,
          cari: _cari.text.trim(),
        );
  }

  void _gantiHalaman(int halaman) {
    context.read<PembelianObatViewModel>().muat(
          halaman: halaman,
          cari: _cari.text.trim(),
        );
  }

  Future<void> _segarkan() {
    return context.read<PembelianObatViewModel>().muat(
          halaman: 1,
          cari: _cari.text.trim(),
        );
  }

  void _lihat(PembelianObatTampil item) {
    context.go(AppRoutes.toAdminPembelianObatShow(item.id.toString()));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PembelianObatViewModel>();

    return RefreshIndicator(
      onRefresh: _segarkan,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full-width
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Header(),
                const SizedBox(height: AppSpacing.s6),
                _BarisKpi(vm: vm),
                const SizedBox(height: AppSpacing.s6),
                _BarPencarian(
                  controller: _cari,
                  saatMengetik: _saatMengetik,
                  saatKirim: (_) => _cariSekarang(),
                  saatBersih: () {
                    _cari.clear();
                    _cariSekarang();
                  },
                ),
                const SizedBox(height: AppSpacing.s4),
                _KartuTabel(
                  vm: vm,
                  saatLihat: _lihat,
                  saatUlang: _segarkan,
                  saatGantiHalaman: _gantiHalaman,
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
// A. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Admin hanya mengawasi data (read-only), jadi tanpa tombol aksi utama.
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembelian Obat',
            style: tema.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(
            'Pantau seluruh faktur pembelian obat dari supplier yang dicatat staf.',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// B. KARTU KPI (ikon di kiri, warna pastel)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final PembelianObatViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool belumAdaData = vm.sedangMemuat && vm.daftar.isEmpty;
    String nilai(String Function() ambil) => belumAdaData ? '...' : ambil();

    final List<_KpiData> data = [
      _KpiData(
        label: 'Total Pembelian',
        nilai: nilai(() => vm.total.toString()),
        ikon: Icons.shopping_cart_outlined,
        latar: const Color(0xFFE0F2FE), // sky-100
        warnaIkon: const Color(0xFF0284C7), // sky-600
      ),
      _KpiData(
        label: 'Pembelian Bulan Ini',
        nilai: nilai(() => vm.jumlahBulanIni.toString()),
        ikon: Icons.calendar_month_outlined,
        latar: const Color(0xFFD1FAE5), // emerald-100
        warnaIkon: const Color(0xFF059669), // emerald-600
      ),
      _KpiData(
        label: 'Total Nilai Pembelian',
        nilai: nilai(() => _rupiah(vm.totalNilai)),
        ikon: Icons.payments_outlined,
        latar: const Color(0xFFFEF3C7), // amber-100
        warnaIkon: const Color(0xFFD97706), // amber-600
      ),
      _KpiData(
        label: 'Pembelian Tertinggi',
        nilai: nilai(() => _rupiah(vm.nilaiTertinggi)),
        ikon: Icons.trending_up,
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        const double jarak = AppSpacing.s4;
        final int kolom = c.maxWidth >= Breakpoints.lg ? 4 : 2;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final d in data)
              SizedBox(width: lebar, child: _KartuKpi(data: d)),
          ],
        );
      },
    );
  }
}

class _KpiData {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;

  const _KpiData({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });
}

class _KartuKpi extends StatelessWidget {
  final _KpiData data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.label}: ${data.nilai}',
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: data.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(data.ikon, color: data.warnaIkon, size: 22),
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
                        maxLines: 1,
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
// C. BAR PENCARIAN
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> saatMengetik;
  final ValueChanged<String> saatKirim;
  final VoidCallback saatBersih;

  const _BarPencarian({
    required this.controller,
    required this.saatMengetik,
    required this.saatKirim,
    required this.saatBersih,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: saatMengetik,
      onSubmitted: saatKirim,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari no. faktur atau nama supplier...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, nilai, _) {
            if (nilai.text.isEmpty) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: 'Hapus pencarian',
              icon: const Icon(Icons.close),
              onPressed: saatBersih,
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// D + E. KARTU TABEL (tabel / kartu mobile + state + footer)
// =============================================================================

class _KartuTabel extends StatelessWidget {
  final PembelianObatViewModel vm;
  final void Function(PembelianObatTampil) saatLihat;
  final Future<void> Function() saatUlang;
  final void Function(int) saatGantiHalaman;

  const _KartuTabel({
    required this.vm,
    required this.saatLihat,
    required this.saatUlang,
    required this.saatGantiHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const _Skeleton();
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        tombol: 'Coba Lagi',
        saatTombol: saatUlang,
      );
    } else if (vm.daftar.isEmpty) {
      isi = const _KeadaanKosong(
        ikon: Icons.inbox_outlined,
        judul: 'Belum ada data pembelian',
        pesan: 'Faktur pembelian obat yang dicatat staf akan muncul di sini.',
      );
    } else if (context.isMobile) {
      isi = _DaftarKartu(data: vm.daftar, saatLihat: saatLihat);
    } else {
      isi = _Tabel(data: vm.daftar, saatLihat: saatLihat);
    }

    return Container(
      width: double.infinity,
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
          // Indikator tipis saat memuat ulang / pindah halaman.
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (vm.daftar.isNotEmpty) ...[
            const Divider(height: 1),
            _Paginasi(vm: vm, saatGantiHalaman: saatGantiHalaman),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tabel (tablet & desktop)
// ---------------------------------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<PembelianObatTampil> data;
  final void Function(PembelianObatTampil) saatLihat;

  const _Tabel({required this.data, required this.saatLihat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return LayoutBuilder(
      builder: (context, c) {
        // minWidth = lebar kartu -> tabel selalu memenuhi 100% (tanpa celah kanan).
        // Bila layar terlalu sempit, tabel bisa digeser horizontal.
        final double minLebar = c.maxWidth < 760 ? 760 : c.maxWidth;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minLebar),
            child: DataTable(
              showCheckboxColumn: false,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 64,
              columns: const [
                DataColumn(label: Text('NO. FAKTUR')),
                DataColumn(label: Text('SUPPLIER')),
                DataColumn(label: Text('TANGGAL')),
                DataColumn(label: Text('DICATAT OLEH')),
                DataColumn(label: Text('TOTAL'), numeric: true),
                DataColumn(label: Text('AKSI')),
              ],
              rows: [
                for (final item in data)
                  DataRow(
                    onSelectChanged: (_) => saatLihat(item),
                    cells: [
                      DataCell(
                        Text(
                          _teks(item.noFaktur),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(Text(_teks(item.namaSupplier))),
                      DataCell(Text(_tanggal(item.tanggal))),
                      DataCell(Text(_teks(item.namaPencatat))),
                      DataCell(
                        Text(
                          _rupiah(item.total),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            tooltip: 'Lihat detail',
                            icon: Icon(
                              Icons.visibility_outlined,
                              color: tema.colorScheme.onSurfaceVariant,
                            ),
                            onPressed: () => saatLihat(item),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu (mobile)
// ---------------------------------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<PembelianObatTampil> data;
  final void Function(PembelianObatTampil) saatLihat;

  const _DaftarKartu({required this.data, required this.saatLihat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final item = data[i];

        return InkWell(
          onTap: () => saatLihat(item),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _teks(item.noFaktur),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _teks(item.namaSupplier),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_tanggal(item.tanggal)} · ${_teks(item.namaPencatat)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Text(
                  _rupiah(item.total),
                  style: tema.textTheme.titleSmall,
                ),
                const SizedBox(width: AppSpacing.s1),
                Icon(
                  Icons.chevron_right,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Keadaan kosong / error
// ---------------------------------------------------------------------------

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String? tombol;
  final Future<void> Function()? saatTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.tombol,
    this.saatTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            if (tombol != null && saatTombol != null) ...[
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: saatTombol,
                icon: const Icon(Icons.refresh),
                label: Text(tombol!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Skeleton loader (bentuk mengikuti tabel, 100% lebar)
// ---------------------------------------------------------------------------

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget blok(double tinggi, {double? lebar}) => Container(
          height: tinggi,
          width: lebar,
          decoration: BoxDecoration(
            color: warna,
            borderRadius: AppRadius.smAll,
          ),
        );

    return Semantics(
      label: 'Memuat data',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                Row(
                  children: [
                    Expanded(flex: 3, child: blok(16)),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 4, child: blok(16)),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 2, child: blok(16)),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 3, child: blok(16)),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 2, child: blok(16)),
                  ],
                ),
                if (i < 5) const SizedBox(height: AppSpacing.s6),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// E. FOOTER PAGINASI
// =============================================================================

class _Paginasi extends StatelessWidget {
  final PembelianObatViewModel vm;
  final void Function(int) saatGantiHalaman;

  const _Paginasi({required this.vm, required this.saatGantiHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir;

    // Tombol mati (redup) di halaman batas, atau saat sedang memuat.
    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    final Widget info = Text(
      'Halaman $sekarang dari $terakhir - Total ${vm.total} data',
      style: tema.textTheme.bodySmall,
    );

    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: bisaMundur ? () => saatGantiHalaman(sekarang - 1) : null,
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: bisaMaju ? () => saatGantiHalaman(sekarang + 1) : null,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: info),
          const SizedBox(width: AppSpacing.s3),
          tombol,
        ],
      ),
    );
  }
}