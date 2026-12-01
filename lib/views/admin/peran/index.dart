import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/peran_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/peran_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar Peran (Admin).  Rute: AppRoutes.adminPeran  (/admin/peran)
///
/// Mengikuti CRUD_DESIGN.md:
///   1. Header (judul + deskripsi | tombol "+ Tambah Peran")
///   2. 4 kartu KPI (ikon pastel di kiri)
///   3. Bar pencarian
///   4. Tabel full-width (di layar sempit berubah jadi daftar kartu)
///   5. Footer: info jumlah data | paginasi
///
/// ---------------------------------------------------------------------------
/// KONTRAK PeranViewModel (extends BaseViewModel) YANG DIBUTUHKAN HALAMAN INI
/// ---------------------------------------------------------------------------
///   List<PeranModel> daftar;           // isi halaman saat ini
///   int halamanSekarang;               // mulai dari 1
///   int halamanTerakhir;
///   int total;                         // total data di server
///   Future<bool> muat({int halaman = 1, String? cari});   // pakai jalankan()
///   Future<bool> hapus(int id);                           // pakai kirim()
///
/// PeranModel: id, namaPeran, keterangan (String?).
/// Sesuaikan nama field di bawah bila berbeda.
///
/// Catatan: view model dibuat di halaman ini, sehingga setiap kembali dari
/// halaman create/edit/show (context.go) daftar otomatis dimuat ulang.
class AdminPeranIndex extends StatelessWidget {
  const AdminPeranIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PeranViewModel>(
      create: (_) => PeranViewModel()..muat(),
      child: const _PeranIndexBody(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Peran bawaan: dilindungi server (tidak boleh dihapus / diganti nama).
const Set<String> _peranBawaan = {'admin', 'bidan', 'staf', 'owner'};

bool _apakahBawaan(PeranModel p) =>
    _peranBawaan.contains(p.namaPeran.toLowerCase());

String _kapital(String teks) {
  if (teks.isEmpty) return teks;
  return teks[0].toUpperCase() + teks.substring(1);
}

/// Pasangan warna pastel (latar + isi) ala Tailwind.
class _Pastel {
  final Color latar;
  final Color isi;
  const _Pastel(this.latar, this.isi);
}

const _Pastel _sky = _Pastel(Color(0xFFE0F2FE), Color(0xFF0369A1));
const _Pastel _emerald = _Pastel(Color(0xFFD1FAE5), Color(0xFF047857));
const _Pastel _amber = _Pastel(Color(0xFFFEF3C7), Color(0xFFB45309));
final _Pastel _pink = _Pastel(AppColors.pink[100]!, AppColors.pink[700]!);
final _Pastel _abu = _Pastel(AppColors.slate[100]!, AppColors.slate[700]!);

/// Warna ikon tiap peran bawaan; peran kustom memakai abu-abu.
_Pastel _warnaPeran(String nama) {
  switch (nama.toLowerCase()) {
    case 'admin':
      return _pink;
    case 'bidan':
      return _sky;
    case 'staf':
      return _emerald;
    case 'owner':
      return _amber;
    default:
      return _abu;
  }
}

// Lebar kolom tabel (header & baris memakai angka yang sama agar sejajar).
const int _flexNama = 3;
const double _lebarId = 72;
const int _flexJenis = 2;
const int _flexKeterangan = 5;
const double _lebarAksi = 152; // 3 tombol x 48dp (target sentuh minimum)

/// Ringkasan angka untuk kartu KPI.
class _Ringkasan {
  final int total;
  final int bawaan;
  final int kustom;
  final int tanpaKeterangan;
  const _Ringkasan(this.total, this.bawaan, this.kustom, this.tanpaKeterangan);
}

// =============================================================================
// HALAMAN
// =============================================================================

class _PeranIndexBody extends StatefulWidget {
  const _PeranIndexBody();

  @override
  State<_PeranIndexBody> createState() => _PeranIndexBodyState();
}

class _PeranIndexBodyState extends State<_PeranIndexBody> {
  final TextEditingController _cariCtrl = TextEditingController();
  Timer? _tunda; // debounce pencarian
  String _cari = '';

  /// Angka KPI terakhir TANPA filter pencarian, supaya kartu tidak
  /// berubah-ubah saat pengguna mengetik di kolom cari.
  _Ringkasan? _ringkasanTerakhir;

  @override
  void dispose() {
    _tunda?.cancel();
    _cariCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatCariBerubah(String teks) {
    setState(() {}); // memperbarui tombol hapus-teks (X)
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _cari = teks.trim();
      context.read<PeranViewModel>().muat(halaman: 1, cari: _cari);
    });
  }

  void _cariSekarang(String teks) {
    _tunda?.cancel();
    _cari = teks.trim();
    context.read<PeranViewModel>().muat(halaman: 1, cari: _cari);
  }

  void _hapusPencarian() {
    _tunda?.cancel();
    _cariCtrl.clear();
    setState(() {});
    _cari = '';
    context.read<PeranViewModel>().muat(halaman: 1);
  }

  void _pindahHalaman(int halaman) {
    context.read<PeranViewModel>().muat(halaman: halaman, cari: _cari);
  }

  void _muatUlang() {
    final vm = context.read<PeranViewModel>();
    vm.muat(halaman: vm.halamanSekarang, cari: _cari);
  }

  Future<void> _hapus(PeranModel peran) async {
    final vm = context.read<PeranViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: _kapital(peran.namaPeran),
    );
    if (!yakin || !mounted) return;

    final bool berhasil = await vm.hapus(peran.id);
    if (!mounted) return;

    if (berhasil) {
      Notifier.sukses(
        context,
        'Peran "${_kapital(peran.namaPeran)}" berhasil dihapus.',
      );
      // Jika yang dihapus adalah data terakhir di halaman, mundur satu halaman.
      int halaman = vm.halamanSekarang;
      if (vm.daftar.length <= 1 && halaman > 1) halaman--;
      await vm.muat(halaman: halaman, cari: _cari);
    } else {
      // 409 (masih dipakai pengguna) / 403 (peran bawaan) -> pesan dari server.
      Notifier.gagal(context, vm.pesanError ?? 'Peran tidak dapat dihapus.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  _Ringkasan _hitungRingkasan(PeranViewModel vm) {
    // Saat mencari, pakai angka terakhir tanpa filter (jika ada).
    if (_cari.isNotEmpty && _ringkasanTerakhir != null) {
      return _ringkasanTerakhir!;
    }

    int bawaan = 0;
    int tanpaKet = 0;
    for (final p in vm.daftar) {
      if (_apakahBawaan(p)) bawaan++;
      if ((p.keterangan ?? '').trim().isEmpty) tanpaKet++;
    }
    final int total = vm.total > vm.daftar.length ? vm.total : vm.daftar.length;
    final hasil = _Ringkasan(total, bawaan, total - bawaan, tanpaKet);

    if (_cari.isEmpty && !vm.sedangMemuat && !vm.adaError) {
      _ringkasanTerakhir = hasil;
    }
    return hasil;
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PeranViewModel>();
    final bool pertamaKali = vm.sedangMemuat && vm.daftar.isEmpty;
    final _Ringkasan? ringkasan =
        (pertamaKali || (vm.adaError && vm.daftar.isEmpty))
            ? null
            : _hitungRingkasan(vm);

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(onTambah: () => context.go(AppRoutes.adminPeranCreate)),
            const SizedBox(height: AppSpacing.s6),
            _BarisKpi(ringkasan: ringkasan),
            const SizedBox(height: AppSpacing.s6),
            _KartuDaftar(
              pencarian: _bangunPencarian(context),
              memuatUlang: vm.sibuk && vm.daftar.isNotEmpty,
              isi: _bangunIsi(context, vm),
              footer: vm.daftar.isEmpty ? null : _bangunFooter(context, vm),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bangunPencarian(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s4),
      child: Semantics(
        textField: true,
        label: 'Cari peran',
        child: TextField(
          controller: _cariCtrl,
          onChanged: _saatCariBerubah,
          onSubmitted: _cariSekarang,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari nama peran atau keterangan...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _cariCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close),
                    onPressed: _hapusPencarian,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _bangunIsi(BuildContext context, PeranViewModel vm) {
    // 1) Pemuatan pertama -> skeleton berbentuk tabel
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      return const _SkeletonDaftar();
    }

    // 2) Gagal dan belum ada data -> pesan + tombol coba lagi
    if (vm.adaError && vm.daftar.isEmpty) {
      return _KeadaanError(
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        jaringan: vm.error?.masalahJaringan ?? false,
        onCobaLagi: _muatUlang,
      );
    }

    // 3) Tidak ada data
    if (vm.daftar.isEmpty) {
      return _cari.isEmpty
          ? _KeadaanKosong(
              ikon: Icons.badge_outlined,
              judul: 'Belum ada peran',
              pesan: 'Tambahkan peran pertama untuk mulai mengatur hak akses.',
              labelAksi: 'Tambah Peran',
              onAksi: () => context.go(AppRoutes.adminPeranCreate),
            )
          : _KeadaanKosong(
              ikon: Icons.search_off,
              judul: 'Peran tidak ditemukan',
              pesan: 'Tidak ada hasil untuk "$_cari". Coba kata kunci lain.',
              labelAksi: 'Hapus pencarian',
              onAksi: _hapusPencarian,
            );
    }

    // 4) Ada data: tabel (lebar) atau kartu (sempit)
    return LayoutBuilder(
      builder: (context, kendala) {
        final bool lebar = kendala.maxWidth >= 720;
        return lebar
            ? _TabelPeran(
                daftar: vm.daftar,
                onLihat: _keLihat,
                onUbah: _keUbah,
                onHapus: _hapus,
              )
            : _DaftarKartuPeran(
                daftar: vm.daftar,
                onLihat: _keLihat,
                onUbah: _keUbah,
                onHapus: _hapus,
              );
      },
    );
  }

  void _keLihat(PeranModel p) => context.go(AppRoutes.toAdminPeranShow('${p.id}'));
  void _keUbah(PeranModel p) => context.go(AppRoutes.toAdminPeranEdit('${p.id}'));

  Widget _bangunFooter(BuildContext context, PeranViewModel vm) {
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;
    final bool adaSebelumnya = vm.halamanSekarang > 1;
    final bool adaBerikutnya = vm.halamanSekarang < terakhir;
    final bool sibuk = vm.sibuk;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman ${vm.halamanSekarang} dari $terakhir - Total ${vm.total} data',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: (adaSebelumnya && !sibuk)
                ? () => _pindahHalaman(vm.halamanSekarang - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: (adaBerikutnya && !sibuk)
                ? () => _pindahHalaman(vm.halamanSekarang + 1)
                : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// ZONA 1: HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;
  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Data Peran', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola peran dan hak akses yang dapat diberikan ke pengguna.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Peran'),
    );

    return LayoutBuilder(
      builder: (context, kendala) {
        if (kendala.maxWidth >= 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: judul),
              const SizedBox(width: AppSpacing.s4),
              tombol,
            ],
          );
        }
        // Layar sempit: tombol penuh di bawah judul (mudah dijangkau jempol).
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [judul, const SizedBox(height: AppSpacing.s4), tombol],
        );
      },
    );
  }
}

// =============================================================================
// ZONA 2: KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final _Ringkasan? ringkasan; // null = sedang memuat / belum ada data
  const _BarisKpi({required this.ringkasan});

  @override
  Widget build(BuildContext context) {
    String angka(int? n) => n == null ? '-' : '$n';

    final kartu = <_KartuKpi>[
      _KartuKpi(
        label: 'Total Peran',
        nilai: angka(ringkasan?.total),
        ikon: Icons.badge_outlined,
        warna: _sky,
      ),
      _KartuKpi(
        label: 'Peran Bawaan',
        nilai: angka(ringkasan?.bawaan),
        ikon: Icons.verified_user_outlined,
        warna: _emerald,
      ),
      _KartuKpi(
        label: 'Belum Ada Keterangan',
        nilai: angka(ringkasan?.tanpaKeterangan),
        ikon: Icons.edit_note_outlined,
        warna: _amber,
      ),
      _KartuKpi(
        label: 'Peran Kustom',
        nilai: angka(ringkasan?.kustom),
        ikon: Icons.tune_outlined,
        warna: _pink,
      ),
    ];

    return LayoutBuilder(
      builder: (context, kendala) {
        const double jarak = AppSpacing.s4;
        final int kolom = kendala.maxWidth >= 900 ? 4 : 2;
        final double lebar = (kendala.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: k),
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
  final _Pastel warna;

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
                color: warna.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: warna.isi),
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
                  const SizedBox(height: 2),
                  Text(
                    nilai,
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
// ZONA 3-5: KARTU PEMBUNGKUS (pencarian + isi + footer)
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final Widget pencarian;
  final Widget isi;
  final Widget? footer;
  final bool memuatUlang; // true: data lama masih tampil, sedang disegarkan

  const _KartuDaftar({
    required this.pencarian,
    required this.isi,
    required this.footer,
    required this.memuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pencarian,
          // Indikator kecil: sistem memberi tahu bahwa data sedang diperbarui.
          SizedBox(
            height: 2,
            child: memuatUlang ? const LinearProgressIndicator() : null,
          ),
          const Divider(height: 1),
          isi,
          if (footer != null) ...[const Divider(height: 1), footer!],
        ],
      ),
    );
  }
}

// =============================================================================
// TABEL (LAYAR LEBAR)
// =============================================================================

typedef _AksiPeran = void Function(PeranModel peran);

class _TabelPeran extends StatelessWidget {
  final List<PeranModel> daftar;
  final _AksiPeran onLihat;
  final _AksiPeran onUbah;
  final _AksiPeran onHapus;

  const _TabelPeran({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gayaHeader = tema.textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Header kolom
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              Expanded(flex: _flexNama, child: Text('PERAN', style: gayaHeader)),
              SizedBox(width: _lebarId, child: Text('ID', style: gayaHeader)),
              Expanded(flex: _flexJenis, child: Text('JENIS', style: gayaHeader)),
              Expanded(
                flex: _flexKeterangan,
                child: Text('KETERANGAN', style: gayaHeader),
              ),
              SizedBox(
                width: _lebarAksi,
                child: Text('AKSI', style: gayaHeader, textAlign: TextAlign.end),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // ---- Baris data
        for (int i = 0; i < daftar.length; i++) ...[
          _BarisTabel(
            peran: daftar[i],
            onLihat: onLihat,
            onUbah: onUbah,
            onHapus: onHapus,
          ),
          if (i < daftar.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final PeranModel peran;
  final _AksiPeran onLihat;
  final _AksiPeran onUbah;
  final _AksiPeran onHapus;

  const _BarisTabel({
    required this.peran,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String ket = (peran.keterangan ?? '').trim();

    return Semantics(
      button: true,
      label: 'Lihat detail peran ${_kapital(peran.namaPeran)}',
      child: InkWell(
        onTap: () => onLihat(peran),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s2,
          ),
          child: Row(
            children: [
              Expanded(flex: _flexNama, child: _NamaPeran(peran: peran)),
              SizedBox(
                width: _lebarId,
                child: Text('#${peran.id}', style: tema.textTheme.bodySmall),
              ),
              Expanded(
                flex: _flexJenis,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _BadgeJenis(bawaan: _apakahBawaan(peran)),
                ),
              ),
              Expanded(
                flex: _flexKeterangan,
                child: _TeksKeterangan(keterangan: ket),
              ),
              SizedBox(
                width: _lebarAksi,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _AksiBaris(
                    peran: peran,
                    onLihat: onLihat,
                    onUbah: onUbah,
                    onHapus: onHapus,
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
// DAFTAR KARTU (LAYAR SEMPIT)
// =============================================================================

class _DaftarKartuPeran extends StatelessWidget {
  final List<PeranModel> daftar;
  final _AksiPeran onLihat;
  final _AksiPeran onUbah;
  final _AksiPeran onHapus;

  const _DaftarKartuPeran({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          InkWell(
            onTap: () => onLihat(daftar[i]),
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
                  _NamaPeran(peran: daftar[i]),
                  const SizedBox(height: AppSpacing.s2),
                  Row(
                    children: [
                      _BadgeJenis(bawaan: _apakahBawaan(daftar[i])),
                      const SizedBox(width: AppSpacing.s2),
                      Text('#${daftar[i].id}', style: tema.textTheme.bodySmall),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  _TeksKeterangan(
                    keterangan: (daftar[i].keterangan ?? '').trim(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _AksiBaris(
                      peran: daftar[i],
                      onLihat: onLihat,
                      onUbah: onUbah,
                      onHapus: onHapus,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < daftar.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Ikon berwarna + nama peran.
class _NamaPeran extends StatelessWidget {
  final PeranModel peran;
  const _NamaPeran({required this.peran});

  @override
  Widget build(BuildContext context) {
    final warna = _warnaPeran(peran.namaPeran);

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: warna.latar,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(Icons.badge_outlined, size: 20, color: warna.isi),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Text(
            _kapital(peran.namaPeran),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Badge jenis peran. Tidak hanya warna: ada ikon + teks (ramah buta warna).
class _BadgeJenis extends StatelessWidget {
  final bool bawaan;
  const _BadgeJenis({required this.bawaan});

  @override
  Widget build(BuildContext context) {
    final warna = bawaan ? _sky : _pink;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: warna.latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            bawaan ? Icons.lock_outline : Icons.edit_outlined,
            size: 14,
            color: warna.isi,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            bawaan ? 'Bawaan' : 'Kustom',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warna.isi,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeksKeterangan extends StatelessWidget {
  final String keterangan;
  const _TeksKeterangan({required this.keterangan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    if (keterangan.isEmpty) {
      return Text(
        'Belum ada keterangan',
        style: tema.textTheme.bodyMedium?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    return Text(
      keterangan,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: tema.textTheme.bodyMedium,
    );
  }
}

/// Mata (lihat) - Pensil (ubah) - Titik tiga (hapus).
class _AksiBaris extends StatelessWidget {
  final PeranModel peran;
  final _AksiPeran onLihat;
  final _AksiPeran onUbah;
  final _AksiPeran onHapus;

  const _AksiBaris({
    required this.peran,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final bool bawaan = _apakahBawaan(peran);
    final String nama = _kapital(peran.namaPeran);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail $nama',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(peran),
        ),
        IconButton(
          tooltip: 'Ubah $nama',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => onUbah(peran),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya untuk $nama',
          icon: const Icon(Icons.more_vert),
          onSelected: (nilai) {
            if (nilai == 'hapus') onHapus(peran);
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              value: 'hapus',
              enabled: !bawaan, // pencegahan error: peran bawaan dilindungi
              child: Row(
                children: [
                  Icon(
                    bawaan ? Icons.lock_outline : Icons.delete_outline,
                    size: 20,
                    color: bawaan ? null : AppColors.danger,
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Flexible(
                    child: Text(
                      bawaan ? 'Hapus (peran bawaan dilindungi)' : 'Hapus',
                      style: TextStyle(
                        color: bawaan ? null : AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// KEADAAN: KOSONG, ERROR, MEMUAT
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String labelAksi;
  final VoidCallback onAksi;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.labelAksi,
    required this.onAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s10),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton(onPressed: onAksi, child: Text(labelAksi)),
          ],
        ),
      ),
    );
  }
}

class _KeadaanError extends StatelessWidget {
  final String pesan;
  final bool jaringan;
  final VoidCallback onCobaLagi;

  const _KeadaanError({
    required this.pesan,
    required this.jaringan,
    required this.onCobaLagi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s10),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              jaringan ? Icons.wifi_off_outlined : Icons.error_outline,
              size: 48,
              color: AppColors.danger,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text('Data gagal dimuat', style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s4),
            FilledButton.icon(
              onPressed: onCobaLagi,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton: bentuknya meniru baris tabel supaya tidak ada lompatan tata letak.
class _SkeletonDaftar extends StatefulWidget {
  const _SkeletonDaftar();

  @override
  State<_SkeletonDaftar> createState() => _SkeletonDaftarState();
}

class _SkeletonDaftarState extends State<_SkeletonDaftar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.mdAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data peran',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_ctrl),
          child: Column(
            children: [
              for (int i = 0; i < 5; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s4,
                    vertical: AppSpacing.s4,
                  ),
                  child: Row(
                    children: [
                      _batang(lebar: 36, tinggi: 36),
                      const SizedBox(width: AppSpacing.s3),
                      Expanded(flex: 2, child: _batang()),
                      const SizedBox(width: AppSpacing.s6),
                      Expanded(flex: 1, child: _batang()),
                      const SizedBox(width: AppSpacing.s6),
                      Expanded(flex: 4, child: _batang()),
                    ],
                  ),
                ),
                if (i < 4) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ),
    );
  }
}