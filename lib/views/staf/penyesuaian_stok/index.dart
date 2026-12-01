import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/penyesuaian_stok_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/penyesuaian_stok_view_model.dart';

/// Halaman daftar Penyesuaian Stok (peran Staf).
///
/// Penyesuaian stok adalah LOG AUDIT: hanya boleh dilihat dan ditambah, tidak
/// ada edit / hapus (lihat routes/api.php). Karena itu kolom Aksi hanya berisi
/// ikon "Lihat detail".
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (yang dibaca halaman ini)
/// ---------------------------------------------------------------------------
/// File: lib/view_models/staf/penyesuaian_stok_view_model.dart
///
///   class PenyesuaianStokViewModel extends BaseViewModel {
///     List<PenyesuaianStokModel> daftar;   // data halaman yang sedang tampil
///     int halamanSekarang;                 // dari ApiPage.halamanSekarang
///     int halamanTerakhir;                 // dari ApiPage.halamanTerakhir
///     int total;                           // dari ApiPage.total
///
///     Future<void> muat({int halaman = 1, String? cari});  // pakai jalankan()
///
///     String namaObat(int obatId);          // nama dari referensi / join
///     String namaPencatat(int penggunaId);  // nama staf yang mencatat
///   }
///
/// Field model yang dipakai: id, obatId, dicatatOleh, jumlah (int),
/// alasan (String), waktu (DateTime atau String).
/// Bila nama di file Anda berbeda, ubah di bagian bertanda "SESUAIKAN".
///
/// View model dibuat di halaman ini (ChangeNotifierProvider di bawah).
/// Jika Anda sudah mendaftarkannya di main.dart, hapus ChangeNotifierProvider
/// dan pakai langsung _Halaman().
class StafPenyesuaianStokIndex extends StatelessWidget {
  const StafPenyesuaianStokIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PenyesuaianStokViewModel>(
      create: (_) => PenyesuaianStokViewModel()..muat(),
      child: const _Halaman(),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

enum _JenisFilter { semua, penambahan, pengurangan }

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

// Warna pastel kartu KPI (standar CRUD_DESIGN.md).
const Color _skyLatar = Color(0xFFE0F2FE);
const Color _skyIkon = Color(0xFF0284C7);
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _emeraldIkon = Color(0xFF059669);
const Color _amberLatar = Color(0xFFFEF3C7);
const Color _amberIkon = Color(0xFFD97706);

// Warna teks badge (cukup gelap agar kontras terbaca).
const Color _hijauTeks = Color(0xFF15803D);
const Color _merahTeks = Color(0xFFB91C1C);

/// Mengubah DateTime / String menjadi DateTime (null jika tidak bisa).
DateTime? _keWaktu(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

String _dua(int angka) => angka.toString().padLeft(2, '0');

/// 2026-12-02 14:30 -> "02 Des 2026, 14:30"
String _formatWaktu(dynamic nilai) {
  final DateTime? w = _keWaktu(nilai);
  if (w == null) {
    return '-';
  }
  return '${_dua(w.day)} ${_namaBulan[w.month - 1]} ${w.year}, '
      '${_dua(w.hour)}:${_dua(w.minute)}';
}

bool _hariIni(dynamic nilai) {
  final DateTime? w = _keWaktu(nilai);
  if (w == null) {
    return false;
  }
  final DateTime sekarang = DateTime.now();
  return w.year == sekarang.year &&
      w.month == sekarang.month &&
      w.day == sekarang.day;
}

// =============================================================================
// HALAMAN
// =============================================================================

class _Halaman extends StatefulWidget {
  const _Halaman();

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tundaCari;
  String _kataCari = '';
  _JenisFilter _filter = _JenisFilter.semua;

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    return context.read<PenyesuaianStokViewModel>().muat(
          halaman: halaman,
          cari: _kataCari.isEmpty ? null : _kataCari,
        );
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik,
  /// supaya server tidak dipanggil di setiap huruf.
  void _saatCariBerubah(String teks) {
    setState(() {});
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      _kataCari = teks.trim();
      _muat();
    });
  }

  void _hapusCari() {
    _kontrolCari.clear();
    _kataCari = '';
    setState(() {});
    _muat();
  }

  Future<void> _tambah() async {
    await context.push(AppRoutes.stafPenyesuaianStokCreate);
    if (!mounted) {
      return;
    }
    _muat(); // segarkan daftar setelah kembali dari form
  }

  Future<void> _lihat(PenyesuaianStokModel item) async {
    await context.push(AppRoutes.toStafPenyesuaianStokShow(item.id.toString()));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PenyesuaianStokViewModel>();

    // Saring jenis perubahan (hanya pada halaman yang sedang dimuat).
    final List<PenyesuaianStokModel> tampil = [];
    int jumlahTambah = 0;
    int jumlahKurang = 0;
    int jumlahHariIni = 0;

    for (final item in vm.daftar) {
      if (item.jumlah > 0) {
        jumlahTambah++;
      } else if (item.jumlah < 0) {
        jumlahKurang++;
      }
      if (_hariIni(item.waktu)) {
        jumlahHariIni++;
      }

      final bool lolos = _filter == _JenisFilter.semua ||
          (_filter == _JenisFilter.penambahan && item.jumlah > 0) ||
          (_filter == _JenisFilter.pengurangan && item.jumlah < 0);
      if (lolos) {
        tampil.add(item);
      }
    }

    final bool pertamaMemuat = vm.sedangMemuat && vm.daftar.isEmpty;
    String angka(int nilai) => pertamaMemuat ? '-' : nilai.toString();

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(onTambah: _tambah),
            const SizedBox(height: AppSpacing.s6),

            // ---- Kartu KPI (ikon di kiri, warna pastel)
            _BarisKpi(
              kartu: [
                _KartuKpi(
                  label: 'Total Penyesuaian',
                  nilai: pertamaMemuat ? '-' : vm.total.toString(),
                  ikon: Icons.inventory_2_outlined,
                  latar: _skyLatar,
                  warnaIkon: _skyIkon,
                ),
                _KartuKpi(
                  label: 'Penambahan (halaman ini)',
                  nilai: angka(jumlahTambah),
                  ikon: Icons.add_circle_outline,
                  latar: _emeraldLatar,
                  warnaIkon: _emeraldIkon,
                ),
                _KartuKpi(
                  label: 'Pengurangan (halaman ini)',
                  nilai: angka(jumlahKurang),
                  ikon: Icons.remove_circle_outline,
                  latar: _amberLatar,
                  warnaIkon: _amberIkon,
                ),
                _KartuKpi(
                  label: 'Dicatat Hari Ini',
                  nilai: angka(jumlahHariIni),
                  ikon: Icons.today_outlined,
                  latar: AppColors.pink[100]!,
                  warnaIkon: AppColors.pink[600]!,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s6),

            // ---- Pencarian & filter
            _BarCari(
              kontrol: _kontrolCari,
              filter: _filter,
              onCari: _saatCariBerubah,
              onHapus: _hapusCari,
              onFilter: (nilai) => setState(() => _filter = nilai),
            ),
            const SizedBox(height: AppSpacing.s4),

            // ---- Isi: skeleton / error / kosong / data
            _buatIsi(vm, tampil, pertamaMemuat),

            // ---- Footer paginasi
            if (!pertamaMemuat && !vm.adaError) ...[
              const SizedBox(height: AppSpacing.s4),
              _Footer(
                halaman: vm.halamanSekarang,
                halamanTerakhir: vm.halamanTerakhir,
                total: vm.total,
                sibuk: vm.sedangMemuat,
                onSebelumnya: () => _muat(halaman: vm.halamanSekarang - 1),
                onBerikutnya: () => _muat(halaman: vm.halamanSekarang + 1),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buatIsi(
    PenyesuaianStokViewModel vm,
    List<PenyesuaianStokModel> tampil,
    bool pertamaMemuat,
  ) {
    if (pertamaMemuat) {
      return const _Skeleton();
    }

    if (vm.adaError && vm.daftar.isEmpty) {
      return _KeadaanKosong(
        ikon: vm.error != null && vm.error!.masalahJaringan
            ? Icons.wifi_off_outlined
            : Icons.error_outline,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        onTombol: () => _muat(halaman: vm.halamanSekarang),
      );
    }

    if (tampil.isEmpty) {
      final bool dicari = _kataCari.isNotEmpty || _filter != _JenisFilter.semua;
      return _KeadaanKosong(
        ikon: dicari ? Icons.search_off_outlined : Icons.inventory_2_outlined,
        judul: dicari ? 'Data tidak ditemukan' : 'Belum ada penyesuaian stok',
        pesan: dicari
            ? 'Coba ubah kata kunci atau filter pencarian.'
            : 'Catat penyesuaian pertama saat ada stok rusak, kedaluwarsa, '
                'atau hasil stok opname.',
        teksTombol: dicari ? null : 'Tambah Penyesuaian',
        onTombol: dicari ? null : _tambah,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Tabel di layar lebar, kartu per item di layar sempit.
        final bool lebar = constraints.maxWidth >= Breakpoints.md;
        return _KartuPembungkus(
          sedangMemuat: vm.sedangMemuat,
          child: lebar
              ? _Tabel(vm: vm, daftar: tampil, onLihat: _lihat)
              : _DaftarKartu(vm: vm, daftar: tampil, onLihat: _lihat),
        );
      },
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;

  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Penyesuaian Stok',
            style: tema.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Catatan perubahan stok obat di luar pembelian dan resep, '
          'misalnya rusak, kedaluwarsa, atau stok opname.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Penyesuaian'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              judul,
              const SizedBox(height: AppSpacing.s4),
              tombol,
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
// KARTU KPI
// =============================================================================

/// Menyusun kartu KPI: 4 kolom (lebar), 2 kolom (sedang), 1 kolom (sempit).
/// Selalu mengisi 100% lebar.
class _BarisKpi extends StatelessWidget {
  final List<Widget> kartu;

  const _BarisKpi({required this.kartu});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double lebar = constraints.maxWidth;
        int kolom = 1;
        if (lebar >= 900) {
          kolom = 4;
        } else if (lebar >= 560) {
          kolom = 2;
        }

        const double jarak = AppSpacing.s4;
        final double lebarKartu = (lebar - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebarKartu, child: k),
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
  final Color latar;
  final Color warnaIkon;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai',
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
                color: latar,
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
                  const SizedBox(height: 2),
                  Text(
                    nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.headlineMedium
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

// =============================================================================
// PENCARIAN & FILTER
// =============================================================================

class _BarCari extends StatelessWidget {
  final TextEditingController kontrol;
  final _JenisFilter filter;
  final ValueChanged<String> onCari;
  final VoidCallback onHapus;
  final ValueChanged<_JenisFilter> onFilter;

  const _BarCari({
    required this.kontrol,
    required this.filter,
    required this.onCari,
    required this.onHapus,
    required this.onFilter,
  });

  @override
  Widget build(BuildContext context) {
    final Widget kolomCari = TextField(
      controller: kontrol,
      onChanged: onCari,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama obat atau alasan...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onHapus,
              ),
      ),
    );

    final Widget pilihanFilter = DropdownButtonFormField<_JenisFilter>(
      initialValue: filter,
      isExpanded: true,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.filter_list),
      ),
      items: const [
        DropdownMenuItem(
          value: _JenisFilter.semua,
          child: Text('Semua perubahan'),
        ),
        DropdownMenuItem(
          value: _JenisFilter.penambahan,
          child: Text('Penambahan'),
        ),
        DropdownMenuItem(
          value: _JenisFilter.pengurangan,
          child: Text('Pengurangan'),
        ),
      ],
      onChanged: (nilai) {
        if (nilai != null) {
          onFilter(nilai);
        }
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return Column(
            children: [
              kolomCari,
              const SizedBox(height: AppSpacing.s3),
              pilihanFilter,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: kolomCari),
            const SizedBox(width: AppSpacing.s3),
            SizedBox(width: 240, child: pilihanFilter),
          ],
        );
      },
    );
  }
}

// =============================================================================
// PEMBUNGKUS TABEL / DAFTAR
// =============================================================================

class _KartuPembungkus extends StatelessWidget {
  final bool sedangMemuat; // memuat ulang (data lama masih tampil)
  final Widget child;

  const _KartuPembungkus({required this.sedangMemuat, required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
          SizedBox(
            height: 3,
            child: sedangMemuat ? const LinearProgressIndicator() : null,
          ),
          child,
        ],
      ),
    );
  }
}

// =============================================================================
// TABEL (layar lebar) - kolom Aksi terkunci di sisi kanan
// =============================================================================

class _Tabel extends StatelessWidget {
  final PenyesuaianStokViewModel vm;
  final List<PenyesuaianStokModel> daftar;
  final Future<void> Function(PenyesuaianStokModel) onLihat;

  const _Tabel({
    required this.vm,
    required this.daftar,
    required this.onLihat,
  });

  static const double _lebarAksi = 72;

  Widget _sel(int flex, Widget isi) => Expanded(flex: flex, child: isi);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaKepala = tema.dataTableTheme.headingTextStyle;

    Widget kepala(String teks) => Text(teks.toUpperCase(), style: gayaKepala);

    final List<Widget> baris = [
      // ---- Kepala tabel
      Container(
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            _sel(3, kepala('Obat')),
            _sel(2, kepala('Waktu')),
            _sel(2, kepala('Perubahan')),
            _sel(3, kepala('Alasan')),
            _sel(2, kepala('Dicatat oleh')),
            SizedBox(
              width: _lebarAksi,
              child: Align(
                alignment: Alignment.centerRight,
                child: kepala('Aksi'),
              ),
            ),
          ],
        ),
      ),
    ];

    // ---- Isi tabel
    for (final item in daftar) {
      baris.add(const Divider());
      baris.add(
        InkWell(
          onTap: () => onLihat(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  _sel(
                    3,
                    Text(
                      vm.namaObat(item.obatId),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  _sel(2, Text(_formatWaktu(item.waktu))),
                  _sel(
                    2,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _BadgeJumlah(jumlah: item.jumlah),
                    ),
                  ),
                  _sel(
                    3,
                    Text(
                      item.alasan,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _sel(
                    2,
                    Text(
                      vm.namaPencatat(item.dicatatOleh),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(
                    width: _lebarAksi,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Lihat detail',
                        icon: const Icon(Icons.visibility_outlined),
                        onPressed: () => onLihat(item),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(children: baris);
  }
}

// =============================================================================
// DAFTAR KARTU (layar sempit)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final PenyesuaianStokViewModel vm;
  final List<PenyesuaianStokModel> daftar;
  final Future<void> Function(PenyesuaianStokModel) onLihat;

  const _DaftarKartu({
    required this.vm,
    required this.daftar,
    required this.onLihat,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> isi = [];

    for (int i = 0; i < daftar.length; i++) {
      final item = daftar[i];

      if (i > 0) {
        isi.add(const Divider());
      }

      isi.add(
        InkWell(
          onTap: () => onLihat(item),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        vm.namaObat(item.obatId),
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    _BadgeJumlah(jumlah: item.jumlah),
                  ],
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(item.alasan, style: tema.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  '${_formatWaktu(item.waktu)}  -  '
                  '${vm.namaPencatat(item.dicatatOleh)}',
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: isi);
  }
}

// =============================================================================
// BADGE JUMLAH
// =============================================================================

/// Penanda tidak hanya warna: ada ikon panah dan tanda +/- (aman bagi
/// pengguna buta warna, sama seperti penanda menu aktif di layout).
class _BadgeJumlah extends StatelessWidget {
  final int jumlah;

  const _BadgeJumlah({required this.jumlah});

  @override
  Widget build(BuildContext context) {
    Color warna;
    Color warnaTeks;
    IconData ikon;
    String teks;
    String keterangan;

    if (jumlah > 0) {
      warna = AppColors.success;
      warnaTeks = _hijauTeks;
      ikon = Icons.arrow_upward;
      teks = '+$jumlah';
      keterangan = 'Penambahan $jumlah';
    } else if (jumlah < 0) {
      warna = AppColors.danger;
      warnaTeks = _merahTeks;
      ikon = Icons.arrow_downward;
      teks = '-${jumlah.abs()}';
      keterangan = 'Pengurangan ${jumlah.abs()}';
    } else {
      warna = AppColors.slate[500]!;
      warnaTeks = AppColors.slate[700]!;
      ikon = Icons.remove;
      teks = '0';
      keterangan = 'Tidak ada perubahan';
    }

    return Semantics(
      label: keterangan,
      excludeSemantics: true,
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
            Icon(ikon, size: 14, color: warnaTeks),
            const SizedBox(width: AppSpacing.s1),
            Text(
              teks,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: warnaTeks,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// FOOTER PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final int halaman;
  final int halamanTerakhir;
  final int total;
  final bool sibuk;
  final VoidCallback onSebelumnya;
  final VoidCallback onBerikutnya;

  const _Footer({
    required this.halaman,
    required this.halamanTerakhir,
    required this.total,
    required this.sibuk,
    required this.onSebelumnya,
    required this.onBerikutnya,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Tombol redup (disabled) di halaman awal / akhir, atau saat memuat.
    final bool bisaMundur = !sibuk && halaman > 1;
    final bool bisaMaju = !sibuk && halaman < halamanTerakhir;

    return Row(
      children: [
        Expanded(
          child: Text(
            'Halaman $halaman dari $halamanTerakhir  -  Total $total data',
            style: tema.textTheme.bodySmall,
          ),
        ),
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: bisaMundur ? onSebelumnya : null,
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: bisaMaju ? onBerikutnya : null,
        ),
      ],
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: tema.colorScheme.primaryContainer,
            foregroundColor: tema.colorScheme.onPrimaryContainer,
            child: Icon(ikon, size: 32),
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
          if (teksTombol != null && onTombol != null) ...[
            const SizedBox(height: AppSpacing.s6),
            FilledButton(onPressed: onTombol, child: Text(teksTombol!)),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// SKELETON (loading) - bentuknya mengikuti tabel 100% lebar
// =============================================================================

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget batang(int flex) {
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.s4),
          child: Container(
            height: 14,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerHighest,
              borderRadius: AppRadius.smAll,
            ),
          ),
        ),
      );
    }

    final List<Widget> baris = [];
    for (int i = 0; i < 6; i++) {
      if (i > 0) {
        baris.add(const Divider());
      }
      baris.add(
        Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Row(
            children: [batang(3), batang(2), batang(2), batang(3), batang(2)],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Memuat data penyesuaian stok',
      child: ExcludeSemantics(
        child: _KartuPembungkus(
          sedangMemuat: true,
          child: Column(children: baris),
        ),
      ),
    );
  }
}