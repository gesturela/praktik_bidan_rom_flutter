import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemberian_imunisasi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar Pemberian Imunisasi (peran Bidan).
///
/// Route : AppRoutes.bidanImunisasi  ->  /bidan/imunisasi?pemeriksaan_id=
/// Dipakai oleh app_router.dart:
///   BidanImunisasiIndex(pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'])
///
/// Mengikuti CRUD_DESIGN.md:
///   1. Header (judul + deskripsi di kiri, tombol utama di kanan)
///   2. 4 Kartu KPI (ikon pastel di kiri)
///   3. Search bar
///   4. Tabel full-width (di layar sempit berubah menjadi daftar kartu)
///   5. Footer paginasi
///
/// Kontrak data yang dibutuhkan dari view model ada di
/// BidanImunisasiViewModel (lihat bagian bawah komentar ini):
///   daftar, halamanSekarang, halamanTerakhir, total,
///   totalData, jumlahBulanIni, totalNilai, jenisTerbanyak,
///   muat(...), hapus(item)
class BidanImunisasiIndex extends StatelessWidget {
  /// Jika diisi, daftar hanya menampilkan imunisasi milik pemeriksaan ini.
  final String? pemeriksaanId;

  const BidanImunisasiIndex({super.key, this.pemeriksaanId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BidanImunisasiViewModel>(
      create: (_) => BidanImunisasiViewModel(),
      child: _IsiHalaman(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// WARNA PASTEL KARTU KPI (sesuai CRUD_DESIGN.md bagian 3.B)
// =============================================================================
class _Pastel {
  _Pastel._();

  static const Color skyBg = Color(0xFFE0F2FE); // sky-100
  static const Color skyIkon = Color(0xFF0284C7); // sky-600
  static const Color skyTeks = Color(0xFF075985); // sky-800

  static const Color emeraldBg = Color(0xFFD1FAE5); // emerald-100
  static const Color emeraldIkon = Color(0xFF059669); // emerald-600

  static const Color amberBg = Color(0xFFFEF3C7); // amber-100
  static const Color amberIkon = Color(0xFFD97706); // amber-600

  static const Color pinkBg = Color(0xFFFCE7F3); // pink-100
  static const Color pinkIkon = Color(0xFFDB2777); // pink-600
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

/// 150000 -> "Rp 150.000"
String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String angka = bulat.abs().toString();

  String hasil = '';
  int hitung = 0;
  for (int i = angka.length - 1; i >= 0; i--) {
    hasil = angka[i] + hasil;
    hitung++;
    if (hitung % 3 == 0 && i != 0) {
      hasil = '.$hasil';
    }
  }

  final String tanda = bulat < 0 ? '-' : '';
  return 'Rp $tanda$hasil';
}

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// DateTime -> "5 Nov 2026" (tanda "-" jika kosong)
String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

// =============================================================================
// ISI HALAMAN
// =============================================================================
class _IsiHalaman extends StatefulWidget {
  final String? pemeriksaanId;

  const _IsiHalaman({required this.pemeriksaanId});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tundaCari;
  String _kataCari = '';

  /// Query ?pemeriksaan_id= kosong dianggap tidak ada.
  String? get _pemeriksaanId {
    final String? id = widget.pemeriksaanId;
    if (id == null || id.isEmpty) {
      return null;
    }
    return id;
  }

  @override
  void initState() {
    super.initState();
    // Tunggu frame pertama selesai agar notifyListeners tidak terpanggil saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _IsiHalaman lama) {
    super.didUpdateWidget(lama);
    // Rute sama tetapi query berubah (mis. filter dihapus) -> muat ulang.
    if (lama.pemeriksaanId != widget.pemeriksaanId) {
      _muat();
    }
  }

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
    return context.read<BidanImunisasiViewModel>().muat(
          halaman: halaman,
          cari: _kataCari,
          pemeriksaanId: _pemeriksaanId,
        );
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik,
  /// supaya server tidak dipanggil di setiap huruf.
  void _saatCariBerubah(String nilai) {
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) {
        return;
      }
      _kataCari = nilai.trim();
      _muat();
    });
    setState(() {}); // memperbarui tombol hapus teks (X)
  }

  void _hapusKataCari() {
    _kontrolCari.clear();
    _tundaCari?.cancel();
    _kataCari = '';
    _muat();
    setState(() {});
  }

  void _tambah() {
    context.go(AppRoutes.toBidanImunisasiCreate(pemeriksaanId: _pemeriksaanId));
  }

  void _lihat(PemberianImunisasiModel item) {
    context.go(AppRoutes.toBidanImunisasiShow(
      item.pemeriksaanId.toString(),
      item.jenisImunisasiId.toString(),
    ));
  }

  void _ubah(PemberianImunisasiModel item) {
    context.go(AppRoutes.toBidanImunisasiEdit(
      item.pemeriksaanId.toString(),
      item.jenisImunisasiId.toString(),
    ));
  }

  Future<void> _hapus(PemberianImunisasiModel item) async {
    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: '${item.namaImunisasi} - ${item.namaPasien}',
    );
    if (!yakin || !mounted) {
      return;
    }

    final vm = context.read<BidanImunisasiViewModel>();
    final bool berhasil = await vm.hapus(item);
    if (!mounted) {
      return;
    }

    if (!berhasil) {
      Notifier.gagal(context, vm.pesanError ?? 'Data imunisasi gagal dihapus.');
      return;
    }

    Notifier.sukses(context, 'Data imunisasi berhasil dihapus.');

    // Muat ulang halaman yang sama. Jika halaman itu menjadi kosong
    // (data terakhirnya dihapus), mundur satu halaman.
    int halaman = vm.halamanSekarang;
    await _muat(halaman: halaman);
    if (!mounted) {
      return;
    }
    if (vm.daftar.isEmpty && halaman > 1) {
      halaman = halaman - 1;
      await _muat(halaman: halaman);
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanImunisasiViewModel>();

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full width (CRUD_DESIGN bagian 1)
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(onTambah: _tambah),
                const SizedBox(height: AppSpacing.s6),
                _BarisKpi(vm: vm),
                const SizedBox(height: AppSpacing.s6),
                _BarCari(
                  kontrol: _kontrolCari,
                  onBerubah: _saatCariBerubah,
                  onHapus: _hapusKataCari,
                  adaIsi: _kontrolCari.text.isNotEmpty,
                  pemeriksaanId: _pemeriksaanId,
                  onHapusFilter: () => context.go(AppRoutes.bidanImunisasi),
                ),
                const SizedBox(height: AppSpacing.s4),
                _KartuData(
                  vm: vm,
                  sedangCari: _kataCari.isNotEmpty,
                  onCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                  onLihat: _lihat,
                  onUbah: _ubah,
                  onHapus: _hapus,
                  onTambah: _tambah,
                  onPindahHalaman: (halaman) => _muat(halaman: halaman),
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
// 1. HEADER
// =============================================================================
class _Header extends StatelessWidget {
  final VoidCallback onTambah;

  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Imunisasi',
            style: tema.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Catat dan pantau pemberian imunisasi pada setiap pemeriksaan pasien.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Imunisasi'),
    );

    // Layar lebar: judul kiri, tombol kanan. Layar sempit: ditumpuk,
    // tombol selebar layar agar mudah ditekan jempol.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          teks,
          const SizedBox(height: AppSpacing.s4),
          tombol,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: teks),
        const SizedBox(width: AppSpacing.s4),
        tombol,
      ],
    );
  }
}

// =============================================================================
// 2. KARTU KPI
// =============================================================================
class _BarisKpi extends StatelessWidget {
  final BidanImunisasiViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    // Sebelum data pertama tiba, nilai ditampilkan "-" (bukan angka 0 yang menyesatkan).
    final bool belumAda = vm.sedangMemuat && vm.daftar.isEmpty;

    final String total = belumAda ? '-' : vm.totalData.toString();
    final String bulanIni = belumAda ? '-' : vm.jumlahBulanIni.toString();
    final String nilai = belumAda ? '-' : _rupiah(vm.totalNilai);
    final String terbanyak = belumAda
        ? '-'
        : (vm.jenisTerbanyak == null || vm.jenisTerbanyak!.isEmpty
            ? '-'
            : vm.jenisTerbanyak!);

    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Pemberian',
        nilai: total,
        ikon: Icons.vaccines_outlined,
        warnaLatar: _Pastel.skyBg,
        warnaIkon: _Pastel.skyIkon,
      ),
      _KartuKpi(
        label: 'Bulan Ini',
        nilai: bulanIni,
        ikon: Icons.event_available_outlined,
        warnaLatar: _Pastel.emeraldBg,
        warnaIkon: _Pastel.emeraldIkon,
      ),
      _KartuKpi(
        label: 'Total Nilai',
        nilai: nilai,
        ikon: Icons.payments_outlined,
        warnaLatar: _Pastel.amberBg,
        warnaIkon: _Pastel.amberIkon,
      ),
      _KartuKpi(
        label: 'Imunisasi Terbanyak',
        nilai: terbanyak,
        ikon: Icons.emoji_events_outlined,
        warnaLatar: _Pastel.pinkBg,
        warnaIkon: _Pastel.pinkIkon,
      ),
    ];

    // Grid sendiri: 4 kolom (lebar) / 2 kolom (sedang) / 1 kolom (sempit),
    // setiap kartu membagi lebar sama rata sehingga baris selalu penuh.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double lebar = constraints.maxWidth;
        int kolom = 1;
        if (lebar >= 900) {
          kolom = 4;
        } else if (lebar >= 480) {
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
  final Color warnaLatar;
  final Color warnaIkon;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warnaLatar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Pembaca layar membaca satu kalimat utuh: "Total Pemberian: 12".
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
                color: warnaLatar,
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
                    style: tema.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700, fontSize: 22),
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
// 3. BAR PENCARIAN
// =============================================================================
class _BarCari extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onBerubah;
  final VoidCallback onHapus;
  final bool adaIsi;
  final String? pemeriksaanId;
  final VoidCallback onHapusFilter;

  const _BarCari({
    required this.kontrol,
    required this.onBerubah,
    required this.onHapus,
    required this.adaIsi,
    required this.pemeriksaanId,
    required this.onHapusFilter,
  });

  @override
  Widget build(BuildContext context) {
    final Widget kolomCari = TextField(
      controller: kontrol,
      onChanged: onBerubah,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau jenis imunisasi...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: adaIsi
            ? IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onHapus,
              )
            : null,
      ),
    );

    if (pemeriksaanId == null) {
      return kolomCari;
    }

    // Filter aktif dari ?pemeriksaan_id= ditampilkan sebagai chip yang bisa dilepas.
    final Widget chipFilter = InputChip(
      avatar: const Icon(Icons.filter_alt_outlined, size: 18),
      label: Text('Pemeriksaan #$pemeriksaanId'),
      onDeleted: onHapusFilter,
      deleteButtonTooltipMessage: 'Hapus filter pemeriksaan',
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          kolomCari,
          const SizedBox(height: AppSpacing.s2),
          chipFilter,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: kolomCari),
        const SizedBox(width: AppSpacing.s3),
        chipFilter,
      ],
    );
  }
}

// =============================================================================
// 4. KARTU DATA (tabel / daftar kartu + state + footer)
// =============================================================================
class _KartuData extends StatelessWidget {
  final BidanImunisasiViewModel vm;
  final bool sedangCari;
  final VoidCallback onCobaLagi;
  final ValueChanged<PemberianImunisasiModel> onLihat;
  final ValueChanged<PemberianImunisasiModel> onUbah;
  final ValueChanged<PemberianImunisasiModel> onHapus;
  final VoidCallback onTambah;
  final ValueChanged<int> onPindahHalaman;

  const _KartuData({
    required this.vm,
    required this.sedangCari,
    required this.onCobaLagi,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.onTambah,
    required this.onPindahHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    bool tampilFooter = false;

    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const _SkeletonTabel();
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    } else if (vm.daftar.isEmpty) {
      if (sedangCari) {
        isi = const _KeadaanKosong(
          ikon: Icons.search_off,
          judul: 'Tidak ada hasil',
          pesan: 'Coba kata kunci lain atau periksa penulisan nama.',
        );
      } else {
        isi = _KeadaanKosong(
          ikon: Icons.vaccines_outlined,
          judul: 'Belum ada data imunisasi',
          pesan: 'Data imunisasi yang dicatat akan muncul di sini.',
          teksTombol: 'Tambah Imunisasi',
          ikonTombol: Icons.add,
          onTombol: onTambah,
        );
      }
    } else {
      tampilFooter = true;
      isi = LayoutBuilder(
        builder: (context, constraints) {
          // >= 768 px: tabel. Lebih sempit: daftar kartu (tanpa scroll horizontal).
          if (constraints.maxWidth >= Breakpoints.md) {
            return _Tabel(
              daftar: vm.daftar,
              onLihat: onLihat,
              onUbah: onUbah,
              onHapus: onHapus,
            );
          }
          return _DaftarKartu(
            daftar: vm.daftar,
            onLihat: onLihat,
            onUbah: onUbah,
            onHapus: onHapus,
          );
        },
      );
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator tipis saat pindah halaman / mencari (data lama masih terlihat).
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (tampilFooter) ...[
            const Divider(height: 1),
            _FooterPaginasi(vm: vm, onPindahHalaman: onPindahHalaman),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar >= md). Lebar kolom memakai flex agar selalu mengisi 100%.
// -----------------------------------------------------------------------------
class _Tabel extends StatelessWidget {
  final List<PemberianImunisasiModel> daftar;
  final ValueChanged<PemberianImunisasiModel> onLihat;
  final ValueChanged<PemberianImunisasiModel> onUbah;
  final ValueChanged<PemberianImunisasiModel> onHapus;

  const _Tabel({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  static const double lebarAksi = 144; // 3 tombol x 48 dp

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> baris = [];

    // ---- Kepala tabel
    final TextStyle? gayaKepala = tema.dataTableTheme.headingTextStyle;
    baris.add(
      Container(
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text('PASIEN', style: gayaKepala)),
            Expanded(flex: 3, child: Text('JENIS IMUNISASI', style: gayaKepala)),
            Expanded(flex: 2, child: Text('DOSIS', style: gayaKepala)),
            Expanded(flex: 2, child: Text('HARGA', style: gayaKepala)),
            Expanded(flex: 2, child: Text('TANGGAL', style: gayaKepala)),
            SizedBox(
              width: lebarAksi,
              child: Text('AKSI', textAlign: TextAlign.right, style: gayaKepala),
            ),
          ],
        ),
      ),
    );

    // ---- Isi tabel
    for (final item in daftar) {
      baris.add(const Divider(height: 1));
      baris.add(
        InkWell(
          onTap: () => onLihat(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.namaPasien,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text(
                        'Pemeriksaan #${item.pemeriksaanId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Lencana(
                      teks: item.namaImunisasi,
                      latar: _Pastel.pinkBg,
                      tulisan: AppColors.pink[800]!,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Lencana(
                      teks: 'Dosis ke-${item.dosisKe}',
                      latar: _Pastel.skyBg,
                      tulisan: _Pastel.skyTeks,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(_rupiah(item.harga), style: tema.textTheme.bodyMedium),
                ),
                Expanded(
                  flex: 2,
                  child: Text(_tanggal(item.tanggal), style: tema.textTheme.bodyMedium),
                ),
                SizedBox(
                  width: lebarAksi,
                  child: _TombolAksi(
                    item: item,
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

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: baris);
  }
}

// -----------------------------------------------------------------------------
// DAFTAR KARTU (layar sempit)
// -----------------------------------------------------------------------------
class _DaftarKartu extends StatelessWidget {
  final List<PemberianImunisasiModel> daftar;
  final ValueChanged<PemberianImunisasiModel> onLihat;
  final ValueChanged<PemberianImunisasiModel> onUbah;
  final ValueChanged<PemberianImunisasiModel> onHapus;

  const _DaftarKartu({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> anak = [];

    for (int i = 0; i < daftar.length; i++) {
      final item = daftar[i];

      if (i > 0) {
        anak.add(const Divider(height: 1));
      }

      anak.add(
        InkWell(
          onTap: () => onLihat(item),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s3,
              AppSpacing.s2,
              AppSpacing.s1,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.namaPasien,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall,
                ),
                Text(
                  'Pemeriksaan #${item.pemeriksaanId} • ${_tanggal(item.tanggal)}',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.s2),
                Wrap(
                  spacing: AppSpacing.s2,
                  runSpacing: AppSpacing.s1,
                  children: [
                    _Lencana(
                      teks: item.namaImunisasi,
                      latar: _Pastel.pinkBg,
                      tulisan: AppColors.pink[800]!,
                    ),
                    _Lencana(
                      teks: 'Dosis ke-${item.dosisKe}',
                      latar: _Pastel.skyBg,
                      tulisan: _Pastel.skyTeks,
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _rupiah(item.harga),
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                    _TombolAksi(
                      item: item,
                      onLihat: onLihat,
                      onUbah: onUbah,
                      onHapus: onHapus,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: anak);
  }
}

// -----------------------------------------------------------------------------
// LENCANA (badge). Selalu berisi teks, tidak hanya warna.
// -----------------------------------------------------------------------------
class _Lencana extends StatelessWidget {
  final String teks;
  final Color latar;
  final Color tulisan;

  const _Lencana({
    required this.teks,
    required this.latar,
    required this.tulisan,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        teks,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tulisan,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TOMBOL AKSI: Mata (lihat), Pensil (ubah), Titik tiga (hapus)
// -----------------------------------------------------------------------------
class _TombolAksi extends StatelessWidget {
  final PemberianImunisasiModel item;
  final ValueChanged<PemberianImunisasiModel> onLihat;
  final ValueChanged<PemberianImunisasiModel> onUbah;
  final ValueChanged<PemberianImunisasiModel> onHapus;

  const _TombolAksi({
    required this.item,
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
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(item),
        ),
        IconButton(
          tooltip: 'Ubah',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => onUbah(item),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lain',
          icon: const Icon(Icons.more_vert),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
          onSelected: (pilihan) {
            if (pilihan == 'hapus') {
              onHapus(item);
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger),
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

// -----------------------------------------------------------------------------
// KEADAAN KOSONG / ERROR (di tengah kontainer full-width)
// -----------------------------------------------------------------------------
class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String? teksTombol;
  final IconData? ikonTombol;
  final VoidCallback? onTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.teksTombol,
    this.ikonTombol,
    this.onTombol,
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              foregroundColor: tema.colorScheme.onPrimaryContainer,
              child: Icon(ikon, size: 32),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            if (teksTombol != null && onTombol != null) ...[
              const SizedBox(height: AppSpacing.s4),
              FilledButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol ?? Icons.add),
                label: Text(teksTombol!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SKELETON LOADER: bentuknya sama dengan tabel (kepala + 6 baris), lebar 100%
// -----------------------------------------------------------------------------
class _SkeletonTabel extends StatefulWidget {
  const _SkeletonTabel();

  @override
  State<_SkeletonTabel> createState() => _SkeletonTabelState();
}

class _SkeletonTabelState extends State<_SkeletonTabel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol;

  @override
  void initState() {
    super.initState();
    _kontrol = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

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
    final List<Widget> baris = [];

    for (int i = 0; i < 6; i++) {
      if (i > 0) {
        baris.add(const Divider(height: 1));
      }
      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: [
              Expanded(flex: 4, child: Align(alignment: Alignment.centerLeft, child: _batang(lebar: 160))),
              Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: _batang(lebar: 100))),
              Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _batang(lebar: 70))),
              Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _batang(lebar: 80))),
              Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: _batang(lebar: 80))),
              SizedBox(width: _Tabel.lebarAksi, child: Align(alignment: Alignment.centerRight, child: _batang(lebar: 96))),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Memuat data',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.4, end: 1).animate(_kontrol),
        child: Column(children: baris),
      ),
    );
  }
}

// =============================================================================
// 5. FOOTER PAGINASI
// =============================================================================
class _FooterPaginasi extends StatelessWidget {
  final BidanImunisasiViewModel vm;
  final ValueChanged<int> onPindahHalaman;

  const _FooterPaginasi({required this.vm, required this.onPindahHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final bool bisaMundur = vm.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = vm.adaHalamanBerikutnya && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          // onPressed null = tombol redup (disabled) di halaman batas.
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur
                ? () => onPindahHalaman(vm.halamanSekarang - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju
                ? () => onPindahHalaman(vm.halamanSekarang + 1)
                : null,
          ),
        ],
      ),
    );
  }
}