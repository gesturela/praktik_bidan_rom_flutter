import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../app_theme.dart';
import '../../../../models/obat_model.dart';
import '../../../../routes/app_routes.dart';
import '../../../../view_models/admin/obat_view_model.dart';

/// Halaman Stok Obat (peran Admin, HANYA BACA). Dipakai oleh app_router.dart:
///   GoRoute(path: AppRoutes.adminObatStok, builder: (_, __) => const AdminObatStokIndex())
///   (data dari GET /admin/obat-stok)
///
/// Mengikuti CRUD_DESIGN.md:
///   Header -> 4 Kartu KPI -> Pencarian + Filter status -> Tabel (full width) -> Paginasi.
///   Layar sempit (< Breakpoints.sm) otomatis berubah dari tabel menjadi daftar kartu.
///   Tidak ada tombol tambah/ubah/hapus karena stok tidak diedit dari sini.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL
/// ---------------------------------------------------------------------------
/// Saran: buat class TERPISAH `AdminObatStokViewModel extends BaseViewModel`
/// di file view_models/admin/obat_view_model.dart (satu file boleh memuat dua
/// class), supaya status halaman/pencarian tidak bentrok dengan AdminObatViewModel.
///
///   List<ObatModel> get daftar        -> baris halaman ini; tiap ObatModel membawa `stok`
///   int    get halamanSekarang        -> mulai dari 1
///   int    get halamanTerakhir
///   int    get total                  -> total seluruh data (dari ApiPage.total)
///   String get kataCari               -> '' jika kosong
///   String get filterStatus           -> 'semua' | 'aman' | 'menipis' | 'habis'
///   int    get batasMenipis           -> stok <= batas dianggap menipis (mis. 10)
///
///   Ringkasan untuk KPI & jumlah di chip filter:
///   int get totalObat, stokAman, stokMenipis, stokHabis
///
///   Future<void> muat({int halaman = 1})   -> pakai jalankan(); mempertahankan kataCari & filter
///   Future<void> cari(String kata)         -> simpan kataCari, muat halaman 1
///   Future<void> ubahFilter(String status) -> simpan filterStatus, muat halaman 1
///
/// ObatModel dipakai lewat: id, namaObat, stok (int / String / null).
/// Aturan status (dipakai konsisten di view & view model):
///   stok <= 0 -> Habis;  stok <= batasMenipis -> Menipis;  selain itu -> Aman.

// =============================================================================
// WARNA & STATUS
// =============================================================================

class _Pastel {
  _Pastel._();

  static const Color skyLatar = Color(0xFFE0F2FE); // sky-100
  static const Color skyIkon = Color(0xFF0284C7); // sky-600
  static const Color hijauLatar = Color(0xFFD1FAE5); // emerald-100
  static const Color hijauIkon = Color(0xFF059669); // emerald-600
  static const Color kuningLatar = Color(0xFFFEF3C7); // amber-100
  static const Color kuningIkon = Color(0xFFD97706); // amber-600
  static const Color merahLatar = Color(0xFFFEE2E2); // red-100

  // Teks badge dibuat lebih gelap agar kontras terhadap latar (WCAG AA).
  static const Color hijauTeks = Color(0xFF166534); // green-800
  static const Color kuningTeks = Color(0xFF92400E); // amber-800
  static const Color merahTeks = Color(0xFF991B1B); // red-800
}

enum _StatusStok { aman, menipis, habis }

_StatusStok _hitungStatus(int stok, int batasMenipis) {
  if (stok <= 0) {
    return _StatusStok.habis;
  }
  if (stok <= batasMenipis) {
    return _StatusStok.menipis;
  }
  return _StatusStok.aman;
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Stok bisa datang sebagai int, String, atau null.
int _bacaStok(dynamic nilai) {
  if (nilai is num) {
    return nilai.toInt();
  }
  if (nilai is String) {
    return int.tryParse(nilai) ?? 0;
  }
  return 0;
}

/// 7 -> "OBT-007"
String _kode(ObatModel obat) {
  return 'OBT-${obat.id.toString().padLeft(3, '0')}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class AdminObatStokIndex extends StatelessWidget {
  const AdminObatStokIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini dan otomatis dibuang saat halaman ditutup.
    return ChangeNotifierProvider<AdminObatStokViewModel>(
      create: (_) => AdminObatStokViewModel()..muat(),
      child: const _HalamanStok(),
    );
  }
}

class _HalamanStok extends StatefulWidget {
  const _HalamanStok();

  @override
  State<_HalamanStok> createState() => _HalamanStokState();
}

class _HalamanStokState extends State<_HalamanStok> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tunda;

  @override
  void dispose() {
    _tunda?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Pencarian ditunda 500 ms setelah pengguna berhenti mengetik,
  /// supaya server tidak dibanjiri request di setiap ketukan.
  void _saatMengetik(String teks) {
    setState(() {}); // memperbarui tombol "x" pada kolom cari
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) {
        return;
      }
      context.read<AdminObatStokViewModel>().cari(teks.trim());
    });
  }

  void _kirimPencarian(String teks) {
    _tunda?.cancel();
    context.read<AdminObatStokViewModel>().cari(teks.trim());
  }

  void _bersihkanPencarian() {
    _tunda?.cancel();
    _kontrolCari.clear();
    setState(() {});
    context.read<AdminObatStokViewModel>().cari('');
  }

  void _lihat(ObatModel obat) {
    context.go(AppRoutes.toAdminObatShow(obat.id.toString()));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AdminObatStokViewModel vm = context.watch<AdminObatStokViewModel>();

    // Tarik ke bawah untuk memuat ulang (berguna di layar sentuh).
    return RefreshIndicator(
      onRefresh: () => vm.muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onLihatDaftar: () => context.go(AppRoutes.adminObat)),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _KolomCari(
                kontrol: _kontrolCari,
                onUbah: _saatMengetik,
                onKirim: _kirimPencarian,
                onBersihkan: _bersihkanPencarian,
              ),
              const SizedBox(height: AppSpacing.s3),
              _FilterStatus(vm: vm),
              const SizedBox(height: AppSpacing.s4),
              _IsiDaftar(
                vm: vm,
                onLihat: _lihat,
                onBersihkanCari: _bersihkanPencarian,
              ),
              const SizedBox(height: AppSpacing.s4),
              const _CatatanBacaSaja(),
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
  final VoidCallback onLihatDaftar;

  const _Header({required this.onLihatDaftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Stok Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau jumlah stok setiap obat dan temukan yang menipis atau habis.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombol = OutlinedButton.icon(
      onPressed: onLihatDaftar,
      icon: const Icon(Icons.medication_outlined, size: 20),
      label: const Text('Daftar Obat'),
    );

    // Layar sempit: judul di atas, tombol selebar layar di bawahnya.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombol,
        ],
      );
    }

    // Layar lebar: judul di kiri, tombol aksi di kanan.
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
  final AdminObatStokViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool memuat = vm.sedangMemuat && vm.daftar.isEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        const double jarak = AppSpacing.s4;
        final int kolom = constraints.maxWidth >= 900 ? 4 : 2;
        final double lebar =
            (constraints.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            _KartuKpi(
              lebar: lebar,
              label: 'Total Jenis Obat',
              nilai: '${vm.totalObat}',
              ikon: Icons.medication_outlined,
              latarIkon: _Pastel.skyLatar,
              warnaIkon: _Pastel.skyIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Stok Aman',
              nilai: '${vm.stokAman}',
              ikon: Icons.check_circle_outline,
              latarIkon: _Pastel.hijauLatar,
              warnaIkon: _Pastel.hijauIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Stok Menipis',
              nilai: '${vm.stokMenipis}',
              ikon: Icons.warning_amber_rounded,
              latarIkon: _Pastel.kuningLatar,
              warnaIkon: _Pastel.kuningIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Stok Habis',
              nilai: '${vm.stokHabis}',
              ikon: Icons.remove_shopping_cart_outlined,
              latarIkon: AppColors.pink[100]!,
              warnaIkon: AppColors.pink[600]!,
              memuat: memuat,
            ),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final double lebar;
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latarIkon;
  final Color warnaIkon;
  final bool memuat;

  const _KartuKpi({
    required this.lebar,
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latarIkon,
    required this.warnaIkon,
    required this.memuat,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return SizedBox(
      width: lebar,
      // Pembaca layar membaca satu kalimat utuh: "Stok Habis: 2".
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: '$label: ${memuat ? 'sedang memuat' : nilai}',
        child: Card(
          child: Padding(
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
                      if (memuat)
                        const _Kedip(child: _KotakSkeleton(lebar: 64, tinggi: 24))
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            nilai,
                            maxLines: 1,
                            style: tema.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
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
// ZONA 3: PENCARIAN + FILTER STATUS
// =============================================================================

class _KolomCari extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onUbah;
  final ValueChanged<String> onKirim;
  final VoidCallback onBersihkan;

  const _KolomCari({
    required this.kontrol,
    required this.onUbah,
    required this.onKirim,
    required this.onBersihkan,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: onUbah,
      onSubmitted: onKirim,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama obat...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onBersihkan,
              ),
      ),
    );
  }
}

/// Chip filter status, lengkap dengan jumlahnya, plus keterangan aturan status
/// agar pengguna tidak perlu menebak arti "menipis".
class _FilterStatus extends StatelessWidget {
  final AdminObatStokViewModel vm;

  const _FilterStatus({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<_PilihanFilter> pilihan = [
      _PilihanFilter('semua', 'Semua', vm.totalObat),
      _PilihanFilter('aman', 'Aman', vm.stokAman),
      _PilihanFilter('menipis', 'Menipis', vm.stokMenipis),
      _PilihanFilter('habis', 'Habis', vm.stokHabis),
    ];

    final List<Widget> chip = [];
    for (final p in pilihan) {
      chip.add(
        ChoiceChip(
          label: Text('${p.label} (${p.jumlah})'),
          selected: vm.filterStatus == p.kunci,
          onSelected: (_) => vm.ubahFilter(p.kunci),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          label: 'Filter status stok',
          child: Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s1,
            children: chip,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Menipis: stok 1 sampai ${vm.batasMenipis}.  Habis: stok 0.',
          style: tema.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _PilihanFilter {
  final String kunci;
  final String label;
  final int jumlah;

  const _PilihanFilter(this.kunci, this.label, this.jumlah);
}

// =============================================================================
// ZONA 4 & 5: ISI DAFTAR (memuat / error / kosong / data) + PAGINASI
// =============================================================================

class _IsiDaftar extends StatelessWidget {
  final AdminObatStokViewModel vm;
  final void Function(ObatModel) onLihat;
  final VoidCallback onBersihkanCari;

  const _IsiDaftar({
    required this.vm,
    required this.onLihat,
    required this.onBersihkanCari,
  });

  @override
  Widget build(BuildContext context) {
    // 1) Memuat pertama kali -> skeleton seukuran tabel (bukan spinner kosong).
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      return const Card(child: _SkeletonDaftar());
    }

    // 2) Gagal memuat -> pesan jelas + tombol coba lagi.
    if (vm.adaError && vm.daftar.isEmpty) {
      return Card(
        child: _KeadaanKosong(
          ikon: vm.error != null && vm.error!.masalahJaringan
              ? Icons.wifi_off_outlined
              : Icons.error_outline,
          judul: 'Data stok gagal dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          teksTombol: 'Coba Lagi',
          ikonTombol: Icons.refresh,
          onTombol: () => vm.muat(),
        ),
      );
    }

    // 3) Tidak ada data -> bedakan pencarian kosong, filter kosong, dan belum ada data.
    if (vm.daftar.isEmpty) {
      if (vm.kataCari.isNotEmpty) {
        return Card(
          child: _KeadaanKosong(
            ikon: Icons.search_off,
            judul: 'Obat tidak ditemukan',
            pesan: 'Tidak ada obat yang cocok dengan "${vm.kataCari}". '
                'Periksa ejaan atau coba kata lain.',
            teksTombol: 'Hapus Pencarian',
            ikonTombol: Icons.close,
            onTombol: onBersihkanCari,
          ),
        );
      }
      if (vm.filterStatus != 'semua') {
        return Card(
          child: _KeadaanKosong(
            ikon: Icons.filter_alt_off_outlined,
            judul: 'Tidak ada obat dengan status ini',
            pesan: 'Tidak ada obat yang berstatus "${_namaFilter(vm.filterStatus)}" saat ini.',
            teksTombol: 'Tampilkan Semua',
            ikonTombol: Icons.list_alt_outlined,
            onTombol: () => vm.ubahFilter('semua'),
          ),
        );
      }
      return Card(
        child: _KeadaanKosong(
          ikon: Icons.inventory_2_outlined,
          judul: 'Belum ada data stok',
          pesan: 'Tambahkan obat terlebih dahulu di halaman Daftar Obat.',
          teksTombol: 'Ke Daftar Obat',
          ikonTombol: Icons.medication_outlined,
          onTombol: () => context.go(AppRoutes.adminObat),
        ),
      );
    }

    // 4) Ada data -> tabel (layar lebar) atau daftar kartu (layar sempit).
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return _DaftarKartu(vm: vm, onLihat: onLihat);
        }
        return _TabelStok(vm: vm, onLihat: onLihat);
      },
    );
  }

  String _namaFilter(String kunci) {
    if (kunci == 'aman') {
      return 'Aman';
    }
    if (kunci == 'menipis') {
      return 'Menipis';
    }
    if (kunci == 'habis') {
      return 'Habis';
    }
    return 'Semua';
  }
}

// =============================================================================
// TABEL (layar lebar)
// =============================================================================

// Perbandingan lebar kolom (flex) dan lebar tetap kolom aksi (1 tombol x 48 dp + ruang).
const int _flexNama = 5;
const int _flexStok = 2;
const int _flexStatus = 3;
const double _lebarAksi = 72;

class _TabelStok extends StatelessWidget {
  final AdminObatStokViewModel vm;
  final void Function(ObatModel) onLihat;

  const _TabelStok({required this.vm, required this.onLihat});

  @override
  Widget build(BuildContext context) {
    final List<Widget> isi = [];

    // Indikator tipis saat pindah halaman / memuat ulang (data lama tetap tampak).
    isi.add(
      SizedBox(
        height: 3,
        child: vm.sedangMemuat ? const LinearProgressIndicator() : null,
      ),
    );
    isi.add(const _KepalaTabel());

    for (final obat in vm.daftar) {
      isi.add(const Divider(height: 1));
      isi.add(
        _BarisTabel(
          obat: obat,
          batasMenipis: vm.batasMenipis,
          onLihat: () => onLihat(obat),
        ),
      );
    }

    isi.add(const Divider(height: 1));
    isi.add(_Paginasi(vm: vm));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        container: true,
        label: 'Tabel stok obat',
        child: Column(children: isi),
      ),
    );
  }
}

class _KepalaTabel extends StatelessWidget {
  const _KepalaTabel();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gaya = tema.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
    );

    return Container(
      color: tema.colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          Expanded(flex: _flexNama, child: Text('NAMA OBAT', style: gaya)),
          Expanded(
            flex: _flexStok,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s6),
              child: Text('STOK', textAlign: TextAlign.right, style: gaya),
            ),
          ),
          Expanded(flex: _flexStatus, child: Text('STATUS', style: gaya)),
          SizedBox(
            width: _lebarAksi,
            child: Text('AKSI', textAlign: TextAlign.right, style: gaya),
          ),
        ],
      ),
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final ObatModel obat;
  final int batasMenipis;
  final VoidCallback onLihat;

  const _BarisTabel({
    required this.obat,
    required this.batasMenipis,
    required this.onLihat,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int stok = _bacaStok(obat.stok);
    final _StatusStok status = _hitungStatus(stok, batasMenipis);

    // Seluruh baris bisa ditekan (area sentuh besar) untuk membuka detail obat.
    return InkWell(
      onTap: onLihat,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s2,
          ),
          child: Row(
            children: [
              Expanded(
                flex: _flexNama,
                child: Row(
                  children: [
                    const _IkonObat(),
                    const SizedBox(width: AppSpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            obat.namaObat,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.titleSmall,
                          ),
                          Text(_kode(obat), style: tema.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: _flexStok,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.s6),
                  child: Text(
                    '$stok',
                    textAlign: TextAlign.right,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ),
              Expanded(
                flex: _flexStatus,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _BadgeStok(status: status),
                ),
              ),
              SizedBox(
                width: _lebarAksi,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Lihat detail ${obat.namaObat}',
                    icon: const Icon(Icons.visibility_outlined),
                    onPressed: onLihat,
                  ),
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
// DAFTAR KARTU (layar sempit)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final AdminObatStokViewModel vm;
  final void Function(ObatModel) onLihat;

  const _DaftarKartu({required this.vm, required this.onLihat});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> isi = [];

    if (vm.sedangMemuat) {
      isi.add(const LinearProgressIndicator(minHeight: 3));
      isi.add(const SizedBox(height: AppSpacing.s3));
    }

    for (final obat in vm.daftar) {
      final int stok = _bacaStok(obat.stok);
      final _StatusStok status = _hitungStatus(stok, vm.batasMenipis);

      isi.add(
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onLihat(obat),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Row(
                children: [
                  const _IkonObat(),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          obat.namaObat,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        Text(_kode(obat), style: tema.textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.s2),
                        _BadgeStok(status: status),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$stok', style: tema.textTheme.headlineSmall),
                      Text('stok', style: tema.textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      isi.add(const SizedBox(height: AppSpacing.s3));
    }

    isi.add(Card(child: _Paginasi(vm: vm)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: isi,
    );
  }
}

// =============================================================================
// KOMPONEN BERSAMA
// =============================================================================

/// Kotak ikon obat di sisi kiri nama.
class _IkonObat extends StatelessWidget {
  const _IkonObat();

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: skema.primaryContainer,
        borderRadius: AppRadius.lgAll,
      ),
      child: Icon(
        Icons.medication_outlined,
        size: 22,
        color: skema.onPrimaryContainer,
      ),
    );
  }
}

/// Badge status stok. Makna TIDAK hanya lewat warna: ada ikon dan teks
/// (agar jelas bagi pengguna buta warna).
class _BadgeStok extends StatelessWidget {
  final _StatusStok status;

  const _BadgeStok({required this.status});

  @override
  Widget build(BuildContext context) {
    Color latar;
    Color warna;
    IconData ikon;
    String teks;

    if (status == _StatusStok.aman) {
      latar = _Pastel.hijauLatar;
      warna = _Pastel.hijauTeks;
      ikon = Icons.check_circle_outline;
      teks = 'Stok aman';
    } else if (status == _StatusStok.menipis) {
      latar = _Pastel.kuningLatar;
      warna = _Pastel.kuningTeks;
      ikon = Icons.warning_amber_rounded;
      teks = 'Stok menipis';
    } else {
      latar = _Pastel.merahLatar;
      warna = _Pastel.merahTeks;
      ikon = Icons.cancel_outlined;
      teks = 'Stok habis';
    }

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

/// Footer: info jumlah data (kiri) + tombol halaman sebelumnya/berikutnya (kanan).
class _Paginasi extends StatelessWidget {
  final AdminObatStokViewModel vm;

  const _Paginasi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;
    final bool bisaMundur = vm.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = vm.halamanSekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman ${vm.halamanSekarang} dari $terakhir  ·  Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          // Tombol redup (disabled) di halaman batas awal / akhir.
          IconButton.outlined(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed:
                bisaMundur ? () => vm.muat(halaman: vm.halamanSekarang - 1) : null,
          ),
          const SizedBox(width: AppSpacing.s2),
          IconButton.outlined(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed:
                bisaMaju ? () => vm.muat(halaman: vm.halamanSekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// Menjelaskan mengapa halaman ini tanpa tombol ubah (menyesuaikan model mental).
class _CatatanBacaSaja extends StatelessWidget {
  const _CatatanBacaSaja();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
          const Icon(Icons.info_outline, size: 20, color: AppColors.info),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Text(
              'Halaman ini hanya untuk melihat stok. Perubahan stok dicatat '
              'melalui Pembelian Obat dan Penyesuaian Stok.',
              style: tema.textTheme.bodySmall,
            ),
          ),
        ],
      ),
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
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _KeadaanKosong({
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
// SKELETON (loading state berbentuk tabel)
// =============================================================================

class _SkeletonDaftar extends StatelessWidget {
  const _SkeletonDaftar();

  @override
  Widget build(BuildContext context) {
    final List<Widget> baris = [];

    for (int i = 0; i < 6; i++) {
      if (i > 0) {
        baris.add(const Divider(height: 1));
      }
      baris.add(
        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: [
              _KotakSkeleton(lebar: 40, tinggi: 40),
              SizedBox(width: AppSpacing.s3),
              Expanded(flex: 4, child: _KotakSkeleton(tinggi: 14)),
              SizedBox(width: AppSpacing.s6),
              Expanded(flex: 2, child: _KotakSkeleton(tinggi: 14)),
              SizedBox(width: AppSpacing.s6),
              Expanded(flex: 2, child: _KotakSkeleton(tinggi: 14)),
            ],
          ),
        ),
      );
    }

    return Semantics(
      liveRegion: true,
      label: 'Memuat data stok obat',
      child: _Kedip(child: Column(children: baris)),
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