import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/obat_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar Obat (peran Admin). Dipakai oleh app_router.dart:
///   GoRoute(path: AppRoutes.adminObat, builder: (_, __) => const AdminObatIndex())
///
/// Mengikuti CRUD_DESIGN.md:
///   Header -> 4 Kartu KPI -> Pencarian -> Tabel (full width) -> Paginasi.
///   Layar sempit (< Breakpoints.sm) otomatis berubah dari tabel menjadi daftar kartu.
///
/// ---------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (AdminObatViewModel extends BaseViewModel)
/// ---------------------------------------------------------------------------
///   List<ObatModel> get daftar            -> data halaman yang sedang tampil
///   int    get halamanSekarang            -> mulai dari 1
///   int    get halamanTerakhir
///   int    get total                      -> total seluruh data (dari ApiPage.total)
///   String get kataCari                   -> kata pencarian aktif ('' jika kosong)
///
///   Ringkasan untuk kartu KPI:
///   int    get totalObat
///   int    get hargaSudahDiatur           -> jumlah obat dengan harga_jual > 0
///   int    get hargaBelumDiatur           -> jumlah obat dengan harga_jual == 0
///   double get hargaTertinggi             -> 0 jika belum ada data
///
///   Future<void> muat({int halaman = 1})  -> pakai jalankan(); mempertahankan kataCari
///   Future<void> cari(String kata)        -> simpan kataCari, muat halaman 1
///   Future<bool> hapus(String id)         -> pakai kirim(); setelah sukses muat ulang
///
/// Catatan: kegagalan hapus (kirim) tidak boleh mengosongkan `daftar`, supaya
/// panel error layar penuh hanya muncul saat memuat awal gagal.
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

bool _hargaSudahDiatur(ObatModel obat) {
  return _keDouble(obat.hargaJual) > 0;
}

// =============================================================================
// HALAMAN
// =============================================================================

class AdminObatIndex extends StatelessWidget {
  const AdminObatIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini dan otomatis dibuang saat halaman ditutup.
    return ChangeNotifierProvider<AdminObatViewModel>(
      create: (_) => AdminObatViewModel()..muat(),
      child: const _HalamanObat(),
    );
  }
}

class _HalamanObat extends StatefulWidget {
  const _HalamanObat();

  @override
  State<_HalamanObat> createState() => _HalamanObatState();
}

class _HalamanObatState extends State<_HalamanObat> {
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
      context.read<AdminObatViewModel>().cari(teks.trim());
    });
  }

  void _kirimPencarian(String teks) {
    _tunda?.cancel();
    context.read<AdminObatViewModel>().cari(teks.trim());
  }

  void _bersihkanPencarian() {
    _tunda?.cancel();
    _kontrolCari.clear();
    setState(() {});
    context.read<AdminObatViewModel>().cari('');
  }

  void _lihat(ObatModel obat) {
    context.go(AppRoutes.toAdminObatShow(obat.id.toString()));
  }

  void _ubah(ObatModel obat) {
    context.go(AppRoutes.toAdminObatEdit(obat.id.toString()));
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

    final bool berhasil = await vm.hapus(obat.id.toString());
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Obat "${obat.namaObat}" berhasil dihapus.');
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

    // Tarik ke bawah untuk memuat ulang (berguna di layar sentuh).
    return RefreshIndicator(
      onRefresh: () => vm.muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                onTambah: () => context.go(AppRoutes.adminObatCreate),
                onLihatStok: () => context.go(AppRoutes.adminObatStok),
              ),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _KolomCari(
                kontrol: _kontrolCari,
                onUbah: _saatMengetik,
                onKirim: _kirimPencarian,
                onBersihkan: _bersihkanPencarian,
              ),
              const SizedBox(height: AppSpacing.s4),
              _IsiDaftar(
                vm: vm,
                onLihat: _lihat,
                onUbah: _ubah,
                onHapus: _hapus,
                onBersihkanCari: _bersihkanPencarian,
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
  final VoidCallback onTambah;
  final VoidCallback onLihatStok;

  const _Header({required this.onTambah, required this.onLihatStok});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Inventaris Obat', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola daftar obat dan harga jual yang dipakai pada resep dan transaksi.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombolStok = OutlinedButton.icon(
      onPressed: onLihatStok,
      icon: const Icon(Icons.inventory_2_outlined, size: 20),
      label: const Text('Lihat Stok'),
    );

    final Widget tombolTambah = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Tambah Obat'),
    );

    // Layar sempit: judul di atas, tombol selebar layar di bawahnya.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          judul,
          const SizedBox(height: AppSpacing.s4),
          tombolTambah,
          const SizedBox(height: AppSpacing.s2),
          tombolStok,
        ],
      );
    }

    // Layar lebar: judul di kiri, tombol aksi di kanan.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        tombolStok,
        const SizedBox(width: AppSpacing.s3),
        tombolTambah,
      ],
    );
  }
}

// =============================================================================
// ZONA 2: KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final AdminObatViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool memuat = vm.sedangMemuat && vm.daftar.isEmpty;
    final String tertinggi =
        vm.hargaTertinggi > 0 ? _rupiah(vm.hargaTertinggi) : '-';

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
              label: 'Total Obat',
              nilai: '${vm.totalObat}',
              ikon: Icons.medication_outlined,
              latarIkon: _Pastel.skyLatar,
              warnaIkon: _Pastel.skyIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Harga Sudah Diatur',
              nilai: '${vm.hargaSudahDiatur}',
              ikon: Icons.check_circle_outline,
              latarIkon: _Pastel.hijauLatar,
              warnaIkon: _Pastel.hijauIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Harga Belum Diatur',
              nilai: '${vm.hargaBelumDiatur}',
              ikon: Icons.warning_amber_rounded,
              latarIkon: _Pastel.kuningLatar,
              warnaIkon: _Pastel.kuningIkon,
              memuat: memuat,
            ),
            _KartuKpi(
              lebar: lebar,
              label: 'Harga Tertinggi',
              nilai: tertinggi,
              ikon: Icons.trending_up,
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
      // Pembaca layar membaca satu kalimat utuh: "Total Obat: 8".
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
// ZONA 3: PENCARIAN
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

// =============================================================================
// ZONA 4 & 5: ISI DAFTAR (memuat / error / kosong / data) + PAGINASI
// =============================================================================

class _IsiDaftar extends StatelessWidget {
  final AdminObatViewModel vm;
  final void Function(ObatModel) onLihat;
  final void Function(ObatModel) onUbah;
  final void Function(ObatModel) onHapus;
  final VoidCallback onBersihkanCari;

  const _IsiDaftar({
    required this.vm,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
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
          judul: 'Data obat gagal dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          teksTombol: 'Coba Lagi',
          ikonTombol: Icons.refresh,
          onTombol: () => vm.muat(),
        ),
      );
    }

    // 3) Tidak ada data -> bedakan "hasil pencarian kosong" dan "belum ada data".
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
      return Card(
        child: _KeadaanKosong(
          ikon: Icons.medication_outlined,
          judul: 'Belum ada data obat',
          pesan: 'Tambahkan obat pertama agar bisa dipakai pada resep dan transaksi.',
          teksTombol: 'Tambah Obat',
          ikonTombol: Icons.add,
          onTombol: () => context.go(AppRoutes.adminObatCreate),
        ),
      );
    }

    // 4) Ada data -> tabel (layar lebar) atau daftar kartu (layar sempit).
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.sm) {
          return _DaftarKartu(
            vm: vm,
            onLihat: onLihat,
            onUbah: onUbah,
            onHapus: onHapus,
          );
        }
        return _TabelObat(
          vm: vm,
          onLihat: onLihat,
          onUbah: onUbah,
          onHapus: onHapus,
        );
      },
    );
  }
}

// =============================================================================
// TABEL (layar lebar)
// =============================================================================

// Perbandingan lebar kolom (flex) dan lebar tetap kolom aksi (3 tombol x 48 dp).
const int _flexNama = 4;
const int _flexKode = 2;
const int _flexHarga = 3;
const int _flexStatus = 3;
const double _lebarAksi = 144;

class _TabelObat extends StatelessWidget {
  final AdminObatViewModel vm;
  final void Function(ObatModel) onLihat;
  final void Function(ObatModel) onUbah;
  final void Function(ObatModel) onHapus;

  const _TabelObat({
    required this.vm,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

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
          sibuk: vm.sibuk,
          onLihat: () => onLihat(obat),
          onUbah: () => onUbah(obat),
          onHapus: () => onHapus(obat),
        ),
      );
    }

    isi.add(const Divider(height: 1));
    isi.add(_Paginasi(vm: vm));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        container: true,
        label: 'Tabel daftar obat',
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
          Expanded(flex: _flexKode, child: Text('KODE', style: gaya)),
          Expanded(
            flex: _flexHarga,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s6),
              child: Text('HARGA JUAL', textAlign: TextAlign.right, style: gaya),
            ),
          ),
          Expanded(flex: _flexStatus, child: Text('STATUS HARGA', style: gaya)),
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
  final bool sibuk;
  final VoidCallback onLihat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _BarisTabel({
    required this.obat,
    required this.sibuk,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final double harga = _keDouble(obat.hargaJual);

    // Seluruh baris bisa ditekan (area sentuh besar) untuk membuka detail.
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
                      child: Text(
                        obat.namaObat,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: _flexKode,
                child: Text(
                  _kode(obat),
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                flex: _flexHarga,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.s6),
                  child: Text(
                    harga > 0 ? _rupiah(harga) : '-',
                    textAlign: TextAlign.right,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: _flexStatus,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _BadgeHarga(sudahDiatur: harga > 0),
                ),
              ),
              SizedBox(
                width: _lebarAksi,
                child: _AksiBaris(
                  nama: obat.namaObat,
                  aktif: !sibuk,
                  onLihat: onLihat,
                  onUbah: onUbah,
                  onHapus: onHapus,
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
  final AdminObatViewModel vm;
  final void Function(ObatModel) onLihat;
  final void Function(ObatModel) onUbah;
  final void Function(ObatModel) onHapus;

  const _DaftarKartu({
    required this.vm,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> isi = [];

    if (vm.sedangMemuat) {
      isi.add(const LinearProgressIndicator(minHeight: 3));
      isi.add(const SizedBox(height: AppSpacing.s3));
    }

    for (final obat in vm.daftar) {
      final double harga = _keDouble(obat.hargaJual);

      isi.add(
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onLihat(obat),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s4,
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                      _AksiBaris(
                        nama: obat.namaObat,
                        aktif: !vm.sibuk,
                        onLihat: () => onLihat(obat),
                        onUbah: () => onUbah(obat),
                        onHapus: () => onHapus(obat),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s2),
                    child: Row(
                      children: [
                        _BadgeHarga(sudahDiatur: harga > 0),
                        const Spacer(),
                        Text(
                          harga > 0 ? _rupiah(harga) : '-',
                          style: tema.textTheme.titleSmall,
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
    final String teks = sudahDiatur ? 'Sudah diatur' : 'Belum diatur';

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

/// Tiga aksi per baris: Lihat (mata), Ubah (pensil), Lainnya (titik tiga -> Hapus).
/// Setiap tombol 48 dp dan punya tooltip yang juga dibaca pembaca layar.
class _AksiBaris extends StatelessWidget {
  final String nama;
  final bool aktif;
  final VoidCallback onLihat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _AksiBaris({
    required this.nama,
    required this.aktif,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Lihat detail $nama',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: aktif ? onLihat : null,
        ),
        IconButton(
          tooltip: 'Ubah $nama',
          icon: const Icon(Icons.edit_outlined),
          onPressed: aktif ? onUbah : null,
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya untuk $nama',
          enabled: aktif,
          icon: const Icon(Icons.more_vert),
          onSelected: (nilai) {
            if (nilai == 'hapus') {
              onHapus();
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger),
                  SizedBox(width: AppSpacing.s3),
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

/// Footer: info jumlah data (kiri) + tombol halaman sebelumnya/berikutnya (kanan).
class _Paginasi extends StatelessWidget {
  final AdminObatViewModel vm;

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
      label: 'Memuat data obat',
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