import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/antrian_view_model.dart';

/// Halaman Antrian (peran Staf)  ->  GET /api/staf/antrian
///
/// Dipakai oleh ShellRoute staf (StafLayout), jadi file ini TIDAK membuat
/// Scaffold / AppBar sendiri.
///
/// -----------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (view_models/staf/antrian_view_model.dart)
/// -----------------------------------------------------------------------------
/// Halaman ini hanya MEMBACA & MEMANGGIL anggota di bawah. Selama VM
/// menyediakan anggota ini, view tidak perlu diubah.
///
///   class AntrianItem {
///     final String id;               // kunjungan.id (dipakai untuk navigasi)
///     final int noAntrian;           // kunjungan.no_antrian
///     final String namaPasien;       // pasien.nama
///     final String? noHp;            // pasien.no_hp_pribadi
///     final DateTime tanggal;        // kunjungan.tanggal
///     final String status;           // menunggu|dipanggil|diperiksa|selesai|batal
///     final DateTime? waktuDipanggil;
///     final DateTime? waktuSelesai;
///   }
///
///   class AntrianViewModel extends BaseViewModel {
///     // data
///     List<AntrianItem> daftar;
///     int jumlahTotal, jumlahMenunggu, jumlahDilayani, jumlahSelesai; // KPI
///     int halamanSekarang, halamanTerakhir, total;                    // paginasi
///     // filter aktif
///     String cari;          // '' = tanpa pencarian
///     String? status;       // null = semua status
///     DateTime tanggal;     // bawaan: hari ini
///     // aksi (semuanya memuat ulang data; halaman kembali ke 1 untuk filter)
///     Future<void> muat();
///     Future<void> keHalaman(int halaman);
///     Future<void> ubahCari(String teks);
///     Future<void> ubahStatus(String? status);
///     Future<void> ubahTanggal(DateTime tanggal);
///   }
///
/// Dari BaseViewModel dipakai: sedangMemuat, sibuk, adaError, pesanError.
///
/// Catatan: view model dibuat di sini (ChangeNotifierProvider lokal) supaya
/// halaman berdiri sendiri dan VM ikut dibuang saat halaman ditutup.
/// Jika VM sudah didaftarkan global di main.dart, ganti dengan context.watch saja.
class StafAntrianIndex extends StatelessWidget {
  const StafAntrianIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AntrianViewModel>(
      create: (_) => AntrianViewModel()..muat(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Antrian adalah data "hidup": diperbarui otomatis agar tidak basi.
const Duration _jedaMuatOtomatis = Duration(seconds: 30);

/// Jeda ketik sebelum pencarian dikirim ke server.
const Duration _jedaCari = Duration(milliseconds: 400);

/// Lebar kolom AKSI = 3 tombol x 48 dp (target sentuh minimum).
const double _lebarAksi = 144;

/// Lebar kolom NO. ANTRIAN (tetap, supaya judul kolom tidak terpotong dan
/// badge nomor tidak melebar mengikuti kolom).
const double _lebarNomor = 112;

/// Lebar kartu minimum agar tabel muat; di bawahnya tampil sebagai daftar kartu.
const double _lebarMinimalTabel = 760;

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _tanggalPanjang(DateTime d) => '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';

String _jam(DateTime d) {
  final String jam = d.hour.toString().padLeft(2, '0');
  final String menit = d.minute.toString().padLeft(2, '0');
  return '$jam:$menit';
}

bool _hariIni(DateTime d) {
  final DateTime sekarang = DateTime.now();
  return d.year == sekarang.year &&
      d.month == sekarang.month &&
      d.day == sekarang.day;
}

/// Kunjungan yang sudah selesai / batal tidak boleh diubah lagi.
bool _bisaDiubah(String status) {
  return status == 'menunggu' || status == 'dipanggil' || status == 'diperiksa';
}

/// Warna teks yang lebih gelap dari warna dasar (agar kontras di atas latar pucat).
Color _gelap(Color warna) {
  return HSLColor.fromColor(warna).withLightness(0.26).toColor();
}

// ---- Gaya tiap status. Status TIDAK hanya dibedakan warna: ada ikon + teks.

class _GayaStatus {
  final String label;
  final IconData ikon;
  final Color warna;
  const _GayaStatus(this.label, this.ikon, this.warna);
}

_GayaStatus _gayaStatus(String status) {
  switch (status) {
    case 'menunggu':
      return _GayaStatus('Menunggu', Icons.hourglass_top_rounded, AppColors.warning);
    case 'dipanggil':
      return _GayaStatus('Dipanggil', Icons.campaign_outlined, AppColors.info);
    case 'diperiksa':
      return _GayaStatus('Diperiksa', Icons.medical_services_outlined, AppColors.pink[600]!);
    case 'selesai':
      return _GayaStatus('Selesai', Icons.check_circle_outline, AppColors.success);
    case 'batal':
      return _GayaStatus('Batal', Icons.cancel_outlined, AppColors.danger);
    default:
      return _GayaStatus(status.isEmpty ? '-' : status, Icons.help_outline, AppColors.slate[500]!);
  }
}

/// Pilihan filter status: (nilai untuk API, tulisan di chip).
const List<(String?, String)> _pilihanStatus = [
  (null, 'Semua'),
  ('menunggu', 'Menunggu'),
  ('dipanggil', 'Dipanggil'),
  ('diperiksa', 'Diperiksa'),
  ('selesai', 'Selesai'),
  ('batal', 'Batal'),
];

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _cariCtrl = TextEditingController();
  Timer? _tundaCari;
  Timer? _muatOtomatis;

  @override
  void initState() {
    super.initState();

    // Muat ulang berkala, tetapi lewati jika sedang ada proses berjalan.
    _muatOtomatis = Timer.periodic(_jedaMuatOtomatis, (_) {
      if (!mounted) {
        return;
      }
      final AntrianViewModel vm = context.read<AntrianViewModel>();
      if (!vm.sibuk) {
        vm.muat();
      }
    });
  }

  @override
  void dispose() {
    _tundaCari?.cancel();
    _muatOtomatis?.cancel();
    _cariCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatMengetik(String teks) {
    _tundaCari?.cancel();
    _tundaCari = Timer(_jedaCari, () {
      if (!mounted) {
        return;
      }
      context.read<AntrianViewModel>().ubahCari(teks.trim());
    });
  }

  void _saatKirimCari(String teks) {
    _tundaCari?.cancel();
    context.read<AntrianViewModel>().ubahCari(teks.trim());
  }

  void _hapusCari() {
    _tundaCari?.cancel();
    _cariCtrl.clear();
    context.read<AntrianViewModel>().ubahCari('');
  }

  Future<void> _pilihTanggal(AntrianViewModel vm) async {
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: vm.tanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Pilih tanggal antrian',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil == null || !mounted) {
      return;
    }
    vm.ubahTanggal(hasil);
  }

  void _resetFilter(AntrianViewModel vm) {
    _tundaCari?.cancel();
    _cariCtrl.clear();
    vm.ubahCari('');
    vm.ubahStatus(null);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AntrianViewModel vm = context.watch<AntrianViewModel>();

    // Tarik ke bawah untuk memuat ulang (kebiasaan pengguna ponsel).
    return RefreshIndicator(
      onRefresh: () => vm.muat(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Zona 1: judul + aksi utama
              const _Header(),
              const SizedBox(height: AppSpacing.s6),

              // Zona 2: kartu ringkasan (KPI)
              _BarisRingkasan(vm: vm),
              const SizedBox(height: AppSpacing.s6),

              // Zona 3: pencarian + filter
              _buatBarFilter(vm),
              const SizedBox(height: AppSpacing.s4),

              // Zona 4 + 5: tabel + footer paginasi
              _KartuTabel(vm: vm, saatResetFilter: () => _resetFilter(vm)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buatBarFilter(AntrianViewModel vm) {
    final bool lebar = !context.isMobile;
    final skema = Theme.of(context).colorScheme;

    final Widget kolomCari = TextField(
      controller: _cariCtrl,
      textInputAction: TextInputAction.search,
      onChanged: _saatMengetik,
      onSubmitted: _saatKirimCari,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau no. antrian...',
        prefixIcon: const Icon(Icons.search),
        // Tombol hapus hanya muncul jika ada isi.
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _cariCtrl,
          builder: (context, nilai, _) {
            if (nilai.text.isEmpty) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: 'Hapus pencarian',
              icon: const Icon(Icons.close),
              onPressed: _hapusCari,
            );
          },
        ),
      ),
    );

    final Widget tombolTanggal = OutlinedButton.icon(
      onPressed: () => _pilihTanggal(vm),
      icon: const Icon(Icons.calendar_today_outlined, size: 18),
      label: Text(
        _hariIni(vm.tanggal) ? 'Hari ini, ${_tanggalPanjang(vm.tanggal)}' : _tanggalPanjang(vm.tanggal),
        overflow: TextOverflow.ellipsis,
      ),
    );

    final Widget tombolMuatUlang = IconButton.outlined(
      tooltip: 'Muat ulang antrian',
      onPressed: vm.sedangMemuat ? null : () => vm.muat(),
      icon: const Icon(Icons.refresh),
    );

    final Widget chipStatus = SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _pilihanStatus.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s2),
        itemBuilder: (context, i) {
          final (String? nilai, String teks) = _pilihanStatus[i];
          final bool dipilih = vm.status == nilai;
          return Center(
            child: ChoiceChip(
              label: Text(teks),
              selected: dipilih,
              // Pilihan aktif TIDAK hanya dibedakan warna: ada tanda centang,
              // garis tepi pink, dan teks lebih tebal. (Satu centang saja:
              // bawaan ChoiceChip, bukan avatar tambahan.)
              showCheckmark: true,
              checkmarkColor: skema.onPrimaryContainer,
              selectedColor: skema.primaryContainer,
              side: BorderSide(
                color: dipilih ? skema.primary : skema.outlineVariant,
              ),
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: dipilih ? FontWeight.w700 : FontWeight.w500,
                color: dipilih ? skema.onPrimaryContainer : skema.onSurface,
              ),
              onSelected: (_) => vm.ubahStatus(nilai),
            ),
          );
        },
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (lebar)
          Row(
            children: [
              Expanded(child: kolomCari),
              const SizedBox(width: AppSpacing.s3),
              tombolTanggal,
              const SizedBox(width: AppSpacing.s2),
              tombolMuatUlang,
            ],
          )
        else ...[
          kolomCari,
          const SizedBox(height: AppSpacing.s3),
          Row(
            children: [
              Expanded(child: tombolTanggal),
              const SizedBox(width: AppSpacing.s2),
              tombolMuatUlang,
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.s3),
        chipStatus,
      ],
    );
  }
}

// =============================================================================
// ZONA 1: HEADER
// =============================================================================

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Antrian', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau urutan pasien yang menunggu, dipanggil, dan selesai dilayani.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombol = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: () => context.go(AppRoutes.stafAntrianLayar),
          icon: const Icon(Icons.tv_outlined, size: 18),
          label: const Text('Layar Antrian'),
        ),
        FilledButton.icon(
          onPressed: () => context.go(AppRoutes.stafKunjunganCreate),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Daftarkan Kunjungan'),
        ),
      ],
    );

    // Layar lebar: judul kiri, tombol kanan. Layar sempit: ditumpuk.
    if (!context.isMobile) {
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
  }
}

// =============================================================================
// ZONA 2: KARTU RINGKASAN (KPI)
// =============================================================================

// Pastel sesuai CRUD_DESIGN.md (sky / emerald / amber / pink).
const Color _skyLatar = Color(0xFFE0F2FE);
const Color _skyIkon = Color(0xFF0284C7);
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _emeraldIkon = Color(0xFF059669);
const Color _amberLatar = Color(0xFFFEF3C7);
const Color _amberIkon = Color(0xFFD97706);

class _BarisRingkasan extends StatelessWidget {
  final AntrianViewModel vm;

  const _BarisRingkasan({required this.vm});

  @override
  Widget build(BuildContext context) {
    // Sebelum data pertama datang, tampilkan "-" (bukan angka 0 yang menyesatkan).
    final bool belumAdaData = vm.sedangMemuat && vm.daftar.isEmpty;
    String nilai(int angka) => belumAdaData ? '-' : '$angka';

    final List<_KartuRingkasan> kartu = [
      _KartuRingkasan(
        ikon: Icons.format_list_numbered,
        label: 'Total Antrian',
        nilai: nilai(vm.jumlahTotal),
        latar: _skyLatar,
        warnaIkon: _skyIkon,
      ),
      _KartuRingkasan(
        ikon: Icons.check_circle_outline,
        label: 'Selesai',
        nilai: nilai(vm.jumlahSelesai),
        latar: _emeraldLatar,
        warnaIkon: _emeraldIkon,
      ),
      _KartuRingkasan(
        ikon: Icons.hourglass_top_rounded,
        label: 'Menunggu',
        nilai: nilai(vm.jumlahMenunggu),
        latar: _amberLatar,
        warnaIkon: _amberIkon,
      ),
      _KartuRingkasan(
        ikon: Icons.medical_services_outlined,
        label: 'Sedang Dilayani',
        nilai: nilai(vm.jumlahDilayani),
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // 4 kolom di layar lebar, 2 kolom di ponsel, 1 kolom di layar sangat sempit.
        final double lebar = constraints.maxWidth;
        final int kolom = lebar >= 900 ? 4 : (lebar >= 360 ? 2 : 1);
        const double jarak = AppSpacing.s3;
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

/// Kartu KPI: kotak ikon pastel di kiri, label kecil di atas, angka tebal di bawah.
class _KartuRingkasan extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final Color latar;
  final Color warnaIkon;

  const _KartuRingkasan({
    required this.ikon,
    required this.label,
    required this.nilai,
    required this.latar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Pembaca layar membaca satu kalimat utuh, bukan potongan-potongan.
    return Semantics(
      container: true,
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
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
              decoration: BoxDecoration(color: latar, borderRadius: AppRadius.lgAll),
              child: Icon(ikon, color: warnaIkon, size: 24),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall,
                  ),
                  Text(
                    nilai,
                    style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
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
// ZONA 4 + 5: KARTU TABEL (isi + footer)
// =============================================================================

class _KartuTabel extends StatelessWidget {
  final AntrianViewModel vm;
  final VoidCallback saatResetFilter;

  const _KartuTabel({required this.vm, required this.saatResetFilter});

  bool get _filterAktif => vm.cari.isNotEmpty || vm.status != null;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity, // wajib full width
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
          // Garis kemajuan tipis saat memuat ulang. Tingginya tetap (2 dp)
          // supaya tabel tidak bergeser ketika muncul / hilang.
          SizedBox(
            height: 2,
            child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                ? const LinearProgressIndicator(minHeight: 2)
                : null,
          ),

          // Gagal memperbarui, tetapi data lama masih ada: tampilkan peringatan ringan.
          if (vm.adaError && vm.daftar.isNotEmpty) _SpanduPeringatan(vm: vm),

          _buatIsi(context),

          if (vm.daftar.isNotEmpty) _FooterPaginasi(vm: vm),
        ],
      ),
    );
  }

  Widget _buatIsi(BuildContext context) {
    // 1) Memuat pertama kali -> skeleton berbentuk tabel
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      return const _Skeleton();
    }

    // 2) Gagal & belum ada data -> pesan + tombol coba lagi
    if (vm.adaError && vm.daftar.isEmpty) {
      return _Keadaan(
        ikon: Icons.cloud_off_outlined,
        judul: 'Antrian gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        tombol: FilledButton.icon(
          onPressed: () => vm.muat(),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Coba Lagi'),
        ),
      );
    }

    // 3) Kosong -> jelaskan penyebab & beri jalan keluar
    if (vm.daftar.isEmpty) {
      if (_filterAktif) {
        return _Keadaan(
          ikon: Icons.search_off,
          judul: 'Tidak ada antrian yang cocok',
          pesan: 'Coba ubah kata kunci atau pilihan status.',
          tombol: OutlinedButton.icon(
            onPressed: saatResetFilter,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
            label: const Text('Reset Filter'),
          ),
        );
      }
      return _Keadaan(
        ikon: Icons.event_available_outlined,
        judul: _hariIni(vm.tanggal)
            ? 'Belum ada antrian hari ini'
            : 'Tidak ada antrian pada ${_tanggalPanjang(vm.tanggal)}',
        pesan: 'Antrian terbentuk otomatis saat kunjungan pasien didaftarkan.',
        tombol: FilledButton.icon(
          onPressed: () => context.go(AppRoutes.stafKunjunganCreate),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Daftarkan Kunjungan'),
        ),
      );
    }

    // 4) Ada data -> tabel (lebar) atau daftar kartu (sempit).
    //    Pilihan memakai lebar KARTU ini, bukan lebar layar, karena sidebar
    //    ikut memakan ruang di layar lebar.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _lebarMinimalTabel) {
          return _TabelAntrian(daftar: vm.daftar);
        }
        return _DaftarKartu(daftar: vm.daftar);
      },
    );
  }
}

// ---- Spanduk peringatan (refresh gagal, data lama tetap tampil)

class _SpanduPeringatan extends StatelessWidget {
  final AntrianViewModel vm;

  const _SpanduPeringatan({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      color: _amberLatar,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s4, vertical: AppSpacing.s2),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: _gelap(AppColors.warning), size: 20),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              'Gagal memperbarui. Menampilkan data terakhir. ${vm.pesanError ?? ''}',
              style: tema.textTheme.bodySmall?.copyWith(color: _gelap(AppColors.warning)),
            ),
          ),
          TextButton(
            onPressed: () => vm.muat(),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// TABEL (layar lebar)
// =============================================================================

/// Tabel dibuat dari Row + Expanded (bukan DataTable) karena DataTable tidak
/// bisa dipaksa melebar 100%. Dengan flex, kolom terbagi proporsional dan kolom
/// AKSI selalu menempel di tepi kanan.
class _TabelAntrian extends StatelessWidget {
  final List<AntrianItem> daftar;

  const _TabelAntrian({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaKepala = tema.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
    );

    Widget kepala(String teks) => Text(teks, style: gayaKepala);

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
          child: Row(
            children: [
              SizedBox(width: _lebarNomor, child: kepala('NO. ANTRIAN')),
              Expanded(flex: 4, child: kepala('PASIEN')),
              Expanded(flex: 3, child: kepala('NO. HP')),
              Expanded(flex: 3, child: kepala('WAKTU')),
              Expanded(flex: 3, child: kepala('STATUS')),
              SizedBox(
                width: _lebarAksi,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    // Sejajar dengan ikon titik tiga di bawahnya.
                    padding: const EdgeInsets.only(right: AppSpacing.s3),
                    child: kepala('AKSI'),
                  ),
                ),
              ),
            ],
          ),
        ),

        // ---- Baris data
        for (final item in daftar) _BarisTabel(item: item),
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final AntrianItem item;

  const _BarisTabel({required this.item});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Seluruh baris bisa ditekan -> area sentuh besar (hukum Fitts).
    return InkWell(
      onTap: () => context.go(AppRoutes.toStafKunjunganShow(item.id)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: tema.colorScheme.outlineVariant)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _lebarNomor,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _NomorAntrian(nomor: item.noAntrian),
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.s3),
                child: Text(
                  item.namaPasien,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                (item.noHp == null || item.noHp!.isEmpty) ? '-' : item.noHp!,
                style: tema.textTheme.bodyMedium,
              ),
            ),
            Expanded(flex: 3, child: _TeksWaktu(item: item)),
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _BadgeStatus(status: item.status),
              ),
            ),
            SizedBox(width: _lebarAksi, child: _TombolAksi(item: item)),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// DAFTAR KARTU (layar sempit / ponsel)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<AntrianItem> daftar;

  const _DaftarKartu({required this.daftar});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s3),
      child: Column(
        children: [
          for (int i = 0; i < daftar.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.s3),
            _KartuItem(item: daftar[i]),
          ],
        ],
      ),
    );
  }
}

class _KartuItem extends StatelessWidget {
  final AntrianItem item;

  const _KartuItem({required this.item});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => context.go(AppRoutes.toStafKunjunganShow(item.id)),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _NomorAntrian(nomor: item.noAntrian),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.namaPasien,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        if (item.noHp != null && item.noHp!.isNotEmpty)
                          Text(item.noHp!, style: tema.textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.s1),
                        _TeksWaktu(item: item),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s2),
                  _BadgeStatus(status: item.status),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s1),
            child: _TombolAksi(item: item),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KOMPONEN KECIL (dipakai tabel & kartu)
// =============================================================================

/// Kotak berisi nomor antrian. Angka besar = informasi terpenting baris ini.
class _NomorAntrian extends StatelessWidget {
  final int nomor;

  const _NomorAntrian({required this.nomor});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Nomor antrian $nomor',
      excludeSemantics: true,
      // Container TIDAK diberi `alignment`: dengan alignment ia melebar
      // memenuhi kolom. Row(min) + minWidth membuatnya kompak & angka di tengah.
      child: Container(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
        decoration: BoxDecoration(
          color: skema.primaryContainer,
          borderRadius: AppRadius.lgAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$nomor',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: skema.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lencana status: warna + ikon + teks (aman untuk pengguna buta warna).
class _BadgeStatus extends StatelessWidget {
  final String status;

  const _BadgeStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final _GayaStatus gaya = _gayaStatus(status);
    final Color teks = _gelap(gaya.warna);

    return Semantics(
      label: 'Status: ${gaya.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3, vertical: 6),
        decoration: BoxDecoration(
          color: gaya.warna.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(gaya.ikon, size: 14, color: teks),
            const SizedBox(width: AppSpacing.s1),
            Text(
              gaya.label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: teks),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keterangan waktu: "Dipanggil 09:15" dan/atau "Selesai 09:40".
class _TeksWaktu extends StatelessWidget {
  final AntrianItem item;

  const _TeksWaktu({required this.item});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<String> baris = [];

    if (item.waktuDipanggil != null) {
      baris.add('Dipanggil ${_jam(item.waktuDipanggil!)}');
    }
    if (item.waktuSelesai != null) {
      baris.add('Selesai ${_jam(item.waktuSelesai!)}');
    }

    if (baris.isEmpty) {
      return Text('Belum dipanggil', style: tema.textTheme.bodySmall);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final teks in baris) Text(teks, style: tema.textTheme.bodySmall),
      ],
    );
  }
}

/// Aksi per baris: Lihat (mata), Ubah (pensil), Opsi lain (titik tiga).
/// Halaman ini tidak punya aksi merusak (hapus), jadi tidak perlu dialog
/// konfirmasi. Membatalkan kunjungan dilakukan di halaman detail kunjungan.
class _TombolAksi extends StatelessWidget {
  final AntrianItem item;

  const _TombolAksi({required this.item});

  @override
  Widget build(BuildContext context) {
    final bool bisaUbah = _bisaDiubah(item.status);
    final bool selesai = item.status == 'selesai';

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Lihat detail kunjungan',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => context.go(AppRoutes.toStafKunjunganShow(item.id)),
        ),
        IconButton(
          tooltip: bisaUbah
              ? 'Ubah kunjungan'
              : 'Tidak dapat diubah (sudah selesai atau batal)',
          icon: const Icon(Icons.edit_outlined),
          onPressed: bisaUbah
              ? () => context.go(AppRoutes.toStafKunjunganEdit(item.id))
              : null,
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya',
          icon: const Icon(Icons.more_vert),
          onSelected: (pilihan) {
            if (pilihan == 'layanan') {
              context.go(AppRoutes.toStafKunjunganLayanan(kunjunganId: item.id));
            } else if (pilihan == 'transaksi') {
              context.go(AppRoutes.toStafTransaksiCreate(kunjunganId: item.id));
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem<String>(
              value: 'layanan',
              child: _IsiMenu(ikon: Icons.playlist_add_check_outlined, teks: 'Layanan kunjungan'),
            ),
            PopupMenuItem<String>(
              value: 'transaksi',
              enabled: selesai,
              child: _IsiMenu(
                ikon: Icons.point_of_sale_outlined,
                teks: selesai ? 'Buat transaksi' : 'Buat transaksi (setelah selesai)',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _IsiMenu extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _IsiMenu({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(ikon, size: 20),
        const SizedBox(width: AppSpacing.s3),
        Flexible(child: Text(teks)),
      ],
    );
  }
}

// =============================================================================
// FOOTER PAGINASI
// =============================================================================

class _FooterPaginasi extends StatelessWidget {
  final AntrianViewModel vm;

  const _FooterPaginasi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool awal = vm.halamanSekarang <= 1;
    final bool akhir = vm.halamanSekarang >= vm.halamanTerakhir;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data',
                  style: tema.textTheme.bodyMedium,
                ),
                Text(
                  'Diperbarui otomatis setiap 30 detik',
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          // Tombol redup (disabled) di halaman batas.
          IconButton.outlined(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: (awal || vm.sedangMemuat)
                ? null
                : () => vm.keHalaman(vm.halamanSekarang - 1),
          ),
          const SizedBox(width: AppSpacing.s2),
          IconButton.outlined(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: (akhir || vm.sedangMemuat)
                ? null
                : () => vm.keHalaman(vm.halamanSekarang + 1),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN KOSONG / ERROR
// =============================================================================

class _Keadaan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget? tombol;

  const _Keadaan({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.tombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      liveRegion: true, // pembaca layar langsung membacakan perubahan keadaan
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s10,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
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
                  child: Icon(ikon, size: 32, color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  pesan,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (tombol != null) ...[
                  const SizedBox(height: AppSpacing.s5),
                  tombol!,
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
// SKELETON (placeholder saat memuat pertama kali)
// =============================================================================

class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi gerakan" milik pengguna.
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

  Widget _batang(BuildContext context, {double? lebar, double tinggi = 12}) {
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
    return Semantics(
      label: 'Memuat data antrian',
      liveRegion: true,
      excludeSemantics: true,
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
        child: Column(
          children: [
            for (int i = 0; i < 6; i++)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s3,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: AppRadius.lgAll,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _batang(context, lebar: 160, tinggi: 14),
                          const SizedBox(height: AppSpacing.s2),
                          _batang(context, lebar: 100),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s3),
                    _batang(context, lebar: 72, tinggi: 24),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}