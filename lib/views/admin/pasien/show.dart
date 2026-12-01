import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman detail pasien (Admin).  Rute: AppRoutes.adminPasienShow
///
/// Mengikuti CRUD_DESIGN.md (bagian 4B, halaman detail):
///   1. Header (tombol kembali, judul, aksi Ubah & Hapus)
///   2. Kartu profil full-width (avatar, nama, ID, badge usia)
///   3. Grid informasi 2 kolom (layar lebar) / 1 kolom (layar sempit):
///      Data Pasien  &  Kontak Darurat
///   4. Data terkait: Alergi, Riwayat, Kehamilan (halaman mandiri via ?pasien_id=)
///
/// Prinsip UI/UX yang diterapkan:
///   - Hierarki visual jelas (profil -> informasi -> navigasi terkait)
///   - Empat state lengkap: memuat (skeleton), gagal (coba lagi), 404, berhasil
///   - Aksi destruktif (Hapus) dipisah visual + wajib konfirmasi + tangani 409
///   - Aksesibilitas: Semantics, target sentuh >= 48 dp, badge teks (bukan warna saja),
///     tooltip pada ikon, liveRegion pada state
///   - Efisiensi: salin nomor HP / alamat dengan satu ketukan
///   - Pull-to-refresh
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (extends BaseViewModel):
///   PasienModel? pasien
///   Future<void> muatDetail(String id)       // memakai jalankan()
///   Future<bool> hapus(int id)               // memakai kirim()
///   bool sedangMemuat, sedangMenyimpan, sibuk, adaError
///   ApiException? error, String? pesanError
///
/// Kontrak yang dibutuhkan dari [PasienModel]:
///   int id, String nama, DateTime tanggalLahir, String alamat,
///   String noHpPribadi, String namaKontakDarurat,
///   String hubunganKontakDarurat, String noHpKontakDarurat
class AdminPasienShow extends StatelessWidget {
  final String id; // dari path /admin/pasien/:id

  const AdminPasienShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PasienViewModel>(
      create: (_) => PasienViewModel(),
      child: _HalamanDetail(id: id),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Lebar minimum area agar grid informasi menjadi 2 kolom.
const double _lebarDuaKolom = 720;

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// 12 Maret 1995
String _teksTanggal(DateTime t) {
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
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

/// "27 tahun", atau "5 bulan" untuk bayi di bawah 1 tahun.
String _teksUmur(DateTime lahir) {
  final int umur = _hitungUmur(lahir);
  if (umur >= 1) {
    return '$umur tahun';
  }
  final DateTime sekarang = DateTime.now();
  int bulan = (sekarang.year - lahir.year) * 12 + sekarang.month - lahir.month;
  if (sekarang.day < lahir.day) {
    bulan = bulan - 1;
  }
  if (bulan < 0) {
    bulan = 0;
  }
  return '$bulan bulan';
}

/// "Siti Aminah" -> "SA"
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
  final Color warnaTerang;
  final Color warnaGelap;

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

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanDetail extends StatefulWidget {
  final String id;

  const _HalamanDetail({required this.id});

  @override
  State<_HalamanDetail> createState() => _HalamanDetailState();
}

class _HalamanDetailState extends State<_HalamanDetail> {
  @override
  void initState() {
    super.initState();
    // Setelah frame pertama agar notifyListeners tidak terjadi saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() {
    return context.read<PasienViewModel>().muatDetail(widget.id);
  }

  void _kembali() {
    context.go(AppRoutes.adminPasien);
  }

  void _ubah() {
    context.go(AppRoutes.toAdminPasienEdit(widget.id));
  }

  Future<void> _salin(String label, String nilai) async {
    await Clipboard.setData(ClipboardData(text: nilai));
    if (!mounted) {
      return;
    }
    Notifier.info(context, '$label disalin.');
  }

  Future<void> _hapus(PasienModel p) async {
    final PasienViewModel vm = context.read<PasienViewModel>();
    if (vm.sibuk) {
      return;
    }

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: p.nama);
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(p.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data pasien "${p.nama}" berhasil dihapus.');
      context.go(AppRoutes.adminPasien);
    } else if (vm.error != null && vm.error!.konflik) {
      // 409: pasien sudah punya kehamilan / kunjungan.
      Notifier.peringatan(
        context,
        vm.pesanError ??
            'Pasien ini sudah memiliki kunjungan atau kehamilan sehingga tidak dapat dihapus.',
      );
    } else if (vm.error != null && vm.error!.tidakDitemukan) {
      Notifier.gagal(context, 'Data pasien sudah tidak ada.');
      context.go(AppRoutes.adminPasien);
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
    final PasienModel? pasien = vm.pasien;

    Widget isi;
    if (pasien == null && vm.sedangMemuat) {
      isi = const _Kerangka();
    } else if (pasien == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;
      isi = _KeadaanGagal(
        ikon: hilang ? Icons.person_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Pasien tidak ditemukan' : 'Data gagal dimuat',
        pesan: hilang
            ? 'Data pasien ini mungkin sudah dihapus. Kembali ke daftar untuk memilih pasien lain.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        // 404: percobaan ulang tidak berguna.
        saatCobaLagi: hilang ? null : _muat,
        saatKembali: _kembali,
      );
    } else {
      isi = _IsiDetail(
        pasien: pasien!,
        idRute: widget.id,
        saatSalin: _salin,
      );
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Indikator proses tanpa menggeser tata letak
              SizedBox(
                height: 3,
                child: vm.sibuk && pasien != null
                    ? const LinearProgressIndicator()
                    : null,
              ),
              _Kepala(
                pasien: pasien,
                sibuk: vm.sibuk,
                saatKembali: _kembali,
                saatUbah: pasien == null ? null : _ubah,
                saatHapus: pasien == null ? null : () => _hapus(pasien),
                menghapus: vm.sedangMenyimpan,
              ),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================

class _Kepala extends StatelessWidget {
  final PasienModel? pasien;
  final bool sibuk;
  final bool menghapus;
  final VoidCallback saatKembali;
  final VoidCallback? saatUbah;
  final VoidCallback? saatHapus;

  const _Kepala({
    required this.pasien,
    required this.sibuk,
    required this.menghapus,
    required this.saatKembali,
    required this.saatUbah,
    required this.saatHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Kembali ke daftar pasien',
          icon: const Icon(Icons.arrow_back),
          onPressed: sibuk ? null : saatKembali,
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Pasien', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Informasi lengkap pasien, kontak darurat, dan akses ke data terkait.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    // Aksi hanya muncul bila data sudah ada.
    final Widget? aksi = pasien == null
        ? null
        : Wrap(
            spacing: AppSpacing.s3,
            runSpacing: AppSpacing.s2,
            children: [
              OutlinedButton.icon(
                onPressed: sibuk ? null : saatHapus,
                icon: menghapus
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline),
                label: Text(menghapus ? 'Menghapus...' : 'Hapus'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(
                    color: AppColors.danger.withValues(alpha: 0.5),
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: sibuk ? null : saatUbah,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Ubah Data'),
              ),
            ],
          );

    return LayoutBuilder(
      builder: (context, c) {
        if (aksi == null) {
          return judul;
        }
        // Layar sempit: aksi di bawah judul, tombol saling mengisi lebar.
        if (c.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              judul,
              const SizedBox(height: AppSpacing.s4),
              aksi,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: judul),
            const SizedBox(width: AppSpacing.s4),
            aksi,
          ],
        );
      },
    );
  }
}

// =============================================================================
// 2-4. ISI DETAIL
// =============================================================================

class _IsiDetail extends StatelessWidget {
  final PasienModel pasien;
  final String idRute;
  final Future<void> Function(String label, String nilai) saatSalin;

  const _IsiDetail({
    required this.pasien,
    required this.idRute,
    required this.saatSalin,
  });

  @override
  Widget build(BuildContext context) {
    final String id = pasien.id.toString();

    final Widget kartuPasien = _KartuInfo(
      ikon: Icons.person_outline,
      judul: 'Data Pasien',
      keterangan: 'Identitas dasar pasien.',
      baris: [
        _BarisData(
          ikon: Icons.badge_outlined,
          label: 'Nama Lengkap',
          nilai: pasien.nama,
        ),
        _BarisData(
          ikon: Icons.cake_outlined,
          label: 'Tanggal Lahir',
          nilai:
              '${_teksTanggal(pasien.tanggalLahir)} (${_teksUmur(pasien.tanggalLahir)})',
        ),
        _BarisData(
          ikon: Icons.phone_outlined,
          label: 'No. HP Pasien',
          nilai: pasien.noHpPribadi,
          saatSalin: () => saatSalin('No. HP pasien', pasien.noHpPribadi),
        ),
        _BarisData(
          ikon: Icons.location_on_outlined,
          label: 'Alamat',
          nilai: pasien.alamat,
          saatSalin: () => saatSalin('Alamat', pasien.alamat),
        ),
      ],
    );

    final Widget kartuDarurat = _KartuInfo(
      ikon: Icons.contact_emergency_outlined,
      judul: 'Kontak Darurat',
      keterangan: 'Dihubungi bila terjadi keadaan darurat.',
      baris: [
        _BarisData(
          ikon: Icons.person_outline,
          label: 'Nama Kontak',
          nilai: pasien.namaKontakDarurat,
        ),
        _BarisData(
          ikon: Icons.family_restroom_outlined,
          label: 'Hubungan dengan Pasien',
          nilai: pasien.hubunganKontakDarurat,
        ),
        _BarisData(
          ikon: Icons.phone_in_talk_outlined,
          label: 'No. HP Kontak Darurat',
          nilai: pasien.noHpKontakDarurat,
          saatSalin: () =>
              saatSalin('No. HP kontak darurat', pasien.noHpKontakDarurat),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuProfil(pasien: pasien),
        const SizedBox(height: AppSpacing.s6),

        // Grid informasi: 2 kolom di layar lebar, selalu mengisi 100% lebar.
        LayoutBuilder(
          builder: (context, c) {
            const double jarak = AppSpacing.s4;
            if (c.maxWidth < _lebarDuaKolom) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  kartuPasien,
                  const SizedBox(height: jarak),
                  kartuDarurat,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: kartuPasien),
                const SizedBox(width: jarak),
                Expanded(child: kartuDarurat),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.s6),

        // Data terkait
        Semantics(
          header: true,
          child: Text(
            'Data Terkait',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Buka data lain milik ${pasien.nama}.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.s3),
        _BarisTerkait(
          item: [
            _DataTerkait(
              ikon: Icons.report_problem_outlined,
              judul: 'Alergi Pasien',
              keterangan: 'Daftar alergi yang tercatat.',
              warna: const Color(0xFFD97706), // amber-600
              saatTap: () =>
                  context.go(AppRoutes.toAdminAlergi(pasienId: id)),
            ),
            _DataTerkait(
              ikon: Icons.history,
              judul: 'Riwayat Pasien',
              keterangan: 'Kunjungan dan pemeriksaan sebelumnya.',
              warna: const Color(0xFF0284C7), // sky-600
              saatTap: () =>
                  context.go(AppRoutes.toAdminRiwayatPasien(pasienId: id)),
            ),
            _DataTerkait(
              ikon: Icons.pregnant_woman_outlined,
              judul: 'Kehamilan',
              keterangan: 'Catatan kehamilan pasien.',
              warna: AppColors.pink[600]!,
              saatTap: () =>
                  context.go(AppRoutes.toAdminKehamilan(pasienId: id)),
            ),
          ],
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU PROFIL
// -----------------------------------------------------------------------------

class _KartuProfil extends StatelessWidget {
  final PasienModel pasien;

  const _KartuProfil({required this.pasien});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;
    final int umur = _hitungUmur(pasien.tanggalLahir);

    final Widget avatar = ExcludeSemantics(
      child: CircleAvatar(
        radius: sempit ? 30 : 36,
        backgroundColor: tema.colorScheme.primaryContainer,
        foregroundColor: tema.colorScheme.onPrimaryContainer,
        child: Text(
          _inisial(pasien.nama),
          style: TextStyle(
            fontSize: sempit ? 20 : 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            pasien.nama,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s2),
        Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _LencanaUsia(umur: umur, teksUmur: _teksUmur(pasien.tanggalLahir)),
            _LencanaNetral(ikon: Icons.tag, teks: 'ID ${pasien.id}'),
          ],
        ),
      ],
    );

    return Semantics(
      container: true,
      label: 'Profil pasien ${pasien.nama}, ID ${pasien.id}, '
          'usia ${_teksUmur(pasien.tanggalLahir)}',
      child: Container(
        padding: EdgeInsets.all(sempit ? AppSpacing.s4 : AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            avatar,
            SizedBox(width: sempit ? AppSpacing.s3 : AppSpacing.s5),
            Expanded(child: teks),
          ],
        ),
      ),
    );
  }
}

class _LencanaUsia extends StatelessWidget {
  final int umur;
  final String teksUmur;

  const _LencanaUsia({required this.umur, required this.teksUmur});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;
    final _Kelompok k = _kelompokUsia(umur);
    final Color warna = gelap ? k.warnaGelap : k.warnaTerang;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${k.label} · $teksUmur',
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

class _LencanaNetral extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _LencanaNetral({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            teks,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tema.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU INFORMASI (judul bagian + daftar baris label/nilai)
// -----------------------------------------------------------------------------

class _BarisData extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final VoidCallback? saatSalin;

  const _BarisData({
    required this.ikon,
    required this.label,
    required this.nilai,
    this.saatSalin,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool kosong = nilai.trim().isEmpty;

    return Semantics(
      container: true,
      label: '$label: ${kosong ? 'belum diisi' : nilai}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: tema.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(
                      kosong ? '-' : nilai,
                      style: tema.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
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

class _KartuInfo extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;
  final List<_BarisData> baris;

  const _KartuInfo({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.baris,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;

    final List<Widget> anak = [];
    for (int i = 0; i < baris.length; i++) {
      final _BarisData b = baris[i];
      anak.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: b),
            if (b.saatSalin != null && b.nilai.trim().isNotEmpty)
              IconButton(
                tooltip: 'Salin ${b.label}',
                icon: const Icon(Icons.copy_outlined, size: 20),
                onPressed: b.saatSalin,
              ),
          ],
        ),
      );
      if (i < baris.length - 1) {
        anak.add(const Divider());
      }
    }

    return Container(
      padding: EdgeInsets.all(sempit ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(judul, style: tema.textTheme.titleMedium),
                    ),
                    Text(keterangan, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          const Divider(),
          ...anak,
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DATA TERKAIT (kartu navigasi)
// -----------------------------------------------------------------------------

class _DataTerkait {
  final IconData ikon;
  final String judul;
  final String keterangan;
  final Color warna;
  final VoidCallback saatTap;

  const _DataTerkait({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.warna,
    required this.saatTap,
  });
}

class _BarisTerkait extends StatelessWidget {
  final List<_DataTerkait> item;

  const _BarisTerkait({required this.item});

  @override
  Widget build(BuildContext context) {
    const double jarak = AppSpacing.s4;

    return LayoutBuilder(
      builder: (context, c) {
        // 3 kolom di layar lebar, 1 kolom di layar sempit; selalu 100% lebar.
        final int kolom = c.maxWidth >= 900 ? 3 : (c.maxWidth >= 560 ? 2 : 1);
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final _DataTerkait d in item)
              SizedBox(width: lebar, child: _KartuTerkait(data: d)),
          ],
        );
      },
    );
  }
}

class _KartuTerkait extends StatelessWidget {
  final _DataTerkait data;

  const _KartuTerkait({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      button: true,
      label: '${data.judul}. ${data.keterangan}',
      child: ExcludeSemantics(
        child: Material(
          color: tema.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.xlAll,
            side: BorderSide(color: tema.colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: data.saatTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: data.warna.withValues(alpha: 0.14),
                      borderRadius: AppRadius.lgAll,
                    ),
                    child: Icon(data.ikon, color: data.warna, size: 24),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data.judul, style: tema.textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          data.keterangan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// STATE: GAGAL / MEMUAT
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final VoidCallback? saatCobaLagi; // null = tombol Coba Lagi disembunyikan
  final VoidCallback saatKembali;

  const _KeadaanGagal({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.saatCobaLagi,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Semantics(
        liveRegion: true,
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
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.s3,
                  runSpacing: AppSpacing.s2,
                  children: [
                    if (saatCobaLagi != null)
                      FilledButton.icon(
                        onPressed: saatCobaLagi,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    OutlinedButton.icon(
                      onPressed: saatKembali,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Kembali ke Daftar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader: kartu profil + 2 kartu informasi + 3 kartu terkait.
class _Kerangka extends StatefulWidget {
  const _Kerangka();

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

  Widget _kartu({required Widget isi}) {
    final tema = Theme.of(context);
    return Container(
      padding: EdgeInsets.all(context.isMobile ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: isi,
    );
  }

  Widget _kartuInfo() {
    return _kartu(
      isi: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _batang(lebar: 140, tinggi: 18),
          const SizedBox(height: AppSpacing.s5),
          for (int i = 0; i < 4; i++) ...[
            _batang(lebar: 90),
            const SizedBox(height: AppSpacing.s2),
            _batang(tinggi: 16),
            const SizedBox(height: AppSpacing.s5),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      label: 'Memuat detail pasien',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: _kedip,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kartu(
                isi: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _batang(lebar: 200, tinggi: 20),
                          const SizedBox(height: AppSpacing.s3),
                          _batang(lebar: 140, tinggi: 16),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s6),
              LayoutBuilder(
                builder: (context, c) {
                  if (c.maxWidth < _lebarDuaKolom) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _kartuInfo(),
                        const SizedBox(height: AppSpacing.s4),
                        _kartuInfo(),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _kartuInfo()),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: _kartuInfo()),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}