import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/alergi_pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/alergi_pasien_view_model.dart';
import '../../../services/admin/alergi_pasien_service.dart';
import '../../partials/notifier.dart';

/// Halaman detail alergi pasien (Admin).  Rute: AppRoutes.adminAlergiShow
///
///   /admin/alergi/detail?pasien_id=5&nama_alergi=Penisilin
///
/// Mengikuti CRUD_DESIGN.md (bagian 4B, halaman detail):
///   1. Header (tombol kembali, judul, aksi Ubah & Hapus)
///   2. Kartu profil full-width (ikon peringatan, nama alergi, pasien)
///   3. Grid informasi 2 kolom (layar lebar) / 1 kolom (layar sempit):
///      Identitas Alergi  &  Keterangan
///   4. Data terkait: profil pasien, semua alergi pasien, riwayat pasien
///
/// Prinsip UI/UX yang diterapkan:
///   - Hierarki visual jelas (profil -> informasi -> navigasi terkait)
///   - Empat state lengkap: memuat (skeleton), gagal (coba lagi), 404, berhasil
///   - Aksi destruktif (Hapus) dipisah visual + wajib konfirmasi
///   - Aksesibilitas: Semantics, target sentuh >= 48 dp, ikon + teks (bukan warna saja),
///     tooltip pada ikon, liveRegion pada state
///   - Efisiensi: salin keterangan dengan satu ketukan, pintasan ke data pasien
///   - Pull-to-refresh
///
/// Kontrak yang dibutuhkan dari [AlergiPasienViewModel] (extends BaseViewModel):
///   AlergiPasienModel? alergi
///   Future<void> muatDetail(String pasienId, String namaAlergi)   // jalankan()
///   Future<bool> hapus(String pasienId, String namaAlergi)        // kirim()
///   bool sedangMemuat, sedangMenyimpan, sibuk, adaError
///   ApiException? error, String? pesanError
///
/// Kontrak yang dibutuhkan dari [AlergiPasienModel]:
///   int pasienId, String namaAlergi, String? keterangan, String? namaPasien
class AdminAlergiShow extends StatelessWidget {
  final String pasienId; // dari ?pasien_id=
  final String namaAlergi; // dari ?nama_alergi=

  const AdminAlergiShow({
    super.key,
    required this.pasienId,
    required this.namaAlergi,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AlergiPasienViewModel>(
      create: (_) => AlergiPasienViewModel(),
      child: _HalamanDetail(pasienId: pasienId, namaAlergi: namaAlergi),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Lebar minimum area agar grid informasi menjadi 2 kolom.
const double _lebarDuaKolom = 720;

/// Warna penanda alergi (peringatan). Selalu disertai ikon + teks.
const Color _warnaAlergi = Color(0xFFD97706); // amber-600

/// Nama pasien untuk ditampilkan; bila tidak dikirim API -> "ID 5".
String _teksPasien(AlergiPasienModel a) {
  final String nama =
      (AlergiPasienService.namaPasienDari(a.pasienId) ?? '').trim();
  if (nama.isNotEmpty) {
    return '$nama (ID ${a.pasienId})';
  }
  return 'ID ${a.pasienId}';
}

bool _adaKeterangan(AlergiPasienModel a) {
  return (a.keterangan ?? '').trim().isNotEmpty;
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanDetail extends StatefulWidget {
  final String pasienId;
  final String namaAlergi;

  const _HalamanDetail({required this.pasienId, required this.namaAlergi});

  @override
  State<_HalamanDetail> createState() => _HalamanDetailState();
}

class _HalamanDetailState extends State<_HalamanDetail> {
  /// Parameter rute lengkap? (kunci gabungan tidak boleh kosong)
  bool get _paramLengkap =>
      widget.pasienId.trim().isNotEmpty && widget.namaAlergi.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Setelah frame pertama agar notifyListeners tidak terjadi saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _paramLengkap) {
        _muat();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    if (!_paramLengkap) {
      return;
    }
    await context
        .read<AlergiPasienViewModel>()
        .muatDetail(widget.pasienId, widget.namaAlergi);
  }

  void _kembali() {
    context.go(AppRoutes.toAdminAlergi(pasienId: widget.pasienId));
  }

  void _ubah() {
    context.go(AppRoutes.toAdminAlergiEdit(widget.pasienId, widget.namaAlergi));
  }

  Future<void> _salin(String label, String nilai) async {
    await Clipboard.setData(ClipboardData(text: nilai));
    if (!mounted) {
      return;
    }
    Notifier.info(context, '$label disalin.');
  }

  Future<void> _hapus(AlergiPasienModel a) async {
    final AlergiPasienViewModel vm = context.read<AlergiPasienViewModel>();
    if (vm.sibuk) {
      return;
    }

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: '${a.namaAlergi} (${_teksPasien(a)})',
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil =
        await vm.hapus(a.pasienId.toString(), a.namaAlergi);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Alergi "${a.namaAlergi}" berhasil dihapus.');
      context.go(AppRoutes.toAdminAlergi(pasienId: a.pasienId.toString()));
    } else if (vm.error != null && vm.error!.tidakDitemukan) {
      Notifier.gagal(context, 'Data alergi sudah tidak ada.');
      _kembali();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menghapus data.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AlergiPasienViewModel vm = context.watch<AlergiPasienViewModel>();
    final AlergiPasienModel? alergi = vm.alergi;

    Widget isi;
    if (!_paramLengkap) {
      isi = _KeadaanGagal(
        ikon: Icons.link_off_outlined,
        judul: 'Alamat halaman tidak lengkap',
        pesan: 'Alergi yang akan ditampilkan tidak diketahui. '
            'Buka kembali dari daftar alergi.',
        saatCobaLagi: null,
        saatKembali: _kembali,
      );
    } else if (alergi == null && vm.sedangMemuat) {
      isi = const _Kerangka();
    } else if (alergi == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;
      isi = _KeadaanGagal(
        ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Alergi tidak ditemukan' : 'Data gagal dimuat',
        pesan: hilang
            ? 'Catatan alergi ini mungkin sudah dihapus. Kembali ke daftar untuk memilih data lain.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        // 404: percobaan ulang tidak berguna.
        saatCobaLagi: hilang ? null : _muat,
        saatKembali: _kembali,
      );
    } else {
      isi = _IsiDetail(
        alergi: alergi,
        saatSalin: _salin,
        saatUbah: _ubah,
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
                child: vm.sibuk && alergi != null
                    ? const LinearProgressIndicator()
                    : null,
              ),
              _Kepala(
                ada: alergi != null,
                sibuk: vm.sibuk,
                menghapus: vm.sedangMenyimpan,
                saatKembali: _kembali,
                saatUbah: alergi == null ? null : _ubah,
                saatHapus: alergi == null ? null : () => _hapus(alergi),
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
  final bool ada;
  final bool sibuk;
  final bool menghapus;
  final VoidCallback saatKembali;
  final VoidCallback? saatUbah;
  final VoidCallback? saatHapus;

  const _Kepala({
    required this.ada,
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
          tooltip: 'Kembali ke daftar alergi',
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
                child: Text('Detail Alergi', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Informasi lengkap catatan alergi dan akses ke data pasien terkait.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    // Aksi hanya muncul bila data sudah ada.
    final Widget? aksi = !ada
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
        // Layar sempit: aksi di bawah judul.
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
  final AlergiPasienModel alergi;
  final Future<void> Function(String label, String nilai) saatSalin;
  final VoidCallback saatUbah;

  const _IsiDetail({
    required this.alergi,
    required this.saatSalin,
    required this.saatUbah,
  });

  @override
  Widget build(BuildContext context) {
    final String id = alergi.pasienId.toString();

    final Widget kartuIdentitas = _KartuInfo(
      ikon: Icons.badge_outlined,
      judul: 'Identitas Alergi',
      keterangan: 'Pasien dan jenis alergi yang tercatat.',
      isi: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisData(
            ikon: Icons.person_outline,
            label: 'Pasien',
            nilai: _teksPasien(alergi),
            saatBuka: () => context.go(AppRoutes.toAdminPasienShow(id)),
            tooltipBuka: 'Buka profil pasien',
          ),
          const Divider(),
          _BarisData(
            ikon: Icons.warning_amber_rounded,
            label: 'Nama Alergi',
            nilai: alergi.namaAlergi,
            saatSalin: () => saatSalin('Nama alergi', alergi.namaAlergi),
          ),
        ],
      ),
    );

    final Widget kartuKeterangan = _KartuInfo(
      ikon: Icons.notes_outlined,
      judul: 'Keterangan',
      keterangan: 'Reaksi yang muncul dan catatan lain.',
      isi: _adaKeterangan(alergi)
          ? _BarisData(
              ikon: Icons.notes_outlined,
              label: 'Catatan',
              nilai: alergi.keterangan!.trim(),
              saatSalin: () => saatSalin('Keterangan', alergi.keterangan!.trim()),
            )
          : _KeteranganKosong(saatTambah: saatUbah),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuProfil(alergi: alergi),
        const SizedBox(height: AppSpacing.s6),

        // Grid informasi: 2 kolom di layar lebar, selalu mengisi 100% lebar.
        LayoutBuilder(
          builder: (context, c) {
            const double jarak = AppSpacing.s4;
            if (c.maxWidth < _lebarDuaKolom) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  kartuIdentitas,
                  const SizedBox(height: jarak),
                  kartuKeterangan,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: kartuIdentitas),
                const SizedBox(width: jarak),
                Expanded(child: kartuKeterangan),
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
          'Buka data lain milik pasien ini.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.s3),
        _BarisTerkait(
          item: [
            _DataTerkait(
              ikon: Icons.person_outline,
              judul: 'Profil Pasien',
              keterangan: 'Identitas dan kontak darurat.',
              warna: const Color(0xFF0284C7), // sky-600
              saatTap: () => context.go(AppRoutes.toAdminPasienShow(id)),
            ),
            _DataTerkait(
              ikon: Icons.report_problem_outlined,
              judul: 'Semua Alergi Pasien',
              keterangan: 'Daftar alergi lain milik pasien ini.',
              warna: _warnaAlergi,
              saatTap: () => context.go(AppRoutes.toAdminAlergi(pasienId: id)),
            ),
            _DataTerkait(
              ikon: Icons.history,
              judul: 'Riwayat Pasien',
              keterangan: 'Kunjungan dan pemeriksaan sebelumnya.',
              warna: AppColors.pink[600]!,
              saatTap: () =>
                  context.go(AppRoutes.toAdminRiwayatPasien(pasienId: id)),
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
  final AlergiPasienModel alergi;

  const _KartuProfil({required this.alergi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;
    final bool gelap = tema.brightness == Brightness.dark;
    final Color warnaTeks = gelap ? const Color(0xFFFCD34D) : const Color(0xFFB45309);

    final Widget ikon = ExcludeSemantics(
      child: Container(
        width: sempit ? 60 : 72,
        height: sempit ? 60 : 72,
        decoration: BoxDecoration(
          color: _warnaAlergi.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.warning_amber_rounded,
          size: sempit ? 30 : 36,
          color: warnaTeks,
        ),
      ),
    );

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            alergi.namaAlergi,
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
            _Lencana(
              ikon: Icons.warning_amber_rounded,
              teks: 'Alergi',
              warna: warnaTeks,
              latar: _warnaAlergi.withValues(alpha: 0.14),
            ),
            _Lencana(
              ikon: Icons.person_outline,
              teks: _teksPasien(alergi),
              warna: tema.colorScheme.onSurface,
              latar: tema.colorScheme.surfaceContainer,
              garis: tema.colorScheme.outlineVariant,
            ),
          ],
        ),
      ],
    );

    return Semantics(
      container: true,
      label: 'Alergi ${alergi.namaAlergi} milik pasien ${_teksPasien(alergi)}',
      child: Container(
        padding: EdgeInsets.all(sempit ? AppSpacing.s4 : AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            ikon,
            SizedBox(width: sempit ? AppSpacing.s3 : AppSpacing.s5),
            Expanded(child: teks),
          ],
        ),
      ),
    );
  }
}

class _Lencana extends StatelessWidget {
  final IconData ikon;
  final String teks;
  final Color warna;
  final Color latar;
  final Color? garis;

  const _Lencana({
    required this.ikon,
    required this.teks,
    required this.warna,
    required this.latar,
    this.garis,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
        border: garis == null ? null : Border.all(color: garis!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              teks,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: warna,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU INFORMASI
// -----------------------------------------------------------------------------

class _KartuInfo extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;
  final Widget isi;

  const _KartuInfo({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.isi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;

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
          isi,
        ],
      ),
    );
  }
}

/// Satu baris label + nilai. [saatSalin] menambah tombol salin,
/// [saatBuka] menambah tombol pintasan ke halaman lain.
class _BarisData extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final VoidCallback? saatSalin;
  final VoidCallback? saatBuka;
  final String? tooltipBuka;

  const _BarisData({
    required this.ikon,
    required this.label,
    required this.nilai,
    this.saatSalin,
    this.saatBuka,
    this.tooltipBuka,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Semantics(
            container: true,
            label: '$label: $nilai',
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
                            nilai,
                            style: tema.textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (saatBuka != null)
          IconButton(
            tooltip: tooltipBuka ?? 'Buka',
            icon: const Icon(Icons.open_in_new, size: 20),
            onPressed: saatBuka,
          ),
        if (saatSalin != null)
          IconButton(
            tooltip: 'Salin $label',
            icon: const Icon(Icons.copy_outlined, size: 20),
            onPressed: saatSalin,
          ),
      ],
    );
  }
}

/// Keterangan belum diisi: pesan + ajakan bertindak.
class _KeteranganKosong extends StatelessWidget {
  final VoidCallback saatTambah;

  const _KeteranganKosong({required this.saatTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Belum ada keterangan.',
            style: tema.textTheme.bodyLarge?.copyWith(
              fontStyle: FontStyle.italic,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(
            'Tambahkan reaksi yang muncul atau tingkat keparahan agar petugas lain paham.',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.s2),
          TextButton.icon(
            onPressed: saatTambah,
            icon: const Icon(Icons.edit_note_outlined),
            label: const Text('Tambah Keterangan'),
          ),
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

/// Skeleton loader: kartu profil + 2 kartu informasi.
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
          for (int i = 0; i < 2; i++) ...[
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
      label: 'Memuat detail alergi',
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