import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../services/staf/jadwal_kontrol_service.dart' show JadwalKontrol;
import '../../../view_models/staf/jadwal_kontrol_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: Jadwal Kontrol (Staf)  ->  route AppRoutes.stafJadwalKontrol
// =============================================================================
//
// Halaman hanya-baca (API: GET /staf/jadwal-kontrol, tanpa store/update/destroy).
// Staf memakainya untuk mengingatkan pasien yang akan / sudah lewat jadwal
// kontrolnya, lalu mendaftarkan kunjungan baru bila pasien datang.
//
// -----------------------------------------------------------------------------
// KONTRAK VIEW MODEL  (view_models/staf/jadwal_kontrol_view_model.dart)
// -----------------------------------------------------------------------------
// class JadwalKontrolViewModel extends BaseViewModel {
//   List<JadwalKontrol> daftar;             // isi halaman yang sedang dibuka
//   int  total;                             // total data sesuai filter
//   int  halamanSekarang, halamanTerakhir;
//   bool get adaHalamanBerikutnya;
//
//   int  jumlahTerlambat;                   // tanggal kontrol < hari ini
//   int  jumlahHariIni;                     // tanggal kontrol == hari ini
//   int  jumlahMingguIni;                   // 1..7 hari ke depan
//
//   String kataCari;                        // '' = tanpa pencarian
//   String filterStatus;                    // 'semua' | 'terlambat'
//                                           // | 'hari_ini' | 'mendatang'
//
//   Future<bool> muat({int halaman = 1});   // bungkus dengan jalankan()
//   Future<void> cariData(String kata);     // set kataCari, muat halaman 1
//   Future<void> ubahFilter(String status); // set filterStatus, muat halaman 1
//   Future<void> resetFilter();             // kataCari '' + 'semua', muat ulang
// }
//
// -----------------------------------------------------------------------------
// KONTRAK DATA  (services/staf/jadwal_kontrol_service.dart)
// -----------------------------------------------------------------------------
// Tidak ada model khusus. Satu baris = satu pemeriksaan yang memiliki
// `kontrol_berikutnya`, dibaca memakai model yang sudah ada dan dibungkus
// record `JadwalKontrol` (typedef di service):
//
//   jadwal.pemeriksaan  PemeriksaanModel  kontrolBerikutnya (tanggal kontrol)
//   jadwal.kunjungan    KunjunganModel    tanggal (tanggal pemeriksaan)
//   jadwal.pasien       PasienModel       id, nama, noHpPribadi
//   jadwal.bidan        PenggunaModel     nama (diperiksa_oleh)
//
// Diagnosa & data medis lain TIDAK dikirim API: tidak perlu tampil untuk staf.
// =============================================================================

/// Pintu masuk halaman. View model dibuat di sini sehingga halaman berdiri
/// sendiri (tidak perlu didaftarkan di main.dart) dan ikut dibuang saat
/// halaman ditutup.
class StafJadwalKontrolIndex extends StatelessWidget {
  const StafJadwalKontrolIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<JadwalKontrolViewModel>(
      create: (_) => JadwalKontrolViewModel(),
      child: const _HalamanJadwalKontrol(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Warna kartu KPI (pola pastel: latar transparan + ikon berwarna).
const Color _warnaSky = Color(0xFF0284C7); // sky-600     -> total / netral
const Color _warnaEmerald = Color(0xFF059669); // emerald-600 -> positif
const Color _warnaAmber = Color(0xFFD97706); // amber-600   -> peringatan

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const List<String> _namaHari = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// "Sen, 7 Des 2026"
String _tanggalLengkap(DateTime d) {
  return '${_namaHari[d.weekday - 1]}, ${d.day} ${_namaBulan[d.month - 1]} ${d.year}';
}

/// "7 Des 2026"
String _tanggalSingkat(DateTime d) {
  return '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';
}

/// Tanggal kontrol satu baris. API hanya mengirim pemeriksaan yang punya
/// `kontrol_berikutnya`, jadi nilainya selalu ada.
DateTime _tanggalKontrol(JadwalKontrol j) => j.pemeriksaan.kontrolBerikutnya!;

/// Selisih hari antara tanggal kontrol dan hari ini (negatif = sudah lewat).
int _selisihHari(DateTime tanggal) {
  final DateTime sekarang = DateTime.now();
  final DateTime hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
  final DateTime target = DateTime(tanggal.year, tanggal.month, tanggal.day);
  return target.difference(hariIni).inDays;
}

/// "Terlambat 3 hari" / "Hari ini" / "Besok" / "5 hari lagi"
String _teksSelisih(int selisih) {
  if (selisih < 0) {
    return 'Terlambat ${-selisih} hari';
  }
  if (selisih == 0) {
    return 'Hari ini';
  }
  if (selisih == 1) {
    return 'Besok';
  }
  return '$selisih hari lagi';
}

/// Status jadwal. Dibedakan lewat warna + ikon + teks (bukan warna saja).
enum _StatusJadwal { terlambat, hariIni, segera, terjadwal }

_StatusJadwal _statusDari(int selisih) {
  if (selisih < 0) {
    return _StatusJadwal.terlambat;
  }
  if (selisih == 0) {
    return _StatusJadwal.hariIni;
  }
  if (selisih <= 7) {
    return _StatusJadwal.segera;
  }
  return _StatusJadwal.terjadwal;
}

String _inisial(String nama) {
  final String bersih = nama.trim();
  return bersih.isEmpty ? '?' : bersih.substring(0, 1).toUpperCase();
}

bool _adaTeks(String? teks) => teks != null && teks.trim().isNotEmpty;

// ---- Aksi per baris ---------------------------------------------------------

void _lihatPasien(BuildContext context, JadwalKontrol j) {
  context.push(AppRoutes.toStafPasienShow(j.pasien.id.toString()));
}

void _daftarkanKunjungan(BuildContext context, JadwalKontrol j) {
  context.push(AppRoutes.toStafKunjunganCreate(pasienId: j.pasien.id.toString()));
}

Future<void> _salinNomor(BuildContext context, String nomor) async {
  await Clipboard.setData(ClipboardData(text: nomor));
  if (!context.mounted) {
    return;
  }
  Notifier.sukses(context, 'Nomor HP $nomor disalin.');
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanJadwalKontrol extends StatefulWidget {
  const _HalamanJadwalKontrol();

  @override
  State<_HalamanJadwalKontrol> createState() => _HalamanJadwalKontrolState();
}

class _HalamanJadwalKontrolState extends State<_HalamanJadwalKontrol> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _tundaCari;

  @override
  void initState() {
    super.initState();
    // Muat data setelah frame pertama supaya tidak memicu rebuild saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<JadwalKontrolViewModel>().muat();
    });
  }

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik,
  /// supaya server tidak dipanggil di setiap huruf.
  void _saatCariBerubah(String teks) {
    _tundaCari?.cancel();
    setState(() {}); // memperbarui tombol hapus (x) di kolom cari
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) {
        return;
      }
      context.read<JadwalKontrolViewModel>().cariData(teks.trim());
    });
  }

  void _kirimCariSekarang(String teks) {
    _tundaCari?.cancel();
    context.read<JadwalKontrolViewModel>().cariData(teks.trim());
  }

  void _hapusCari() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() {});
    context.read<JadwalKontrolViewModel>().cariData('');
  }

  void _resetSemua() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() {});
    context.read<JadwalKontrolViewModel>().resetFilter();
  }

  @override
  Widget build(BuildContext context) {
    final JadwalKontrolViewModel vm = context.watch<JadwalKontrolViewModel>();

    // Tarik ke bawah untuk memuat ulang (berguna di layar sentuh).
    return RefreshIndicator(
      onRefresh: () async {
        await vm.muat(halaman: vm.halamanSekarang);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          // Lebar 100% sesuai standar CRUD_DESIGN (tanpa maxWidth).
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KepalaHalaman(
                sibuk: vm.sedangMemuat,
                onMuatUlang: () => vm.muat(halaman: vm.halamanSekarang),
              ),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarFilter(
                vm: vm,
                kolomCari: _kolomCari,
                saatBerubah: _saatCariBerubah,
                saatKirim: _kirimCariSekarang,
                saatHapus: _hapusCari,
              ),
              const SizedBox(height: AppSpacing.s4),
              _AreaData(vm: vm, onReset: _resetSemua),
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

class _KepalaHalaman extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onMuatUlang;

  const _KepalaHalaman({required this.sibuk, required this.onMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Jadwal Kontrol', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau pasien yang dijadwalkan kontrol ulang, ingatkan mereka, '
          'lalu daftarkan kunjungan saat datang.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    // Data jadwal dibuat oleh bidan saat pemeriksaan, sehingga halaman ini
    // tidak punya tombol "+ Tambah". Aksi utama di kanan atas = muat ulang.
    final Widget tombol = FilledButton.icon(
      onPressed: sibuk ? null : onMuatUlang,
      icon: const Icon(Icons.refresh, size: 20),
      label: const Text('Muat ulang'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= Breakpoints.md) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: teks),
              const SizedBox(width: AppSpacing.s4),
              tombol,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            teks,
            const SizedBox(height: AppSpacing.s4),
            tombol,
          ],
        );
      },
    );
  }
}

// =============================================================================
// ZONA 2: KARTU KPI (ikon pastel di kiri, label + angka di kanan)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final JadwalKontrolViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final bool belumAda = vm.sedangMemuat && vm.daftar.isEmpty;
    String angka(int n) => belumAda ? '-' : n.toString();

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total jadwal',
        nilai: angka(vm.total),
        ikon: Icons.event_note_outlined,
        warna: _warnaSky,
      ),
      _KartuKpi(
        label: 'Kontrol hari ini',
        nilai: angka(vm.jumlahHariIni),
        ikon: Icons.event_available_outlined,
        warna: _warnaEmerald,
      ),
      _KartuKpi(
        label: 'Terlambat kontrol',
        nilai: angka(vm.jumlahTerlambat),
        ikon: Icons.event_busy_outlined,
        warna: _warnaAmber,
      ),
      _KartuKpi(
        label: '7 hari ke depan',
        nilai: angka(vm.jumlahMingguIni),
        ikon: Icons.date_range_outlined,
        warna: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // 4 kolom di layar lebar, 2 di tablet/HP, 1 di layar sangat sempit.
        final double lebar = constraints.maxWidth;
        final int kolom = lebar >= 900 ? 4 : (lebar >= 420 ? 2 : 1);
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
                color: warna.withValues(alpha: 0.14),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warna, size: 24),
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
                    style: tema.textTheme.headlineSmall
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
// ZONA 3: PENCARIAN + FILTER
// =============================================================================

class _BarFilter extends StatelessWidget {
  final JadwalKontrolViewModel vm;
  final TextEditingController kolomCari;
  final ValueChanged<String> saatBerubah;
  final ValueChanged<String> saatKirim;
  final VoidCallback saatHapus;

  const _BarFilter({
    required this.vm,
    required this.kolomCari,
    required this.saatBerubah,
    required this.saatKirim,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: kolomCari,
      textInputAction: TextInputAction.search,
      onChanged: saatBerubah,
      onSubmitted: saatKirim,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau nomor HP...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kolomCari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: saatHapus,
              ),
      ),
    );

    Widget filter(double? lebar) {
      return DropdownMenu<String>(
        // key: dibangun ulang saat filter di-reset dari luar.
        key: ValueKey<String>(vm.filterStatus),
        initialSelection: vm.filterStatus,
        width: lebar,
        expandedInsets: lebar == null ? EdgeInsets.zero : null,
        requestFocusOnTap: false,
        leadingIcon: const Icon(Icons.filter_list),
        dropdownMenuEntries: const [
          DropdownMenuEntry<String>(value: 'semua', label: 'Semua status'),
          DropdownMenuEntry<String>(value: 'terlambat', label: 'Terlambat'),
          DropdownMenuEntry<String>(value: 'hari_ini', label: 'Hari ini'),
          DropdownMenuEntry<String>(value: 'mendatang', label: 'Mendatang'),
        ],
        onSelected: (nilai) {
          if (nilai != null) {
            vm.ubahFilter(nilai);
          }
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= Breakpoints.md) {
          return Row(
            children: [
              Expanded(child: cari),
              const SizedBox(width: AppSpacing.s3),
              filter(240),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cari,
            const SizedBox(height: AppSpacing.s3),
            filter(null),
          ],
        );
      },
    );
  }
}

// =============================================================================
// ZONA 4 + 5: DATA (tabel / kartu) + FOOTER PAGINASI
// =============================================================================

class _AreaData extends StatelessWidget {
  final JadwalKontrolViewModel vm;
  final VoidCallback onReset;

  const _AreaData({required this.vm, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool filterAktif = vm.kataCari.isNotEmpty || vm.filterStatus != 'semua';

    Widget isi;
    bool tampilkanFooter = false;

    if (vm.sedangMemuat) {
      isi = const _KerangkaMemuat();
    } else if (vm.adaError) {
      isi = _StateError(
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        jaringan: vm.error?.masalahJaringan ?? false,
        onCobaLagi: () => vm.muat(halaman: vm.halamanSekarang),
      );
    } else if (vm.daftar.isEmpty) {
      isi = _StateKosong(filterAktif: filterAktif, onReset: onReset);
    } else {
      tampilkanFooter = true;
      isi = LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            return _TabelJadwal(data: vm.daftar);
          }
          return _DaftarKartu(data: vm.daftar);
        },
      );
    }

    // Material + clip: sudut membulat, garis tepi, dan efek sentuh (InkWell)
    // tetap rapi di dalam kartu pembungkus yang selalu selebar 100%.
    return Material(
      color: tema.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          if (tampilkanFooter) _FooterPaginasi(vm: vm),
        ],
      ),
    );
  }
}

// ---- Tabel (layar >= 720 dp) -------------------------------------------------

// Perbandingan lebar kolom. Kolom Aksi lebarnya tetap & rata kanan.
const int _fPasien = 30;
const int _fHp = 20;
const int _fKontrol = 26;
const int _fTerakhir = 24;
const int _fStatus = 18;
const double _lebarAksi = 104;

class _TabelJadwal extends StatelessWidget {
  final List<JadwalKontrol> data;

  const _TabelJadwal({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaHead = tema.textTheme.labelMedium
        ?.copyWith(fontWeight: FontWeight.w600);

    Widget head(String teks, int flex) {
      return Expanded(
        flex: flex,
        child: Text(teks, style: gayaHead, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
    }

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
              head('Pasien', _fPasien),
              head('Nomor HP', _fHp),
              head('Tanggal kontrol', _fKontrol),
              head('Pemeriksaan terakhir', _fTerakhir),
              head('Status', _fStatus),
              SizedBox(
                width: _lebarAksi,
                child: Text('Aksi', style: gayaHead, textAlign: TextAlign.right),
              ),
            ],
          ),
        ),
        for (final j in data) _BarisTabel(jadwal: j),
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final JadwalKontrol jadwal;

  const _BarisTabel({required this.jadwal});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int selisih = _selisihHari(_tanggalKontrol(jadwal));
    final _StatusJadwal status = _statusDari(selisih);

    return InkWell(
      onTap: () => _lihatPasien(context, jadwal),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: tema.colorScheme.outlineVariant),
          ),
        ),
        child: Row(
          children: [
            // Kolom 1: identitas utama
            Expanded(
              flex: _fPasien,
              child: Row(
                children: [
                  _Avatar(nama: jadwal.pasien.nama),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Text(
                      jadwal.pasien.nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
            // Kolom 2: kontak
            Expanded(
              flex: _fHp,
              child: Text(
                _adaTeks(jadwal.pasien.noHpPribadi) ? jadwal.pasien.noHpPribadi : '-',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Kolom 3: tanggal kontrol + jarak hari
            Expanded(
              flex: _fKontrol,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_tanggalLengkap(_tanggalKontrol(jadwal))),
                  Text(_teksSelisih(selisih), style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            // Kolom 4: keterangan tambahan
            Expanded(
              flex: _fTerakhir,
              child: _InfoPemeriksaan(jadwal: jadwal),
            ),
            // Kolom 5: status
            Expanded(
              flex: _fStatus,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _LencanaStatus(status: status),
              ),
            ),
            // Kolom 6: aksi (rata kanan)
            SizedBox(
              width: _lebarAksi,
              child: Align(
                alignment: Alignment.centerRight,
                child: _AksiBaris(jadwal: jadwal),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Daftar kartu (layar sempit) --------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<JadwalKontrol> data;

  const _DaftarKartu({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < data.length; i++)
          _KartuJadwal(jadwal: data[i], garisAtas: i > 0),
      ],
    );
  }
}

class _KartuJadwal extends StatelessWidget {
  final JadwalKontrol jadwal;
  final bool garisAtas;

  const _KartuJadwal({required this.jadwal, required this.garisAtas});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int selisih = _selisihHari(_tanggalKontrol(jadwal));
    final _StatusJadwal status = _statusDari(selisih);

    return InkWell(
      onTap: () => _lihatPasien(context, jadwal),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          border: garisAtas
              ? Border(top: BorderSide(color: tema.colorScheme.outlineVariant))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(nama: jadwal.pasien.nama),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        jadwal.pasien.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text(
                        _adaTeks(jadwal.pasien.noHpPribadi) ? jadwal.pasien.noHpPribadi : 'Nomor HP belum ada',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _AksiBaris(jadwal: jadwal),
              ],
            ),
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _LencanaStatus(status: status),
                Text(
                  '${_tanggalLengkap(_tanggalKontrol(jadwal))} (${_teksSelisih(selisih).toLowerCase()})',
                  style: tema.textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            _InfoPemeriksaan(jadwal: jadwal),
          ],
        ),
      ),
    );
  }
}

// ---- Potongan kecil yang dipakai tabel & kartu ------------------------------

class _Avatar extends StatelessWidget {
  final String nama;

  const _Avatar({required this.nama});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 18,
        backgroundColor: skema.primaryContainer,
        foregroundColor: skema.onPrimaryContainer,
        child: Text(
          _inisial(nama),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// "Pemeriksaan terakhir" -> tanggal + nama bidan (bila ada).
class _InfoPemeriksaan extends StatelessWidget {
  final JadwalKontrol jadwal;

  const _InfoPemeriksaan({required this.jadwal});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final DateTime? tgl = jadwal.kunjungan.tanggal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tgl == null ? '-' : _tanggalSingkat(tgl)),
        if (_adaTeks(jadwal.bidan.nama))
          Text(
            'oleh ${jadwal.bidan.nama}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodySmall,
          ),
      ],
    );
  }
}

/// Badge status: ikon + teks + warna.
class _LencanaStatus extends StatelessWidget {
  final _StatusJadwal status;

  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;

    late final String label;
    late final IconData ikon;
    late final Color dasar;

    switch (status) {
      case _StatusJadwal.terlambat:
        label = 'Terlambat';
        ikon = Icons.error_outline;
        dasar = AppColors.danger;
        break;
      case _StatusJadwal.hariIni:
        label = 'Hari ini';
        ikon = Icons.check_circle_outline;
        dasar = AppColors.success;
        break;
      case _StatusJadwal.segera:
        label = 'Dalam 7 hari';
        ikon = Icons.schedule;
        dasar = _warnaAmber;
        break;
      case _StatusJadwal.terjadwal:
        label = 'Terjadwal';
        ikon = Icons.event_outlined;
        dasar = AppColors.slate[500]!;
        break;
    }

    // Teks digelapkan (mode terang) / dicerahkan (mode gelap) agar kontras terbaca.
    final Color warnaTeks =
        Color.lerp(dasar, gelap ? Colors.white : Colors.black, 0.35)!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: dasar.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warnaTeks),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warnaTeks,
            ),
          ),
        ],
      ),
    );
  }
}

enum _MenuLain { daftarkan, salinHp }

/// Kolom Aksi: mata (lihat pasien) + titik tiga (aksi lain).
/// Tidak ada pensil/hapus karena jadwal kontrol tidak bisa diubah oleh staf.
class _AksiBaris extends StatelessWidget {
  final JadwalKontrol jadwal;

  const _AksiBaris({required this.jadwal});

  @override
  Widget build(BuildContext context) {
    final bool punyaHp = _adaTeks(jadwal.pasien.noHpPribadi);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat pasien',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => _lihatPasien(context, jadwal),
        ),
        PopupMenuButton<_MenuLain>(
          tooltip: 'Aksi lainnya',
          icon: const Icon(Icons.more_vert),
          onSelected: (pilihan) {
            switch (pilihan) {
              case _MenuLain.daftarkan:
                _daftarkanKunjungan(context, jadwal);
                break;
              case _MenuLain.salinHp:
                _salinNomor(context, jadwal.pasien.noHpPribadi.trim());
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem<_MenuLain>(
              value: _MenuLain.daftarkan,
              child: ListTile(
                leading: Icon(Icons.how_to_reg_outlined),
                title: Text('Daftarkan kunjungan'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem<_MenuLain>(
              value: _MenuLain.salinHp,
              enabled: punyaHp,
              child: const ListTile(
                leading: Icon(Icons.content_copy_outlined),
                title: Text('Salin nomor HP'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// FOOTER PAGINASI
// =============================================================================

class _FooterPaginasi extends StatelessWidget {
  final JadwalKontrolViewModel vm;

  const _FooterPaginasi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool bisaMundur = vm.halamanSekarang > 1;
    final bool bisaMaju = vm.adaHalamanBerikutnya;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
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
                ? () => vm.muat(halaman: vm.halamanSekarang - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju
                ? () => vm.muat(halaman: vm.halamanSekarang + 1)
                : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: MEMUAT / KOSONG / ERROR
// =============================================================================

/// Kerangka (skeleton) berbentuk baris tabel, selebar 100%.
class _KerangkaMemuat extends StatelessWidget {
  const _KerangkaMemuat();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    Widget batang(double? lebar, {double tinggi = 12}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    return Semantics(
      label: 'Memuat data jadwal kontrol',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool lebar = constraints.maxWidth >= 720;

            return Column(
              children: [
                for (int i = 0; i < 6; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s4,
                      vertical: AppSpacing.s4,
                    ),
                    decoration: BoxDecoration(
                      border: i == 0
                          ? null
                          : Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
                    ),
                    child: lebar
                        ? Row(
                            children: [
                              Expanded(flex: _fPasien, child: Align(alignment: Alignment.centerLeft, child: batang(140))),
                              Expanded(flex: _fHp, child: Align(alignment: Alignment.centerLeft, child: batang(96))),
                              Expanded(flex: _fKontrol, child: Align(alignment: Alignment.centerLeft, child: batang(120))),
                              Expanded(flex: _fTerakhir, child: Align(alignment: Alignment.centerLeft, child: batang(100))),
                              Expanded(flex: _fStatus, child: Align(alignment: Alignment.centerLeft, child: batang(72, tinggi: 22))),
                              SizedBox(width: _lebarAksi, child: Align(alignment: Alignment.centerRight, child: batang(64, tinggi: 22))),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              batang(160, tinggi: 14),
                              const SizedBox(height: AppSpacing.s3),
                              batang(double.infinity),
                              const SizedBox(height: AppSpacing.s2),
                              batang(120),
                            ],
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StateKosong extends StatelessWidget {
  final bool filterAktif;
  final VoidCallback onReset;

  const _StateKosong({required this.filterAktif, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String judul =
        filterAktif ? 'Tidak ada jadwal yang cocok' : 'Belum ada jadwal kontrol';
    final String pesan = filterAktif
        ? 'Coba kata kunci lain atau ubah filter status.'
        : 'Jadwal muncul di sini setelah bidan menentukan tanggal kontrol '
            'berikutnya saat memeriksa pasien.';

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
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  borderRadius: AppRadius.xxlAll,
                ),
                child: Icon(
                  filterAktif ? Icons.search_off : Icons.event_available_outlined,
                  size: 32,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              if (filterAktif) ...[
                const SizedBox(height: AppSpacing.s4),
                OutlinedButton.icon(
                  onPressed: onReset,
                  icon: const Icon(Icons.restart_alt, size: 20),
                  label: const Text('Reset pencarian'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StateError extends StatelessWidget {
  final String pesan;
  final bool jaringan;
  final VoidCallback onCobaLagi;

  const _StateError({
    required this.pesan,
    required this.jaringan,
    required this.onCobaLagi,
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
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.12),
                  borderRadius: AppRadius.xxlAll,
                ),
                child: Icon(
                  jaringan ? Icons.cloud_off_outlined : Icons.error_outline,
                  size: 32,
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                jaringan ? 'Tidak ada koneksi' : 'Data gagal dimuat',
                style: tema.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              FilledButton.icon(
                onPressed: onCobaLagi,
                icon: const Icon(Icons.refresh, size: 20),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}