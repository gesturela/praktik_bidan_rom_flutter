import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar pasien (Admin).  Rute: AppRoutes.adminPasien
///
/// Mengikuti CRUD_DESIGN.md:
///   1. Header (judul + deskripsi, tombol "Registrasi Pasien")
///   2. Kartu KPI (ikon pastel di kiri)
///   3. Bar pencarian
///   4. Tabel full-width  (layar >= 700 dp)  /  daftar kartu (layar sempit)
///   5. Footer: info jumlah data + paginasi
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (extends BaseViewModel):
///   List<PasienModel> daftar
///   int  halamanSekarang, halamanTerakhir, total
///   Future<void> muat({int halaman = 1, String? cari})
///   Future<bool> hapus(int id)          // true = berhasil (memakai kirim())
///
/// Kontrak yang dibutuhkan dari [PasienModel]:
///   int id, String nama, DateTime tanggalLahir, String alamat,
///   String noHpPribadi, String namaKontakDarurat,
///   String hubunganKontakDarurat, String noHpKontakDarurat
///
/// ViewModel dibuat di halaman ini (page-scoped), jadi tidak perlu
/// didaftarkan di main.dart.
class AdminPasienIndex extends StatelessWidget {
  const AdminPasienIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PasienViewModel>(
      create: (_) => PasienViewModel(),
      child: const _HalamanPasien(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Lebar minimum area tabel agar tampil sebagai tabel (bukan daftar kartu).
const double _lebarMinTabel = 700;

/// Kolom Alamat baru ditampilkan jika area tabel cukup lebar.
const double _lebarMinAlamat = 900;

/// Lebar kolom aksi (3 tombol x 48 dp, target sentuh minimum).
const double _lebarAksi = 152;

/// Jeda pencarian setelah pengguna berhenti mengetik.
const Duration _jedaCari = Duration(milliseconds: 400);

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// 12 Mar 1995
String _teksTanggal(DateTime tanggal) {
  return '${tanggal.day} ${_namaBulan[tanggal.month - 1]} ${tanggal.year}';
}

/// 1234 -> "1.234"
String _ribuan(int angka) {
  final String teks = angka.toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < teks.length; i++) {
    if (i > 0 && (teks.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(teks[i]);
  }
  return hasil.toString();
}

/// Umur dalam tahun penuh.
int _hitungUmur(DateTime lahir) {
  final DateTime sekarang = DateTime.now();
  int umur = sekarang.year - lahir.year;
  final bool belumUlangTahun = sekarang.month < lahir.month ||
      (sekarang.month == lahir.month && sekarang.day < lahir.day);
  if (belumUlangTahun) {
    umur = umur - 1;
  }
  return umur < 0 ? 0 : umur;
}

/// "27 th", atau "5 bln" untuk bayi di bawah 1 tahun.
String _teksUmur(DateTime lahir) {
  final int umur = _hitungUmur(lahir);
  if (umur >= 1) {
    return '$umur th';
  }
  final DateTime sekarang = DateTime.now();
  int bulan = (sekarang.year - lahir.year) * 12 + sekarang.month - lahir.month;
  if (sekarang.day < lahir.day) {
    bulan = bulan - 1;
  }
  if (bulan < 0) {
    bulan = 0;
  }
  return '$bulan bln';
}

/// Inisial untuk avatar: "Siti Aminah" -> "SA".
String _inisial(String nama) {
  final List<String> kata =
      nama.trim().split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
  if (kata.isEmpty) {
    return '?';
  }
  if (kata.length == 1) {
    return kata.first[0].toUpperCase();
  }
  return '${kata[0][0]}${kata[1][0]}'.toUpperCase();
}

/// Kelompok usia untuk badge. Teks selalu ada (warna bukan satu-satunya penanda).
class _Kelompok {
  final String label;
  final Color warnaTerang; // untuk tema terang (teks gelap)
  final Color warnaGelap; // untuk tema gelap (teks terang)

  const _Kelompok(this.label, this.warnaTerang, this.warnaGelap);
}

_Kelompok _kelompokUsia(int umur) {
  if (umur < 5) {
    return const _Kelompok('Balita', Color(0xFF0369A1), Color(0xFF7DD3FC));
  } else if (umur < 12) {
    return const _Kelompok('Anak', Color(0xFF047857), Color(0xFF6EE7B7));
  } else if (umur < 18) {
    return const _Kelompok('Remaja', Color(0xFF6D28D9), Color(0xFFC4B5FD));
  } else if (umur < 60) {
    return _Kelompok('Dewasa', AppColors.pink[700]!, AppColors.pink[300]!);
  } else {
    return const _Kelompok('Lansia', Color(0xFFB45309), Color(0xFFFCD34D));
  }
}

enum _Aksi { lihat, ubah, alergi, riwayat, kehamilan, hapus }

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanPasien extends StatefulWidget {
  const _HalamanPasien();

  @override
  State<_HalamanPasien> createState() => _HalamanPasienState();
}

class _HalamanPasienState extends State<_HalamanPasien> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _jeda;
  String _kataKunci = '';

  @override
  void initState() {
    super.initState();
    // Dipanggil setelah frame pertama agar notifyListeners tidak terjadi
    // saat widget sedang dibangun.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    return context.read<PasienViewModel>().muat(
          halaman: halaman,
          cari: _kataKunci.isEmpty ? null : _kataKunci,
        );
  }

  void _saatMengetik(String teks) {
    setState(() {}); // memperbarui tombol "hapus teks"
    _jeda?.cancel();
    _jeda = Timer(_jedaCari, () {
      _kataKunci = teks.trim();
      _muat();
    });
  }

  void _saatCariDikirim(String teks) {
    _jeda?.cancel();
    _kataKunci = teks.trim();
    _muat();
  }

  void _hapusPencarian() {
    _jeda?.cancel();
    _kolomCari.clear();
    _kataKunci = '';
    setState(() {});
    _muat();
  }

  void _jalankanAksi(_Aksi aksi, PasienModel p) {
    final String id = p.id.toString();

    switch (aksi) {
      case _Aksi.lihat:
        context.go(AppRoutes.toAdminPasienShow(id));
      case _Aksi.ubah:
        context.go(AppRoutes.toAdminPasienEdit(id));
      case _Aksi.alergi:
        context.go(AppRoutes.toAdminAlergi(pasienId: id));
      case _Aksi.riwayat:
        context.go(AppRoutes.toAdminRiwayatPasien(pasienId: id));
      case _Aksi.kehamilan:
        context.go(AppRoutes.toAdminKehamilan(pasienId: id));
      case _Aksi.hapus:
        _hapus(p);
    }
  }

  Future<void> _hapus(PasienModel p) async {
    final bool yakin = await Notifier.konfirmasiHapus(context, nama: p.nama);
    if (!yakin || !mounted) {
      return;
    }

    final PasienViewModel vm = context.read<PasienViewModel>();
    final bool berhasil = await vm.hapus(p.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data pasien "${p.nama}" berhasil dihapus.');
      // Jika halaman ini jadi kosong, mundur satu halaman.
      if (vm.daftar.isEmpty && vm.halamanSekarang > 1) {
        await _muat(halaman: vm.halamanSekarang - 1);
      }
    } else if (vm.error != null && vm.error!.konflik) {
      // 409: pasien sudah punya kehamilan / kunjungan.
      Notifier.peringatan(context, vm.pesanError ?? 'Data masih digunakan.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menghapus data.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final PasienViewModel vm = context.watch<PasienViewModel>();

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(onTambah: () => context.go(AppRoutes.adminPasienCreate)),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(data: _susunKpi(vm)),
              const SizedBox(height: AppSpacing.s6),
              _BarPencarian(
                kontrol: _kolomCari,
                saatBerubah: _saatMengetik,
                saatDikirim: _saatCariDikirim,
                saatHapus: _hapusPencarian,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuData(
                vm: vm,
                adaPencarian: _kataKunci.isNotEmpty,
                saatAksi: _jalankanAksi,
                saatCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                saatHapusPencarian: _hapusPencarian,
                saatTambah: () => context.go(AppRoutes.adminPasienCreate),
                saatPindahHalaman: (h) => _muat(halaman: h),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menyusun 4 kartu KPI. Angka selain "Total" dihitung dari data yang
  /// sedang tampil (halaman ini) dan diberi catatan agar tidak menyesatkan.
  List<_DataKpi> _susunKpi(PasienViewModel vm) {
    int usiaSubur = 0;
    int anak = 0;
    int totalUmur = 0;

    for (final PasienModel p in vm.daftar) {
      final int umur = _hitungUmur(p.tanggalLahir);
      totalUmur = totalUmur + umur;
      if (umur >= 15 && umur <= 49) {
        usiaSubur = usiaSubur + 1;
      }
      if (umur < 12) {
        anak = anak + 1;
      }
    }

    final bool adaData = vm.daftar.isNotEmpty;
    final bool awal = vm.sedangMemuat && !adaData;
    String nilai(String teks) => awal ? '…' : teks;

    return [
      _DataKpi(
        label: 'Total Pasien',
        nilai: nilai(_ribuan(vm.total)),
        ikon: Icons.people_outline,
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _DataKpi(
        label: 'Usia Subur (15–49 th)',
        nilai: nilai(_ribuan(usiaSubur)),
        catatan: 'di halaman ini',
        ikon: Icons.female_outlined,
        warna: const Color(0xFF059669), // emerald-600
      ),
      _DataKpi(
        label: 'Balita & Anak (< 12 th)',
        nilai: nilai(_ribuan(anak)),
        catatan: 'di halaman ini',
        ikon: Icons.child_care_outlined,
        warna: const Color(0xFFD97706), // amber-600
      ),
      _DataKpi(
        label: 'Rata-rata Usia',
        nilai: nilai(adaData ? '${(totalUmur / vm.daftar.length).round()} th' : '-'),
        catatan: 'di halaman ini',
        ikon: Icons.cake_outlined,
        warna: AppColors.pink[600]!,
      ),
    ];
  }
}

// =============================================================================
// 1. HEADER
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
          child: Text('Data Pasien', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola data registrasi pasien, kontak darurat, serta akses ke '
          'alergi, riwayat, dan kehamilan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Registrasi Pasien'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // Layar sempit: tombol di bawah judul, selebar penuh.
        if (c.maxWidth < 600) {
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
// 2. KARTU KPI
// =============================================================================

class _DataKpi {
  final String label;
  final String nilai;
  final String? catatan;
  final IconData ikon;
  final Color warna;

  const _DataKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
    this.catatan,
  });
}

class _BarisKpi extends StatelessWidget {
  final List<_DataKpi> data;

  const _BarisKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    const double jarak = AppSpacing.s4;

    return LayoutBuilder(
      builder: (context, c) {
        // Selalu mengisi 100% lebar: 4 kolom di layar lebar, 2 kolom di bawahnya.
        final int kolom = c.maxWidth >= 900 ? 4 : 2;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final _DataKpi k in data)
              SizedBox(width: lebar, child: _KartuKpi(data: k)),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;

    return Semantics(
      container: true,
      label: '${data.label}: ${data.nilai}'
          '${data.catatan == null ? '' : ', ${data.catatan}'}',
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.all(sempit ? AppSpacing.s3 : AppSpacing.s4),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              // Kotak ikon pastel di kiri
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: data.warna.withValues(alpha: 0.14),
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(data.ikon, color: data.warna, size: 24),
              ),
              SizedBox(width: sempit ? AppSpacing.s2 : AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.label,
                      maxLines: 2,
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
                    if (data.catatan != null)
                      Text(
                        data.catatan!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.labelSmall,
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
// 3. BAR PENCARIAN
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> saatBerubah;
  final ValueChanged<String> saatDikirim;
  final VoidCallback saatHapus;

  const _BarPencarian({
    required this.kontrol,
    required this.saatBerubah,
    required this.saatDikirim,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: saatBerubah,
      onSubmitted: saatDikirim,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama, alamat, atau No. HP pasien...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: saatHapus,
              ),
      ),
    );
  }
}

// =============================================================================
// 4. KARTU DATA (tabel / daftar + state + footer)
// =============================================================================

class _KartuData extends StatelessWidget {
  final PasienViewModel vm;
  final bool adaPencarian;
  final void Function(_Aksi aksi, PasienModel pasien) saatAksi;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatHapusPencarian;
  final VoidCallback saatTambah;
  final ValueChanged<int> saatPindahHalaman;

  const _KartuData({
    required this.vm,
    required this.adaPencarian,
    required this.saatAksi,
    required this.saatCobaLagi,
    required this.saatHapusPencarian,
    required this.saatTambah,
    required this.saatPindahHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator proses (memuat ulang / menghapus) tanpa menggeser tata letak
          SizedBox(
            height: 3,
            child: vm.sibuk ? const LinearProgressIndicator() : null,
          ),
          LayoutBuilder(
            builder: (context, c) => _isi(context, c.maxWidth),
          ),
          if (vm.daftar.isNotEmpty) ...[
            const Divider(),
            _Paginasi(vm: vm, saatPindah: saatPindahHalaman),
          ],
        ],
      ),
    );
  }

  Widget _isi(BuildContext context, double lebar) {
    // Pemuatan pertama -> skeleton berbentuk tabel / daftar
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      return _Kerangka(tabel: lebar >= _lebarMinTabel);
    }

    // Gagal memuat
    if (vm.adaError && vm.daftar.isEmpty) {
      return _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        saatTombol: saatCobaLagi,
        genting: true,
      );
    }

    // Kosong karena pencarian
    if (vm.daftar.isEmpty && adaPencarian) {
      return _KeadaanKosong(
        ikon: Icons.search_off_outlined,
        judul: 'Pasien tidak ditemukan',
        pesan: 'Tidak ada pasien yang cocok dengan kata kunci Anda. '
            'Periksa ejaan atau coba kata kunci lain.',
        teksTombol: 'Hapus Pencarian',
        ikonTombol: Icons.close,
        saatTombol: saatHapusPencarian,
      );
    }

    // Kosong karena belum ada data
    if (vm.daftar.isEmpty) {
      return _KeadaanKosong(
        ikon: Icons.people_outline,
        judul: 'Belum ada data pasien',
        pesan: 'Mulai dengan meregistrasi pasien pertama.',
        teksTombol: 'Registrasi Pasien',
        ikonTombol: Icons.add,
        saatTombol: saatTambah,
      );
    }

    if (lebar >= _lebarMinTabel) {
      return _TabelPasien(
        daftar: vm.daftar,
        tampilAlamat: lebar >= _lebarMinAlamat,
        saatAksi: saatAksi,
      );
    }
    return _DaftarPasien(daftar: vm.daftar, saatAksi: saatAksi);
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar lebar) - kolom berbasis flex agar selalu 100% lebar
// -----------------------------------------------------------------------------

Widget _susunBaris({
  required bool tampilAlamat,
  required Widget nama,
  required Widget usia,
  required Widget hp,
  required Widget darurat,
  required Widget alamat,
  required Widget aksi,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(flex: 3, child: nama),
      Expanded(flex: 2, child: usia),
      Expanded(flex: 2, child: hp),
      Expanded(flex: 3, child: darurat),
      if (tampilAlamat) Expanded(flex: 3, child: alamat),
      SizedBox(width: _lebarAksi, child: aksi),
    ],
  );
}

class _TabelPasien extends StatelessWidget {
  final List<PasienModel> daftar;
  final bool tampilAlamat;
  final void Function(_Aksi aksi, PasienModel pasien) saatAksi;

  const _TabelPasien({
    required this.daftar,
    required this.tampilAlamat,
    required this.saatAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaKepala = tema.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
    );

    Widget kepala(String teks, {TextAlign rata = TextAlign.start}) {
      return Padding(
        padding: const EdgeInsets.only(right: AppSpacing.s3),
        child: Text(teks, style: gayaKepala, textAlign: rata),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Baris judul kolom
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Semantics(
            header: true,
            child: _susunBaris(
              tampilAlamat: tampilAlamat,
              nama: kepala('PASIEN'),
              usia: kepala('USIA'),
              hp: kepala('NO. HP'),
              darurat: kepala('KONTAK DARURAT'),
              alamat: kepala('ALAMAT'),
              aksi: kepala('AKSI', rata: TextAlign.end),
            ),
          ),
        ),
        const Divider(),

        // ---- Baris data
        for (int i = 0; i < daftar.length; i++) ...[
          _BarisPasien(
            pasien: daftar[i],
            tampilAlamat: tampilAlamat,
            saatAksi: saatAksi,
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _BarisPasien extends StatelessWidget {
  final PasienModel pasien;
  final bool tampilAlamat;
  final void Function(_Aksi aksi, PasienModel pasien) saatAksi;

  const _BarisPasien({
    required this.pasien,
    required this.tampilAlamat,
    required this.saatAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? redup = tema.textTheme.bodySmall;
    const EdgeInsets jarakKanan = EdgeInsets.only(right: AppSpacing.s3);

    return InkWell(
      onTap: () => saatAksi(_Aksi.lihat, pasien),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        child: _susunBaris(
          tampilAlamat: tampilAlamat,

          // Identitas utama
          nama: Padding(
            padding: jarakKanan,
            child: Row(
              children: [
                _Avatar(nama: pasien.nama),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pasien.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text('ID ${pasien.id}', style: redup),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Usia + badge kelompok
          usia: Padding(
            padding: jarakKanan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LencanaUsia(lahir: pasien.tanggalLahir),
                const SizedBox(height: 2),
                Text(_teksTanggal(pasien.tanggalLahir), style: redup),
              ],
            ),
          ),

          // No. HP
          hp: Padding(
            padding: jarakKanan,
            child: Text(pasien.noHpPribadi, style: tema.textTheme.bodyMedium),
          ),

          // Kontak darurat
          darurat: Padding(
            padding: jarakKanan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pasien.namaKontakDarurat,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium,
                ),
                Text(
                  '${pasien.hubunganKontakDarurat} · ${pasien.noHpKontakDarurat}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: redup,
                ),
              ],
            ),
          ),

          // Alamat
          alamat: Padding(
            padding: jarakKanan,
            child: Text(
              pasien.alamat,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.bodyMedium,
            ),
          ),

          // Aksi: lihat, ubah, lainnya (rata kanan)
          aksi: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Lihat detail ${pasien.nama}',
                icon: const Icon(Icons.visibility_outlined),
                onPressed: () => saatAksi(_Aksi.lihat, pasien),
              ),
              IconButton(
                tooltip: 'Ubah data ${pasien.nama}',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => saatAksi(_Aksi.ubah, pasien),
              ),
              _MenuLainnya(pasien: pasien, saatAksi: saatAksi, lengkap: false),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DAFTAR KARTU (layar sempit)
// -----------------------------------------------------------------------------

class _DaftarPasien extends StatelessWidget {
  final List<PasienModel> daftar;
  final void Function(_Aksi aksi, PasienModel pasien) saatAksi;

  const _DaftarPasien({required this.daftar, required this.saatAksi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          InkWell(
            onTap: () => saatAksi(_Aksi.lihat, daftar[i]),
            child: Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.s4,
                top: AppSpacing.s3,
                bottom: AppSpacing.s3,
                right: AppSpacing.s1,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(nama: daftar[i].nama),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          daftar[i].nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.s1),
                        Wrap(
                          spacing: AppSpacing.s2,
                          runSpacing: AppSpacing.s1,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _LencanaUsia(lahir: daftar[i].tanggalLahir),
                            Text(
                              _teksTanggal(daftar[i].tanggalLahir),
                              style: tema.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s2),
                        _BarisInfo(
                          ikon: Icons.phone_outlined,
                          teks: daftar[i].noHpPribadi,
                        ),
                        _BarisInfo(
                          ikon: Icons.contact_emergency_outlined,
                          teks: '${daftar[i].namaKontakDarurat} '
                              '(${daftar[i].hubunganKontakDarurat})',
                        ),
                        _BarisInfo(
                          ikon: Icons.location_on_outlined,
                          teks: daftar[i].alamat,
                        ),
                      ],
                    ),
                  ),
                  _MenuLainnya(
                    pasien: daftar[i],
                    saatAksi: saatAksi,
                    lengkap: true,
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

class _BarisInfo extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _BarisInfo({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              teks,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// KOMPONEN KECIL
// -----------------------------------------------------------------------------

class _Avatar extends StatelessWidget {
  final String nama;

  const _Avatar({required this.nama});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 20,
        backgroundColor: skema.primaryContainer,
        foregroundColor: skema.onPrimaryContainer,
        child: Text(
          _inisial(nama),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Badge usia: "Dewasa · 27 th". Teks + warna, sehingga tetap terbaca
/// oleh pengguna buta warna.
class _LencanaUsia extends StatelessWidget {
  final DateTime lahir;

  const _LencanaUsia({required this.lahir});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;
    final _Kelompok k = _kelompokUsia(_hitungUmur(lahir));
    final Color warna = gelap ? k.warnaGelap : k.warnaTerang;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${k.label} · ${_teksUmur(lahir)}',
        maxLines: 1,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: warna,
        ),
      ),
    );
  }
}

/// Menu titik tiga. [lengkap] = true menambahkan "Lihat" dan "Ubah"
/// (dipakai di layar sempit yang tidak punya tombol terpisah).
class _MenuLainnya extends StatelessWidget {
  final PasienModel pasien;
  final void Function(_Aksi aksi, PasienModel pasien) saatAksi;
  final bool lengkap;

  const _MenuLainnya({
    required this.pasien,
    required this.saatAksi,
    required this.lengkap,
  });

  PopupMenuItem<_Aksi> _item(
    _Aksi nilai,
    IconData ikon,
    String teks, {
    Color? warna,
  }) {
    return PopupMenuItem<_Aksi>(
      value: nilai,
      child: Row(
        children: [
          Icon(ikon, size: 20, color: warna),
          const SizedBox(width: AppSpacing.s3),
          Text(teks, style: TextStyle(color: warna)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_Aksi>(
      tooltip: 'Opsi lainnya untuk ${pasien.nama}',
      icon: const Icon(Icons.more_vert),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      onSelected: (aksi) => saatAksi(aksi, pasien),
      itemBuilder: (context) => [
        if (lengkap) ...[
          _item(_Aksi.lihat, Icons.visibility_outlined, 'Lihat detail'),
          _item(_Aksi.ubah, Icons.edit_outlined, 'Ubah data'),
          const PopupMenuDivider(),
        ],
        _item(_Aksi.alergi, Icons.report_problem_outlined, 'Alergi pasien'),
        _item(_Aksi.riwayat, Icons.history, 'Riwayat pasien'),
        _item(_Aksi.kehamilan, Icons.pregnant_woman_outlined, 'Kehamilan'),
        const PopupMenuDivider(),
        _item(
          _Aksi.hapus,
          Icons.delete_outline,
          'Hapus',
          warna: AppColors.danger,
        ),
      ],
    );
  }
}

// =============================================================================
// 5. FOOTER & PAGINASI
// =============================================================================

class _Paginasi extends StatelessWidget {
  final PasienViewModel vm;
  final ValueChanged<int> saatPindah;

  const _Paginasi({required this.vm, required this.saatPindah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;

    // Tombol mati (redup) di batas halaman, atau saat proses berjalan.
    final bool bisaMundur = sekarang > 1 && !vm.sibuk;
    final bool bisaMaju = sekarang < terakhir && !vm.sibuk;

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
          Semantics(
            liveRegion: true,
            child: Text(
              'Halaman $sekarang dari $terakhir - Total ${_ribuan(vm.total)} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Halaman sebelumnya',
                icon: const Icon(Icons.chevron_left),
                onPressed: bisaMundur ? () => saatPindah(sekarang - 1) : null,
              ),
              IconButton(
                tooltip: 'Halaman berikutnya',
                icon: const Icon(Icons.chevron_right),
                onPressed: bisaMaju ? () => saatPindah(sekarang + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: KOSONG / ERROR / MEMUAT
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback saatTombol;
  final bool genting;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.saatTombol,
    this.genting = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna =
        genting ? tema.colorScheme.error : tema.colorScheme.primary;

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s10,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                Text(
                  judul,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  pesan,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.s5),
                genting
                    ? OutlinedButton.icon(
                        onPressed: saatTombol,
                        icon: Icon(ikonTombol),
                        label: Text(teksTombol),
                      )
                    : FilledButton.icon(
                        onPressed: saatTombol,
                        icon: Icon(ikonTombol),
                        label: Text(teksTombol),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader: bentuknya mengikuti tabel (layar lebar) atau daftar (sempit).
class _Kerangka extends StatefulWidget {
  final bool tabel;

  const _Kerangka({required this.tabel});

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _kedip =
      Tween<double>(begin: 0.4, end: 1).animate(_kontrol);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, double tinggi = 12}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
      ),
    );
  }

  Widget _baris() {
    final Widget avatar = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
    );

    if (!widget.tabel) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _batang(lebar: 160, tinggi: 14),
                  const SizedBox(height: AppSpacing.s2),
                  _batang(lebar: 110),
                  const SizedBox(height: AppSpacing.s2),
                  _batang(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                avatar,
                const SizedBox(width: AppSpacing.s3),
                Expanded(child: _batang(tinggi: 14)),
                const SizedBox(width: AppSpacing.s6),
              ],
            ),
          ),
          Expanded(flex: 2, child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s6),
            child: _batang(),
          )),
          Expanded(flex: 2, child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s6),
            child: _batang(),
          )),
          Expanded(flex: 3, child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s6),
            child: _batang(),
          )),
          const SizedBox(width: _lebarAksi),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Memuat data pasien',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: _kedip,
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                _baris(),
                if (i < 5) const Divider(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}