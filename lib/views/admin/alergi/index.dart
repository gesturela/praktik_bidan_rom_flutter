import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/alergi_pasien_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/alergi_pasien_view_model.dart';
import '../../../services/admin/alergi_pasien_service.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar alergi pasien (Admin).  Rute: AppRoutes.adminAlergi
///
///   /admin/alergi                 -> alergi semua pasien
///   /admin/alergi?pasien_id=5     -> alergi milik pasien 5 (filter terisi)
///
/// Alergi adalah halaman mandiri (tanpa rute bersarang). Induknya (pasien)
/// dipilih lewat filter di halaman ini atau dikirim lewat query.
///
/// Mengikuti CRUD_DESIGN.md:
///   1. Header (judul + deskripsi, tombol "Tambah Alergi")
///   2. Kartu KPI (ikon pastel di kiri)
///   3. Bar pencarian + filter pasien
///   4. Tabel full-width (layar >= 700 dp) / daftar kartu (layar sempit)
///   5. Footer: info jumlah data + paginasi
///
/// Kontrak yang dibutuhkan dari [AlergiPasienViewModel] (extends BaseViewModel):
///   List<AlergiPasienModel> daftar
///   int  halamanSekarang, halamanTerakhir, total
///   Future<void> muat({int halaman = 1, String? cari, String? pasienId})
///   Future<bool> hapus(String pasienId, String namaAlergi)   // memakai kirim()
///
/// Kontrak yang dibutuhkan dari [AlergiPasienModel]:
///   int pasienId, String namaAlergi, String? keterangan,
///   String? namaPasien   // dari API (join pasien); null -> tampil "ID <pasienId>"
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (sudah ada):
///   daftar, muat(cari:), muatDetail(id), pasien, sedangMemuat, adaError
///
/// ViewModel dibuat di halaman ini (page-scoped), tidak perlu didaftarkan di main.dart.
class AdminAlergiIndex extends StatelessWidget {
  final String? pasienId; // dari ?pasien_id=

  const AdminAlergiIndex({super.key, this.pasienId});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AlergiPasienViewModel>(
          create: (_) => AlergiPasienViewModel(),
        ),
        // Hanya untuk menampilkan nama pasien pada chip filter.
        ChangeNotifierProvider<PasienViewModel>(
          create: (_) => PasienViewModel(),
        ),
      ],
      child: _HalamanAlergi(pasienId: pasienId),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Lebar minimum area tabel agar tampil sebagai tabel (bukan daftar kartu).
const double _lebarMinTabel = 700;

/// Lebar kolom aksi (3 tombol x 48 dp, target sentuh minimum).
const double _lebarAksi = 152;

/// Jeda pencarian setelah pengguna berhenti mengetik.
const Duration _jedaCari = Duration(milliseconds: 400);

/// Warna penanda alergi (peringatan). Selalu disertai ikon + teks.
const Color _warnaAlergi = Color(0xFFD97706); // amber-600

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

/// Nama pasien untuk ditampilkan; bila tidak dikirim API -> "ID 5".
String _teksPasien(AlergiPasienModel a) {
  final String nama =
      (AlergiPasienService.namaPasienDari(a.pasienId) ?? '').trim();
  if (nama.isNotEmpty) {
    return nama;
  }
  return 'ID ${a.pasienId}';
}

bool _adaKeterangan(AlergiPasienModel a) {
  return (a.keterangan ?? '').trim().isNotEmpty;
}

enum _Aksi { lihat, ubah, hapus }

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanAlergi extends StatefulWidget {
  final String? pasienId;

  const _HalamanAlergi({required this.pasienId});

  @override
  State<_HalamanAlergi> createState() => _HalamanAlergiState();
}

class _HalamanAlergiState extends State<_HalamanAlergi> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _jeda;
  String _kataKunci = '';

  /// Filter pasien aktif (null = semua pasien).
  String? _pasienId;
  String? _namaPasien;

  @override
  void initState() {
    super.initState();
    final String awal = (widget.pasienId ?? '').trim();
    _pasienId = awal.isEmpty ? null : awal;

    // Setelah frame pertama agar notifyListeners tidak terjadi saat build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
        _muatNamaPasien();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _HalamanAlergi lama) {
    super.didUpdateWidget(lama);
    // Rute yang sama dibuka lagi dengan ?pasien_id= berbeda.
    if (lama.pasienId != widget.pasienId) {
      final String baru = (widget.pasienId ?? '').trim();
      _pasienId = baru.isEmpty ? null : baru;
      _namaPasien = null;
      _muat();
      _muatNamaPasien();
    }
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
    return context.read<AlergiPasienViewModel>().muat(
          halaman: halaman,
          cari: _kataKunci.isEmpty ? null : _kataKunci,
          pasienId: _pasienId,
        );
  }

  /// Mengambil nama pasien untuk chip filter (bila filter dari URL).
  Future<void> _muatNamaPasien() async {
    final String? id = _pasienId;
    if (id == null) {
      return;
    }
    final PasienViewModel pvm = context.read<PasienViewModel>();
    await pvm.muatDetail(id);
    if (!mounted || _pasienId != id) {
      return;
    }
    setState(() => _namaPasien = pvm.pasien?.nama);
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

  Future<void> _pilihPasien() async {
    final _HasilPilih? hasil = await showDialog<_HasilPilih>(
      context: context,
      builder: (_) => ChangeNotifierProvider<PasienViewModel>(
        create: (_) => PasienViewModel(),
        child: const _DialogPilihPasien(),
      ),
    );

    if (hasil == null || !mounted) {
      return; // dibatalkan
    }
    setState(() {
      _pasienId = hasil.pasien?.id.toString();
      _namaPasien = hasil.pasien?.nama;
    });
    _muat();
  }

  void _hapusFilterPasien() {
    setState(() {
      _pasienId = null;
      _namaPasien = null;
    });
    _muat();
  }

  void _tambah() {
    context.go(AppRoutes.toAdminAlergiCreate(pasienId: _pasienId));
  }

  void _jalankanAksi(_Aksi aksi, AlergiPasienModel a) {
    final String pasienId = a.pasienId.toString();

    switch (aksi) {
      case _Aksi.lihat:
        context.go(AppRoutes.toAdminAlergiShow(pasienId, a.namaAlergi));
      case _Aksi.ubah:
        context.go(AppRoutes.toAdminAlergiEdit(pasienId, a.namaAlergi));
      case _Aksi.hapus:
        _hapus(a);
    }
  }

  Future<void> _hapus(AlergiPasienModel a) async {
    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: '${a.namaAlergi} (${_teksPasien(a)})',
    );
    if (!yakin || !mounted) {
      return;
    }

    final AlergiPasienViewModel vm = context.read<AlergiPasienViewModel>();
    final bool berhasil = await vm.hapus(a.pasienId.toString(), a.namaAlergi);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Alergi "${a.namaAlergi}" berhasil dihapus.');
      // Jika halaman ini jadi kosong, mundur satu halaman.
      if (vm.daftar.isEmpty && vm.halamanSekarang > 1) {
        await _muat(halaman: vm.halamanSekarang - 1);
      }
    } else if (vm.error != null && vm.error!.tidakDitemukan) {
      Notifier.peringatan(context, 'Data sudah tidak ada. Daftar dimuat ulang.');
      await _muat(halaman: vm.halamanSekarang);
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

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(onTambah: _tambah),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(data: _susunKpi(vm)),
              const SizedBox(height: AppSpacing.s6),
              _BarFilter(
                kontrol: _kolomCari,
                saatBerubah: _saatMengetik,
                saatDikirim: _saatCariDikirim,
                saatHapus: _hapusPencarian,
                pasienId: _pasienId,
                namaPasien: _namaPasien,
                saatPilihPasien: _pilihPasien,
                saatHapusFilter: _hapusFilterPasien,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuData(
                vm: vm,
                tampilPasien: _pasienId == null,
                adaPencarian: _kataKunci.isNotEmpty,
                adaFilterPasien: _pasienId != null,
                saatAksi: _jalankanAksi,
                saatCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                saatHapusPencarian: _hapusPencarian,
                saatHapusFilter: _hapusFilterPasien,
                saatTambah: _tambah,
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
  List<_DataKpi> _susunKpi(AlergiPasienViewModel vm) {
    final Set<int> pasienUnik = {};
    int denganKeterangan = 0;

    for (final AlergiPasienModel a in vm.daftar) {
      pasienUnik.add(a.pasienId);
      if (_adaKeterangan(a)) {
        denganKeterangan = denganKeterangan + 1;
      }
    }

    final int tanpaKeterangan = vm.daftar.length - denganKeterangan;
    final bool awal = vm.sedangMemuat && vm.daftar.isEmpty;
    String nilai(int angka) => awal ? '…' : _ribuan(angka);

    return [
      _DataKpi(
        label: 'Total Catatan Alergi',
        nilai: nilai(vm.total),
        ikon: Icons.report_problem_outlined,
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _DataKpi(
        label: 'Pasien Tercatat',
        nilai: nilai(pasienUnik.length),
        catatan: 'di halaman ini',
        ikon: Icons.people_outline,
        warna: const Color(0xFF059669), // emerald-600
      ),
      _DataKpi(
        label: 'Dengan Keterangan',
        nilai: nilai(denganKeterangan),
        catatan: 'di halaman ini',
        ikon: Icons.notes_outlined,
        warna: _warnaAlergi,
      ),
      _DataKpi(
        label: 'Belum Ada Keterangan',
        nilai: nilai(tanpaKeterangan),
        catatan: 'di halaman ini',
        ikon: Icons.edit_note_outlined,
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
          child: Text('Alergi Pasien', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola catatan alergi pasien agar pemberian obat dan tindakan tetap aman.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Alergi'),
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
// 3. BAR PENCARIAN + FILTER PASIEN
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> saatBerubah;
  final ValueChanged<String> saatDikirim;
  final VoidCallback saatHapus;
  final String? pasienId;
  final String? namaPasien;
  final VoidCallback saatPilihPasien;
  final VoidCallback saatHapusFilter;

  const _BarFilter({
    required this.kontrol,
    required this.saatBerubah,
    required this.saatDikirim,
    required this.saatHapus,
    required this.pasienId,
    required this.namaPasien,
    required this.saatPilihPasien,
    required this.saatHapusFilter,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget cari = TextField(
      controller: kontrol,
      onChanged: saatBerubah,
      onSubmitted: saatDikirim,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama alergi atau keterangan...',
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

    // Tanpa filter: tombol. Dengan filter: chip (teks jelas + bisa dihapus).
    final Widget filter = pasienId == null
        ? OutlinedButton.icon(
            onPressed: saatPilihPasien,
            icon: const Icon(Icons.person_search_outlined),
            label: const Text('Filter Pasien'),
          )
        : Semantics(
            label: 'Filter aktif: pasien ${namaPasien ?? 'ID $pasienId'}',
            child: InputChip(
              avatar: Icon(
                Icons.person_outline,
                size: 18,
                color: tema.colorScheme.onPrimaryContainer,
              ),
              label: Text(
                'Pasien: ${namaPasien ?? 'ID $pasienId'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              backgroundColor: tema.colorScheme.primaryContainer,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: tema.colorScheme.onPrimaryContainer,
              ),
              deleteIcon: const Icon(Icons.close, size: 18),
              deleteButtonTooltipMessage: 'Hapus filter pasien',
              onPressed: saatPilihPasien,
              onDeleted: saatHapusFilter,
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
          );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 700) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cari,
              const SizedBox(height: AppSpacing.s3),
              Align(alignment: Alignment.centerLeft, child: filter),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: cari),
            const SizedBox(width: AppSpacing.s3),
            Flexible(child: filter),
          ],
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// DIALOG PILIH PASIEN
// -----------------------------------------------------------------------------

/// Pembungkus hasil dialog: pasien null = "Semua pasien" (hapus filter).
/// Dialog ditutup tanpa hasil (null) = dibatalkan.
class _HasilPilih {
  final PasienModel? pasien;

  const _HasilPilih(this.pasien);
}

class _DialogPilihPasien extends StatefulWidget {
  const _DialogPilihPasien();

  @override
  State<_DialogPilihPasien> createState() => _DialogPilihPasienState();
}

class _DialogPilihPasienState extends State<_DialogPilihPasien> {
  final TextEditingController _kontrol = TextEditingController();
  Timer? _jeda;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _cari('');
      }
    });
  }

  @override
  void dispose() {
    _jeda?.cancel();
    _kontrol.dispose();
    super.dispose();
  }

  Future<void> _cari(String teks) {
    final String kata = teks.trim();
    return context.read<PasienViewModel>().muat(
          halaman: 1,
          cari: kata.isEmpty ? null : kata,
        );
  }

  void _saatMengetik(String teks) {
    setState(() {});
    _jeda?.cancel();
    _jeda = Timer(_jedaCari, () => _cari(teks));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final PasienViewModel vm = context.watch<PasienViewModel>();

    Widget isi;
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const Center(child: CircularProgressIndicator());
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _PesanTengah(
        ikon: Icons.cloud_off_outlined,
        teks: vm.pesanError ?? 'Data gagal dimuat.',
      );
    } else if (vm.daftar.isEmpty) {
      isi = const _PesanTengah(
        ikon: Icons.search_off_outlined,
        teks: 'Pasien tidak ditemukan.',
      );
    } else {
      isi = ListView.separated(
        itemCount: vm.daftar.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) {
          final PasienModel p = vm.daftar[i];
          return ListTile(
            leading: ExcludeSemantics(
              child: CircleAvatar(
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: const Icon(Icons.person_outline),
              ),
            ),
            title: Text(p.nama, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${p.noHpPribadi} · ID ${p.id}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            minTileHeight: 56,
            onTap: () => Navigator.of(context).pop(_HasilPilih(p)),
          );
        },
      );
    }

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Pilih Pasien',
                        style: tema.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s2),
              TextField(
                controller: _kontrol,
                autofocus: true,
                onChanged: _saatMengetik,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nama atau No. HP pasien...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _kontrol.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _kontrol.clear();
                            setState(() {});
                            _cari('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              Expanded(child: isi),
              const SizedBox(height: AppSpacing.s2),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop(const _HasilPilih(null)),
                icon: const Icon(Icons.people_outline),
                label: const Text('Tampilkan Semua Pasien'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String teks;

  const _PesanTengah({required this.ikon, required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 40, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s2),
            Text(teks, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 4. KARTU DATA (tabel / daftar + state + footer)
// =============================================================================

class _KartuData extends StatelessWidget {
  final AlergiPasienViewModel vm;
  final bool tampilPasien;
  final bool adaPencarian;
  final bool adaFilterPasien;
  final void Function(_Aksi aksi, AlergiPasienModel alergi) saatAksi;
  final VoidCallback saatCobaLagi;
  final VoidCallback saatHapusPencarian;
  final VoidCallback saatHapusFilter;
  final VoidCallback saatTambah;
  final ValueChanged<int> saatPindahHalaman;

  const _KartuData({
    required this.vm,
    required this.tampilPasien,
    required this.adaPencarian,
    required this.adaFilterPasien,
    required this.saatAksi,
    required this.saatCobaLagi,
    required this.saatHapusPencarian,
    required this.saatHapusFilter,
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
      return _Kerangka(tabel: lebar >= _lebarMinTabel, tampilPasien: tampilPasien);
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
        judul: 'Alergi tidak ditemukan',
        pesan: 'Tidak ada catatan alergi yang cocok dengan kata kunci Anda. '
            'Periksa ejaan atau coba kata kunci lain.',
        teksTombol: 'Hapus Pencarian',
        ikonTombol: Icons.close,
        saatTombol: saatHapusPencarian,
      );
    }

    // Kosong karena pasien terpilih belum punya catatan
    if (vm.daftar.isEmpty && adaFilterPasien) {
      return _KeadaanKosong(
        ikon: Icons.health_and_safety_outlined,
        judul: 'Pasien ini belum punya catatan alergi',
        pesan: 'Tambahkan bila pasien memiliki alergi, atau tampilkan '
            'alergi semua pasien.',
        teksTombol: 'Tambah Alergi',
        ikonTombol: Icons.add,
        saatTombol: saatTambah,
        tombolKedua: 'Semua Pasien',
        saatTombolKedua: saatHapusFilter,
      );
    }

    // Kosong karena belum ada data
    if (vm.daftar.isEmpty) {
      return _KeadaanKosong(
        ikon: Icons.report_problem_outlined,
        judul: 'Belum ada catatan alergi',
        pesan: 'Mulai dengan menambahkan alergi pasien pertama.',
        teksTombol: 'Tambah Alergi',
        ikonTombol: Icons.add,
        saatTombol: saatTambah,
      );
    }

    if (lebar >= _lebarMinTabel) {
      return _TabelAlergi(
        daftar: vm.daftar,
        tampilPasien: tampilPasien,
        saatAksi: saatAksi,
      );
    }
    return _DaftarAlergi(
      daftar: vm.daftar,
      tampilPasien: tampilPasien,
      saatAksi: saatAksi,
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar lebar) - kolom berbasis flex agar selalu 100% lebar
// -----------------------------------------------------------------------------

Widget _susunBaris({
  required bool tampilPasien,
  required Widget alergi,
  required Widget pasien,
  required Widget keterangan,
  required Widget aksi,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(flex: 3, child: alergi),
      if (tampilPasien) Expanded(flex: 3, child: pasien),
      Expanded(flex: 5, child: keterangan),
      SizedBox(width: _lebarAksi, child: aksi),
    ],
  );
}

class _TabelAlergi extends StatelessWidget {
  final List<AlergiPasienModel> daftar;
  final bool tampilPasien;
  final void Function(_Aksi aksi, AlergiPasienModel alergi) saatAksi;

  const _TabelAlergi({
    required this.daftar,
    required this.tampilPasien,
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
              tampilPasien: tampilPasien,
              alergi: kepala('ALERGI'),
              pasien: kepala('PASIEN'),
              keterangan: kepala('KETERANGAN'),
              aksi: kepala('AKSI', rata: TextAlign.end),
            ),
          ),
        ),
        const Divider(),

        // ---- Baris data
        for (int i = 0; i < daftar.length; i++) ...[
          _BarisAlergi(
            alergi: daftar[i],
            tampilPasien: tampilPasien,
            saatAksi: saatAksi,
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _BarisAlergi extends StatelessWidget {
  final AlergiPasienModel alergi;
  final bool tampilPasien;
  final void Function(_Aksi aksi, AlergiPasienModel alergi) saatAksi;

  const _BarisAlergi({
    required this.alergi,
    required this.tampilPasien,
    required this.saatAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    const EdgeInsets jarakKanan = EdgeInsets.only(right: AppSpacing.s3);
    final bool ada = _adaKeterangan(alergi);

    return InkWell(
      onTap: () => saatAksi(_Aksi.lihat, alergi),
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        child: _susunBaris(
          tampilPasien: tampilPasien,

          // Identitas utama: lencana alergi
          alergi: Padding(
            padding: jarakKanan,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _LencanaAlergi(nama: alergi.namaAlergi),
            ),
          ),

          // Pasien pemilik catatan
          pasien: Padding(
            padding: jarakKanan,
            child: Row(
              children: [
                Icon(
                  Icons.person_outline,
                  size: 18,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    _teksPasien(alergi),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),

          // Keterangan
          keterangan: Padding(
            padding: jarakKanan,
            child: Text(
              ada ? alergi.keterangan!.trim() : 'Tidak ada keterangan',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ada
                  ? tema.textTheme.bodyMedium
                  : tema.textTheme.bodySmall
                      ?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),

          // Aksi: lihat, ubah, lainnya (rata kanan)
          aksi: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Lihat alergi ${alergi.namaAlergi}',
                icon: const Icon(Icons.visibility_outlined),
                onPressed: () => saatAksi(_Aksi.lihat, alergi),
              ),
              IconButton(
                tooltip: 'Ubah alergi ${alergi.namaAlergi}',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => saatAksi(_Aksi.ubah, alergi),
              ),
              _MenuLainnya(alergi: alergi, saatAksi: saatAksi, lengkap: false),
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

class _DaftarAlergi extends StatelessWidget {
  final List<AlergiPasienModel> daftar;
  final bool tampilPasien;
  final void Function(_Aksi aksi, AlergiPasienModel alergi) saatAksi;

  const _DaftarAlergi({
    required this.daftar,
    required this.tampilPasien,
    required this.saatAksi,
  });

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LencanaAlergi(nama: daftar[i].namaAlergi),
                        if (tampilPasien) ...[
                          const SizedBox(height: AppSpacing.s2),
                          _BarisInfo(
                            ikon: Icons.person_outline,
                            teks: _teksPasien(daftar[i]),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s1),
                        _BarisInfo(
                          ikon: Icons.notes_outlined,
                          teks: _adaKeterangan(daftar[i])
                              ? daftar[i].keterangan!.trim()
                              : 'Tidak ada keterangan',
                        ),
                      ],
                    ),
                  ),
                  _MenuLainnya(
                    alergi: daftar[i],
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

/// Lencana nama alergi: ikon peringatan + teks (warna bukan satu-satunya penanda).
class _LencanaAlergi extends StatelessWidget {
  final String nama;

  const _LencanaAlergi({required this.nama});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;
    final Color warna = gelap ? const Color(0xFFFCD34D) : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _warnaAlergi.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: warna),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              nama,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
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

/// Menu titik tiga. [lengkap] = true menambahkan "Lihat" dan "Ubah"
/// (dipakai di layar sempit yang tidak punya tombol terpisah).
class _MenuLainnya extends StatelessWidget {
  final AlergiPasienModel alergi;
  final void Function(_Aksi aksi, AlergiPasienModel alergi) saatAksi;
  final bool lengkap;

  const _MenuLainnya({
    required this.alergi,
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
      tooltip: 'Opsi lainnya untuk alergi ${alergi.namaAlergi}',
      icon: const Icon(Icons.more_vert),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      onSelected: (aksi) => saatAksi(aksi, alergi),
      itemBuilder: (context) => [
        if (lengkap) ...[
          _item(_Aksi.lihat, Icons.visibility_outlined, 'Lihat detail'),
          _item(_Aksi.ubah, Icons.edit_outlined, 'Ubah data'),
          const PopupMenuDivider(),
        ],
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
  final AlergiPasienViewModel vm;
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
  final String? tombolKedua;
  final VoidCallback? saatTombolKedua;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.saatTombol,
    this.genting = false,
    this.tombolKedua,
    this.saatTombolKedua,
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
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.s3,
                  runSpacing: AppSpacing.s2,
                  children: [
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
                    if (tombolKedua != null && saatTombolKedua != null)
                      OutlinedButton(
                        onPressed: saatTombolKedua,
                        child: Text(tombolKedua!),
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

/// Skeleton loader: bentuknya mengikuti tabel (layar lebar) atau daftar (sempit).
class _Kerangka extends StatefulWidget {
  final bool tabel;
  final bool tampilPasien;

  const _Kerangka({required this.tabel, required this.tampilPasien});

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
    if (!widget.tabel) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _batang(lebar: 130, tinggi: 24),
            const SizedBox(height: AppSpacing.s2),
            _batang(lebar: 160),
            const SizedBox(height: AppSpacing.s2),
            _batang(),
          ],
        ),
      );
    }

    Widget sel(int flex, Widget isi) {
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.s6),
          child: isi,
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
          sel(3, _batang(tinggi: 24)),
          if (widget.tampilPasien) sel(3, _batang()),
          sel(5, _batang()),
          const SizedBox(width: _lebarAksi),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Memuat data alergi pasien',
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