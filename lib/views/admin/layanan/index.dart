import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/layanan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/layanan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// Halaman ini mengharapkan:
//
//   LayananModel      : int id, String namaLayanan, double tarif, bool aktif
//
//   LayananViewModel  : extends BaseViewModel
//     List<LayananModel> daftar
//     int halamanSekarang, halamanTerakhir, total
//     Future<void> muat({int halaman = 1, String? cari})   // dibungkus jalankan()
//     Future<bool> hapus(int id)                           // dibungkus kirim()
//     Future<bool> setAktif(int id, bool aktif)            // dibungkus kirim()
//
// Bila nama anggotanya berbeda, cukup ubah di bagian "PEMETAAN DATA" di bawah
// dan pada pemanggilan vm.* di class _HalamanLayananState.
// =============================================================================

// =============================================================================
// PEMETAAN DATA (satu tempat untuk menyesuaikan nama field model)
// =============================================================================

int _idDari(LayananModel l) => l.id;
String _namaDari(LayananModel l) => l.namaLayanan;
double _tarifDari(LayananModel l) => l.tarif.toDouble();
bool _aktifDari(LayananModel l) => l.aktif;

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 1500000 -> "Rp 1.500.000"
String _rupiah(double nilai) {
  final bool adaDesimal = nilai != nilai.truncateToDouble();
  final String teks = nilai.toStringAsFixed(adaDesimal ? 2 : 0);
  final List<String> bagian = teks.split('.');
  final String bulat = bagian[0];

  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < bulat.length; i++) {
    final int sisa = bulat.length - i;
    hasil.write(bulat[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  final String belakang = adaDesimal ? ',${bagian[1]}' : '';
  return 'Rp $hasil$belakang';
}

// Warna pastel kartu ringkasan (mengikuti CRUD_DESIGN.md bagian 3B).
class _Pastel {
  final Color latar;
  final Color ikon;
  const _Pastel(this.latar, this.ikon);

  static const biru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7));
  static const hijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669));
  static const kuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706));
  static final merahMuda = _Pastel(AppColors.pink[100]!, AppColors.pink[600]!);
}

// =============================================================================
// HALAMAN
// =============================================================================

/// Halaman daftar layanan (Admin). Dipanggil dari app_router.dart.
/// View model dibuat di sini supaya data dimuat ulang setiap halaman dibuka.
class AdminLayananIndex extends StatelessWidget {
  const AdminLayananIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LayananViewModel>(
      create: (_) => LayananViewModel()..muat(),
      child: const _HalamanLayanan(),
    );
  }
}

class _HalamanLayanan extends StatefulWidget {
  const _HalamanLayanan();

  @override
  State<_HalamanLayanan> createState() => _HalamanLayananState();
}

class _HalamanLayananState extends State<_HalamanLayanan> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _tundaCari;
  String _kataKunci = '';

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    return context.read<LayananViewModel>().muat(
          halaman: halaman,
          cari: _kataKunci.isEmpty ? null : _kataKunci,
        );
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik,
  /// agar server tidak dipanggil di setiap huruf.
  void _saatMengetik(String teks) {
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      _cari(teks);
    });
    setState(() {}); // memperbarui tombol "hapus teks"
  }

  void _cari(String teks) {
    final String bersih = teks.trim();
    if (bersih == _kataKunci) {
      return;
    }
    setState(() => _kataKunci = bersih);
    _muat();
  }

  void _resetCari() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() => _kataKunci = '');
    _muat();
  }

  Future<void> _ubahStatus(LayananModel layanan) async {
    final vm = context.read<LayananViewModel>();
    final bool aktifBaru = !_aktifDari(layanan);
    final String nama = _namaDari(layanan);

    final bool berhasil = await vm.setAktif(_idDari(layanan), aktifBaru);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(
        context,
        aktifBaru ? '"$nama" diaktifkan.' : '"$nama" dinonaktifkan.',
      );
      await _muat(halaman: vm.halamanSekarang);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Status gagal diubah.');
      vm.bersihkanError();
    }
  }

  Future<void> _hapus(LayananModel layanan) async {
    final vm = context.read<LayananViewModel>();
    final String nama = _namaDari(layanan);

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: nama);
    if (!yakin || !mounted) {
      return;
    }

    // Jika yang dihapus satu-satunya data di halaman ini, mundur satu halaman.
    int halamanTujuan = vm.halamanSekarang;
    if (vm.daftar.length == 1 && halamanTujuan > 1) {
      halamanTujuan = halamanTujuan - 1;
    }

    final bool berhasil = await vm.hapus(_idDari(layanan));
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Layanan "$nama" dihapus.');
      await _muat(halaman: halamanTujuan);
    } else if (vm.error?.konflik == true) {
      // 409: sudah dipakai di kunjungan -> beri jalan keluar yang jelas.
      Notifier.peringatan(
        context,
        '"$nama" sudah dipakai pada data kunjungan sehingga tidak bisa dihapus. '
        'Nonaktifkan saja agar tidak muncul di pilihan layanan baru.',
      );
      vm.bersihkanError();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Layanan gagal dihapus.');
      vm.bersihkanError();
    }
  }

  void _kehalamanTambah() => context.go(AppRoutes.adminLayananCreate);

  void _lihat(LayananModel l) =>
      context.go(AppRoutes.toAdminLayananShow('${_idDari(l)}'));

  void _ubah(LayananModel l) =>
      context.go(AppRoutes.toAdminLayananEdit('${_idDari(l)}'));

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LayananViewModel>();

    // Pull-to-refresh (layar sentuh); layar lebar memakai tombol "Muat ulang".
    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(onTambah: _kehalamanTambah),
              const SizedBox(height: AppSpacing.s6),
              _BarisRingkasan(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarCari(
                kontroler: _kolomCari,
                adaTeks: _kolomCari.text.isNotEmpty,
                sedangMemuat: vm.sedangMemuat,
                onUbah: _saatMengetik,
                onKirim: _cari,
                onHapusTeks: _resetCari,
                onMuatUlang: () => _muat(halaman: vm.halamanSekarang),
              ),
              const SizedBox(height: AppSpacing.s4),
              _AreaData(
                vm: vm,
                sedangMencari: _kataKunci.isNotEmpty,
                kataKunci: _kataKunci,
                onTambah: _kehalamanTambah,
                onResetCari: _resetCari,
                onCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                onLihat: _lihat,
                onUbah: _ubah,
                onUbahStatus: _ubahStatus,
                onHapus: _hapus,
              ),
              if (vm.daftar.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s4),
                _Paginasi(
                  halaman: vm.halamanSekarang,
                  halamanTerakhir: vm.halamanTerakhir,
                  total: vm.total,
                  sibuk: vm.sibuk,
                  onPindah: (h) => _muat(halaman: h),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ZONA 1: KEPALA (judul + tombol aksi utama)
// =============================================================================

class _Kepala extends StatelessWidget {
  final VoidCallback onTambah;
  const _Kepala({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Katalog Layanan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola jenis layanan praktik beserta tarifnya.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Layanan'),
    );

    // Layar sempit: tombol di bawah judul dan selebar layar (mudah dijangkau jempol).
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
// ZONA 2: KARTU RINGKASAN (KPI)
// =============================================================================

class _BarisRingkasan extends StatelessWidget {
  final LayananViewModel vm;
  const _BarisRingkasan({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool adaData = vm.daftar.isNotEmpty;

    // Angka dihitung dari data yang sedang dimuat (halaman aktif).
    int aktif = 0;
    int belumDiatur = 0;
    double tertinggi = 0;
    for (final l in vm.daftar) {
      if (_aktifDari(l)) {
        aktif++;
      }
      final double tarif = _tarifDari(l);
      if (tarif <= 0) {
        belumDiatur++;
      }
      if (tarif > tertinggi) {
        tertinggi = tarif;
      }
    }

    final int total = vm.total > 0 ? vm.total : vm.daftar.length;
    String teks(String nilai) => adaData ? nilai : '-';

    final List<_DataKartu> kartu = [
      _DataKartu(
        label: 'Total Layanan',
        nilai: teks('$total'),
        ikon: Icons.medical_services_outlined,
        warna: _Pastel.biru,
      ),
      _DataKartu(
        label: 'Layanan Aktif',
        nilai: teks('$aktif'),
        ikon: Icons.check_circle_outline,
        warna: _Pastel.hijau,
      ),
      _DataKartu(
        label: 'Belum Set Tarif',
        nilai: teks('$belumDiatur'),
        ikon: Icons.warning_amber_rounded,
        warna: _Pastel.kuning,
      ),
      _DataKartu(
        label: 'Tarif Tertinggi',
        nilai: adaData && tertinggi > 0 ? _rupiah(tertinggi) : '-',
        ikon: Icons.trending_up,
        warna: _Pastel.merahMuda,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Lebar: 4 kolom, sempit: 2 kolom. Selalu mengisi 100% lebar.
        final int kolom = constraints.maxWidth >= 900 ? 4 : 2;
        const double jarak = AppSpacing.s4;
        final double lebar =
            (constraints.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu)
              SizedBox(width: lebar, child: _KartuRingkasan(data: k)),
          ],
        );
      },
    );
  }
}

class _DataKartu {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Pastel warna;
  const _DataKartu({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
  });
}

class _KartuRingkasan extends StatelessWidget {
  final _DataKartu data;
  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Semantics: pembaca layar membaca "Total Layanan: 7" sebagai satu kesatuan.
    return Semantics(
      container: true,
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: data.warna.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warna.ikon, size: 24),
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
// ZONA 3: BAR PENCARIAN
// =============================================================================

class _BarCari extends StatelessWidget {
  final TextEditingController kontroler;
  final bool adaTeks;
  final bool sedangMemuat;
  final ValueChanged<String> onUbah;
  final ValueChanged<String> onKirim;
  final VoidCallback onHapusTeks;
  final VoidCallback onMuatUlang;

  const _BarCari({
    required this.kontroler,
    required this.adaTeks,
    required this.sedangMemuat,
    required this.onUbah,
    required this.onKirim,
    required this.onHapusTeks,
    required this.onMuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: kontroler,
            onChanged: onUbah,
            onSubmitted: onKirim,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari nama layanan...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: adaTeks
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      icon: const Icon(Icons.close),
                      onPressed: onHapusTeks,
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Muat ulang data',
          onPressed: sedangMemuat ? null : onMuatUlang,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }
}

// =============================================================================
// ZONA 4: AREA DATA (memuat / galat / kosong / tabel / kartu)
// =============================================================================

class _AreaData extends StatelessWidget {
  final LayananViewModel vm;
  final bool sedangMencari;
  final String kataKunci;
  final VoidCallback onTambah;
  final VoidCallback onResetCari;
  final VoidCallback onCobaLagi;
  final void Function(LayananModel) onLihat;
  final void Function(LayananModel) onUbah;
  final void Function(LayananModel) onUbahStatus;
  final void Function(LayananModel) onHapus;

  const _AreaData({
    required this.vm,
    required this.sedangMencari,
    required this.kataKunci,
    required this.onTambah,
    required this.onResetCari,
    required this.onCobaLagi,
    required this.onLihat,
    required this.onUbah,
    required this.onUbahStatus,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final bool belumAdaData = vm.daftar.isEmpty;

    // 1) Pertama kali memuat -> kerangka (skeleton) seukuran tabel.
    if (vm.sedangMemuat && belumAdaData) {
      return const _KerangkaMemuat();
    }

    // 2) Gagal memuat -> jelaskan masalahnya + beri tombol coba lagi.
    if (vm.adaError && belumAdaData) {
      return _KeadaanKosong(
        ikon: vm.error?.masalahJaringan == true
            ? Icons.wifi_off_outlined
            : Icons.error_outline,
        judul: 'Data layanan belum bisa dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    }

    // 3) Kosong -> ajakan bertindak.
    if (belumAdaData) {
      if (sedangMencari) {
        return _KeadaanKosong(
          ikon: Icons.search_off,
          judul: 'Layanan tidak ditemukan',
          pesan: 'Tidak ada layanan yang cocok dengan "$kataKunci". '
              'Periksa ejaan atau coba kata lain.',
          teksTombol: 'Hapus Pencarian',
          ikonTombol: Icons.close,
          onTombol: onResetCari,
        );
      }
      return _KeadaanKosong(
        ikon: Icons.medical_services_outlined,
        judul: 'Belum ada layanan',
        pesan: 'Tambahkan layanan pertama agar bisa dipilih saat mendaftarkan kunjungan.',
        teksTombol: 'Tambah Layanan',
        ikonTombol: Icons.add,
        onTombol: onTambah,
      );
    }

    // 4) Ada data -> tabel (layar lebar) atau daftar kartu (layar sempit).
    final tema = Theme.of(context);
    final Widget isi = context.isMobile
        ? _DaftarKartu(
            daftar: vm.daftar,
            sibuk: vm.sibuk,
            onLihat: onLihat,
            onUbah: onUbah,
            onUbahStatus: onUbahStatus,
            onHapus: onHapus,
          )
        : _Tabel(
            daftar: vm.daftar,
            sibuk: vm.sibuk,
            onLihat: onLihat,
            onUbah: onUbah,
            onUbahStatus: onUbahStatus,
            onHapus: onHapus,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Muat ulang saat data lama masih tampil: tunjukkan lewat garis tipis.
        SizedBox(
          height: 3,
          child: vm.sedangMemuat
              ? LinearProgressIndicator(
                  borderRadius: AppRadius.smAll,
                  backgroundColor: tema.colorScheme.surfaceContainer,
                )
              : null,
        ),
        isi,
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar >= 768 px) - kolom memakai Expanded agar selalu 100% lebar
// -----------------------------------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<LayananModel> daftar;
  final bool sibuk;
  final void Function(LayananModel) onLihat;
  final void Function(LayananModel) onUbah;
  final void Function(LayananModel) onUbahStatus;
  final void Function(LayananModel) onHapus;

  const _Tabel({
    required this.daftar,
    required this.sibuk,
    required this.onLihat,
    required this.onUbah,
    required this.onUbahStatus,
    required this.onHapus,
  });

  // Proporsi kolom (flex) dan lebar tetap kolom aksi.
  static const int _flexNama = 5;
  static const int _flexTarif = 3;
  static const int _flexStatus = 3;
  static const double _lebarAksi = 150;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gayaKepala = tema.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      color: tema.colorScheme.onSurfaceVariant,
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        children: [
          // ---- Baris judul kolom
          Container(
            color: tema.colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: _flexNama,
                  child: Text('Nama Layanan', style: gayaKepala),
                ),
                Expanded(
                  flex: _flexTarif,
                  child: Text(
                    'Tarif',
                    textAlign: TextAlign.right,
                    style: gayaKepala,
                  ),
                ),
                Expanded(
                  flex: _flexStatus,
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.s6),
                    child: Text('Status', style: gayaKepala),
                  ),
                ),
                SizedBox(
                  width: _lebarAksi,
                  child: Text(
                    'Aksi',
                    textAlign: TextAlign.right,
                    style: gayaKepala,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // ---- Baris data
          for (int i = 0; i < daftar.length; i++) ...[
            _BarisTabel(
              layanan: daftar[i],
              sibuk: sibuk,
              onLihat: onLihat,
              onUbah: onUbah,
              onUbahStatus: onUbahStatus,
              onHapus: onHapus,
            ),
            if (i < daftar.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final LayananModel layanan;
  final bool sibuk;
  final void Function(LayananModel) onLihat;
  final void Function(LayananModel) onUbah;
  final void Function(LayananModel) onUbahStatus;
  final void Function(LayananModel) onHapus;

  const _BarisTabel({
    required this.layanan,
    required this.sibuk,
    required this.onLihat,
    required this.onUbah,
    required this.onUbahStatus,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Seluruh baris bisa ditekan -> membuka detail (area sentuh luas, hukum Fitts).
    return InkWell(
      onTap: () => onLihat(layanan),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          children: [
            Expanded(
              flex: _Tabel._flexNama,
              child: Text(
                _namaDari(layanan),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              flex: _Tabel._flexTarif,
              child: Align(
                alignment: Alignment.centerRight,
                child: _TeksTarif(tarif: _tarifDari(layanan)),
              ),
            ),
            Expanded(
              flex: _Tabel._flexStatus,
              child: Padding(
                padding: const EdgeInsets.only(left: AppSpacing.s6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _LencanaStatus(aktif: _aktifDari(layanan)),
                ),
              ),
            ),
            SizedBox(
              width: _Tabel._lebarAksi,
              child: Align(
                alignment: Alignment.centerRight,
                child: _AksiBaris(
                  layanan: layanan,
                  sibuk: sibuk,
                  onLihat: onLihat,
                  onUbah: onUbah,
                  onUbahStatus: onUbahStatus,
                  onHapus: onHapus,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DAFTAR KARTU (layar < 768 px)
// -----------------------------------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<LayananModel> daftar;
  final bool sibuk;
  final void Function(LayananModel) onLihat;
  final void Function(LayananModel) onUbah;
  final void Function(LayananModel) onUbahStatus;
  final void Function(LayananModel) onHapus;

  const _DaftarKartu({
    required this.daftar,
    required this.sibuk,
    required this.onLihat,
    required this.onUbah,
    required this.onUbahStatus,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      children: [
        for (final l in daftar)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s3),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onLihat(l),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s4,
                    AppSpacing.s4,
                    AppSpacing.s2,
                    AppSpacing.s2,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.s2),
                        child: Text(
                          _namaDari(l),
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.s2),
                        child: _TeksTarif(tarif: _tarifDari(l)),
                      ),
                      const SizedBox(height: AppSpacing.s3),
                      Row(
                        children: [
                          _LencanaStatus(aktif: _aktifDari(l)),
                          const Spacer(),
                          _AksiBaris(
                            layanan: l,
                            sibuk: sibuk,
                            onLihat: onLihat,
                            onUbah: onUbah,
                            onUbahStatus: onUbahStatus,
                            onHapus: onHapus,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// KOMPONEN KECIL BERSAMA
// -----------------------------------------------------------------------------

/// Tarif rata kanan. Tarif 0 ditampilkan sebagai "Belum diatur" (ikon + teks,
/// bukan hanya warna) supaya admin segera tahu ada yang perlu dilengkapi.
class _TeksTarif extends StatelessWidget {
  final double tarif;
  const _TeksTarif({required this.tarif});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    if (tarif <= 0) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: Color(0xFFB45309),
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            'Belum diatur',
            style: tema.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFFB45309),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    return Text(
      _rupiah(tarif),
      style: tema.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        // Angka dengan lebar sama agar digit rapi tersusun ke bawah.
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Lencana status: warna + ikon + teks (aman untuk pengguna buta warna).
class _LencanaStatus extends StatelessWidget {
  final bool aktif;
  const _LencanaStatus({required this.aktif});

  @override
  Widget build(BuildContext context) {
    final Color latar =
        aktif ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final Color isi =
        aktif ? const Color(0xFF166534) : const Color(0xFF991B1B);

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
          Icon(
            aktif ? Icons.check_circle : Icons.cancel,
            size: 14,
            color: isi,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            aktif ? 'Aktif' : 'Nonaktif',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isi,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aksi per baris: Lihat (mata), Ubah (pensil), Opsi lain (titik tiga).
class _AksiBaris extends StatelessWidget {
  final LayananModel layanan;
  final bool sibuk;
  final void Function(LayananModel) onLihat;
  final void Function(LayananModel) onUbah;
  final void Function(LayananModel) onUbahStatus;
  final void Function(LayananModel) onHapus;

  const _AksiBaris({
    required this.layanan,
    required this.sibuk,
    required this.onLihat,
    required this.onUbah,
    required this.onUbahStatus,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final bool aktif = _aktifDari(layanan);
    final String nama = _namaDari(layanan);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail $nama',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: sibuk ? null : () => onLihat(layanan),
        ),
        IconButton(
          tooltip: 'Ubah $nama',
          icon: const Icon(Icons.edit_outlined),
          onPressed: sibuk ? null : () => onUbah(layanan),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya untuk $nama',
          enabled: !sibuk,
          icon: const Icon(Icons.more_vert),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
          onSelected: (pilihan) {
            if (pilihan == 'status') {
              onUbahStatus(layanan);
            } else if (pilihan == 'hapus') {
              onHapus(layanan);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'status',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  aktif ? Icons.toggle_off_outlined : Icons.toggle_on_outlined,
                ),
                title: Text(aktif ? 'Nonaktifkan' : 'Aktifkan'),
              ),
            ),
            const PopupMenuItem<String>(
              value: 'hapus',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_outline, color: AppColors.danger),
                title: Text('Hapus', style: TextStyle(color: AppColors.danger)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// KEADAAN KOSONG / GALAT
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

    return Container(
      width: double.infinity,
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
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(ikon, size: 30, color: tema.colorScheme.primary),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(judul, style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: AppSpacing.s6),
          FilledButton.icon(
            onPressed: onTombol,
            icon: Icon(ikonTombol),
            label: Text(teksTombol),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KERANGKA MEMUAT (SKELETON) - bentuknya meniru tabel 100% lebar
// =============================================================================

class _KerangkaMemuat extends StatefulWidget {
  const _KerangkaMemuat();

  @override
  State<_KerangkaMemuat> createState() => _KerangkaMemuatState();
}

class _KerangkaMemuatState extends State<_KerangkaMemuat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi animasi" milik perangkat.
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _batang(Color warna, {double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    return Semantics(
      label: 'Memuat data layanan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Container(
            decoration: BoxDecoration(
              color: tema.colorScheme.surface,
              borderRadius: AppRadius.xlAll,
              border: Border.all(color: tema.colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                for (int i = 0; i < 6; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s4,
                      vertical: AppSpacing.s4,
                    ),
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: _batang(warna)),
                        const SizedBox(width: AppSpacing.s6),
                        Expanded(flex: 3, child: _batang(warna)),
                        const SizedBox(width: AppSpacing.s6),
                        Expanded(flex: 3, child: _batang(warna)),
                        const SizedBox(width: AppSpacing.s6),
                        _batang(warna, lebar: 96),
                      ],
                    ),
                  ),
                  if (i < 5) const Divider(height: 1),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// ZONA 5: PAGINASI
// =============================================================================

class _Paginasi extends StatelessWidget {
  final int halaman;
  final int halamanTerakhir;
  final int total;
  final bool sibuk;
  final void Function(int) onPindah;

  const _Paginasi({
    required this.halaman,
    required this.halamanTerakhir,
    required this.total,
    required this.sibuk,
    required this.onPindah,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool bisaMundur = halaman > 1 && !sibuk;
    final bool bisaMaju = halaman < halamanTerakhir && !sibuk;

    final Widget info = Text(
      'Halaman $halaman dari $halamanTerakhir - Total $total data',
      style: tema.textTheme.bodySmall,
    );

    // Tombol redup otomatis saat onPressed null (halaman batas / sedang memuat).
    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          onPressed: bisaMundur ? () => onPindah(halaman - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          onPressed: bisaMaju ? () => onPindah(halaman + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );

    if (context.isMobile) {
      return Column(
        children: [
          info,
          const SizedBox(height: AppSpacing.s2),
          tombol,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [info, tombol],
    );
  }
}