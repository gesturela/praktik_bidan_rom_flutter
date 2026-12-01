import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemeriksaan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/pemeriksaan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN INDEX PEMERIKSAAN (PERAN BIDAN)
//
// Lokasi : lib/views/bidan/pemeriksaan/index.dart
// Route  : AppRoutes.bidanPemeriksaan  (dibungkus BidanLayout lewat ShellRoute)
//
// Susunan halaman (mengikuti CRUD_DESIGN.md, semua full-width):
//   1. Header         : judul + deskripsi (kiri), tombol "+ Tambah" (kanan)
//   2. Kartu KPI      : 4 kartu, ikon pastel di kiri
//   3. Bar pencarian  : search + filter status
//   4. Data           : tabel (layar lebar) / daftar kartu (layar sempit)
//   5. Footer         : info halaman + tombol paginasi
//
// KONTRAK VIEW MODEL (view_models/bidan/pemeriksaan_view_model.dart)
// Halaman ini hanya MEMBACA anggota berikut, tidak memanggil service langsung:
//
//   // dari BaseViewModel
//   bool sedangMemuat;  bool adaError;  String? pesanError;
//   ApiException? error;  void bersihkanError();
//
//   // milik PemeriksaanViewModel
//   List<PemeriksaanModel> daftar;
//   int halamanSekarang;  int halamanTerakhir;  int total;
//   bool get adaHalamanBerikutnya;
//   Future<void> muat({int halaman = 1, String cari = '', String? status});
//   Future<bool> selesai(PemeriksaanModel pemeriksaan);   // true = berhasil
//
// Jika view model dibuat/disediakan di router (bukan di sini), hapus
// ChangeNotifierProvider di BidanPemeriksaanIndex dan langsung kembalikan
// _Halaman().
// =============================================================================

class BidanPemeriksaanIndex extends StatelessWidget {
  const BidanPemeriksaanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PemeriksaanViewModel>(
      create: (_) => PemeriksaanViewModel()..muat(),
      child: const _Halaman(),
    );
  }
}

// =============================================================================
// ADAPTER MODEL -> TAMPILAN
//
// SATU-SATUNYA tempat yang menyentuh field PemeriksaanModel. Jika nama field
// di model Anda berbeda, cukup ubah di factory _Baris.dari() di bawah ini.
//
// Field yang diasumsikan ada di PemeriksaanModel (camelCase dari kolom SQL):
//   id, kunjunganId, beratBadanKg, tinggiBadanCm, tekananSistolik,
//   tekananDiastolik, keluhanUtama, diagnosa, kontrolBerikutnya
// Field relasi (dikirim API lewat join / resource):
//   namaPasien, tanggalKunjungan, noAntrian, statusKunjungan
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Teks tidak kosong, atau null.
String? _teks(Object? nilai) {
  if (nilai == null) {
    return null;
  }
  final String hasil = nilai.toString().trim();
  if (hasil.isEmpty || hasil == 'null') {
    return null;
  }
  return hasil;
}

/// Mengubah int / double / String menjadi angka, atau null.
num? _angka(Object? nilai) {
  if (nilai is num) {
    return nilai;
  }
  if (nilai is String) {
    return num.tryParse(nilai);
  }
  return null;
}

/// 55.0 -> "55", 55.5 -> "55.5"
String _rapi(num nilai) {
  if (nilai == nilai.roundToDouble()) {
    return nilai.toStringAsFixed(0);
  }
  return nilai.toString();
}

/// "2026-12-02" -> "2 Des 2026"
String? _tanggal(Object? nilai) {
  final String? teks = _teks(nilai);
  if (teks == null) {
    return null;
  }
  final DateTime? t = DateTime.tryParse(teks);
  if (t == null) {
    return teks;
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

/// Satu baris data siap tampil (sudah berupa teks).
class _Baris {
  final PemeriksaanModel model;
  final String id;
  final String pasien;
  final String? tanggal;
  final String? noAntrian;
  final String status; // huruf kecil: diperiksa / selesai / batal / ...
  final String? tekanan; // "120/80"
  final bool tekananTinggi;
  final String? beratBadan;
  final String? tinggiBadan;
  final String? keluhan;
  final String? diagnosa;
  final String? kontrol;

  const _Baris({
    required this.model,
    required this.id,
    required this.pasien,
    required this.tanggal,
    required this.noAntrian,
    required this.status,
    required this.tekanan,
    required this.tekananTinggi,
    required this.beratBadan,
    required this.tinggiBadan,
    required this.keluhan,
    required this.diagnosa,
    required this.kontrol,
  });

  factory _Baris.dari(PemeriksaanModel m, Map<String, dynamic> r) {
    final num? sistolik = _angka(m.tekananSistolik);
    final num? diastolik = _angka(m.tekananDiastolik);
    final num? berat = _angka(m.beratBadanKg);
    final num? tinggi = _angka(m.tinggiBadanCm);

    String? tekanan;
    bool tinggiTekanan = false;
    if (sistolik != null && diastolik != null) {
      tekanan = '${_rapi(sistolik)}/${_rapi(diastolik)}';
      tinggiTekanan = sistolik >= 140 || diastolik >= 90;
    }

    return _Baris(
      model: m,
      id: m.id.toString(),
      pasien: _teks(r['nama_pasien']) ?? 'Kunjungan #${m.kunjunganId}',
      tanggal: _tanggal(r['tanggal_kunjungan']),
      noAntrian: _teks(r['no_antrian']),
      status: (_teks(r['status_kunjungan']) ?? '').toLowerCase(),
      tekanan: tekanan,
      tekananTinggi: tinggiTekanan,
      beratBadan: berat == null ? null : _rapi(berat),
      tinggiBadan: tinggi == null ? null : _rapi(tinggi),
      keluhan: _teks(m.keluhanUtama),
      diagnosa: _teks(m.diagnosa),
      kontrol: _tanggal(m.kontrolBerikutnya),
    );
  }

  /// Pemeriksaan yang sudah selesai / batal tidak perlu ditandai selesai lagi.
  bool get bisaSelesai => status != 'selesai' && status != 'batal';
}

// =============================================================================
// WARNA & LENCANA (BADGE)
// Warna TIDAK menjadi satu-satunya penanda: setiap lencana selalu membawa
// ikon + teks (aman bagi pengguna buta warna), dan kontras diset per mode.
// =============================================================================

class _Nada {
  final Color terang; // untuk mode terang (tingkat 700)
  final Color gelap; // untuk mode gelap (tingkat 300)

  const _Nada(this.terang, this.gelap);

  Color teks(BuildContext context) {
    final bool modeGelap = Theme.of(context).brightness == Brightness.dark;
    return modeGelap ? gelap : terang;
  }

  Color latar(BuildContext context) => teks(context).withValues(alpha: 0.12);
}

const _Nada _nadaBiru = _Nada(Color(0xFF0369A1), Color(0xFF7DD3FC));
const _Nada _nadaHijau = _Nada(Color(0xFF047857), Color(0xFF6EE7B7));
const _Nada _nadaKuning = _Nada(Color(0xFFB45309), Color(0xFFFCD34D));
const _Nada _nadaPink = _Nada(Color(0xFFBE185D), Color(0xFFF9A8D4));
const _Nada _nadaMerah = _Nada(Color(0xFFB91C1C), Color(0xFFFCA5A5));
const _Nada _nadaAbu = _Nada(Color(0xFF475569), Color(0xFFCBD5E1));

class _Lencana extends StatelessWidget {
  final String label;
  final IconData ikon;
  final _Nada nada;

  const _Lencana({required this.label, required this.ikon, required this.nada});

  /// Lencana status dari nilai status kunjungan.
  factory _Lencana.status(String status) {
    if (status == 'diperiksa') {
      return const _Lencana(
        label: 'Sedang Diperiksa',
        ikon: Icons.hourglass_top_outlined,
        nada: _nadaKuning,
      );
    } else if (status == 'selesai') {
      return const _Lencana(
        label: 'Selesai',
        ikon: Icons.check_circle_outline,
        nada: _nadaHijau,
      );
    } else if (status == 'batal') {
      return const _Lencana(
        label: 'Batal',
        ikon: Icons.cancel_outlined,
        nada: _nadaMerah,
      );
    }
    return _Lencana(
      label: status.isEmpty
          ? 'Belum ada status'
          : status[0].toUpperCase() + status.substring(1),
      ikon: Icons.schedule,
      nada: _nadaAbu,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = nada.teks(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: nada.latar(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.s1),
          Text(
            label,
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

// =============================================================================
// STATE HALAMAN
// =============================================================================

class _Halaman extends StatefulWidget {
  const _Halaman();

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  final TextEditingController _cari = TextEditingController();
  Timer? _tunda; // debounce pencarian
  String _status = ''; // '' = semua status

  @override
  void dispose() {
    _tunda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  bool get _sedangDifilter => _cari.text.trim().isNotEmpty || _status.isNotEmpty;

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    return context.read<PemeriksaanViewModel>().muat(
          halaman: halaman,
          cari: _cari.text.trim(),
          status: _status.isEmpty ? null : _status,
        );
  }

  /// Menunggu pengguna berhenti mengetik (400 ms) sebelum memanggil API.
  void _saatMengetik(String _) {
    setState(() {}); // memperbarui tombol hapus (x) pada kolom cari
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _muat();
      }
    });
  }

  void _atur() {
    _tunda?.cancel();
    _cari.clear();
    setState(() => _status = '');
    _muat();
  }

  Future<void> _tandaiSelesai(_Baris b) async {
    final PemeriksaanViewModel vm = context.read<PemeriksaanViewModel>();

    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Tandai selesai?',
      pesan: 'Pemeriksaan untuk "${b.pasien}" akan ditandai selesai.',
      teksYa: 'Ya, Selesaikan',
      warnaYa: AppColors.success,
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.selesai(b.model);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pemeriksaan "${b.pasien}" ditandai selesai.');
      await _muat(halaman: vm.halamanSekarang);
    } else {
      Notifier.gagal(
        context,
        vm.pesanError ?? 'Pemeriksaan gagal ditandai selesai.',
      );
      vm.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final PemeriksaanViewModel vm = context.watch<PemeriksaanViewModel>();

    final List<_Baris> baris = [];
    for (final item in vm.daftar) {
      baris.add(_Baris.dari(item, vm.relasi(item.id)));
    }

    final bool pertamaMemuat = vm.sedangMemuat && baris.isEmpty;
    final bool gagalTanpaData = vm.adaError && baris.isEmpty;

    // Hitung ringkasan dari data yang sedang dimuat (halaman ini).
    int selesai = 0;
    int diperiksa = 0;
    int adaKontrol = 0;
    for (final b in baris) {
      if (b.status == 'selesai') {
        selesai++;
      }
      if (b.status == 'diperiksa') {
        diperiksa++;
      }
      if (b.kontrol != null) {
        adaKontrol++;
      }
    }

    String nilai(int angka) => gagalTanpaData ? '-' : '$angka';

    final _Aksi aksi = _Aksi(
      lihat: (b) => context.go(AppRoutes.toBidanPemeriksaanShow(b.id)),
      ubah: (b) => context.go(AppRoutes.toBidanPemeriksaanEdit(b.id)),
      selesai: _tandaiSelesai,
      resep: (b) => context.go(AppRoutes.toBidanResep(pemeriksaanId: b.id)),
      imunisasi: (b) =>
          context.go(AppRoutes.toBidanImunisasi(pemeriksaanId: b.id)),
      kb: (b) => context.go(AppRoutes.toBidanKbShow(b.id)),
    );

    Widget isiData;
    if (pertamaMemuat) {
      isiData = const _SkeletonData();
    } else if (gagalTanpaData) {
      isiData = _PanelStatus(
        ikon: (vm.error?.masalahJaringan ?? false)
            ? Icons.cloud_off_outlined
            : Icons.error_outline,
        judul: 'Data tidak dapat dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        tombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: () => _muat(),
      );
    } else if (baris.isEmpty) {
      isiData = _PanelStatus(
        ikon: _sedangDifilter
            ? Icons.search_off
            : Icons.monitor_heart_outlined,
        judul: _sedangDifilter
            ? 'Tidak ada hasil yang cocok'
            : 'Belum ada data pemeriksaan',
        pesan: _sedangDifilter
            ? 'Coba kata kunci lain atau atur ulang pencarian.'
            : 'Pemeriksaan akan muncul di sini setelah pasien diperiksa.',
        tombol: _sedangDifilter ? 'Atur Ulang' : '+ Tambah Pemeriksaan',
        ikonTombol: _sedangDifilter ? Icons.filter_alt_off_outlined : null,
        onTombol: _sedangDifilter
            ? _atur
            : () => context.go(AppRoutes.bidanPemeriksaanCreate),
      );
    } else {
      isiData = LayoutBuilder(
        builder: (context, k) {
          if (k.maxWidth >= 760) {
            return _TabelData(baris: baris, aksi: aksi);
          }
          return _DaftarKartu(baris: baris, aksi: aksi);
        },
      );
    }

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- 1. Header
              _Header(
                onTambah: () => context.go(AppRoutes.bidanPemeriksaanCreate),
              ),
              const SizedBox(height: AppSpacing.s6),

              // ---- 2. Kartu KPI
              if (pertamaMemuat)
                const _SkeletonKpi()
              else
                _BarisKpi(
                  kartu: [
                    _DataKpi(
                      ikon: Icons.monitor_heart_outlined,
                      label: 'Total Pemeriksaan',
                      nilai: gagalTanpaData ? '-' : '${vm.total}',
                      nada: _nadaBiru,
                    ),
                    _DataKpi(
                      ikon: Icons.check_circle_outline,
                      label: 'Selesai',
                      nilai: nilai(selesai),
                      catatan: 'di halaman ini',
                      nada: _nadaHijau,
                    ),
                    _DataKpi(
                      ikon: Icons.hourglass_top_outlined,
                      label: 'Sedang Diperiksa',
                      nilai: nilai(diperiksa),
                      catatan: 'di halaman ini',
                      nada: _nadaKuning,
                    ),
                    _DataKpi(
                      ikon: Icons.event_repeat_outlined,
                      label: 'Jadwal Kontrol',
                      nilai: nilai(adaKontrol),
                      catatan: 'di halaman ini',
                      nada: _nadaPink,
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.s6),

              // ---- 3. Pencarian & filter
              _BarFilter(
                kontrol: _cari,
                status: _status,
                onMengetik: _saatMengetik,
                onHapus: () {
                  _tunda?.cancel();
                  _cari.clear();
                  setState(() {});
                  _muat();
                },
                onStatus: (nilaiBaru) {
                  setState(() => _status = nilaiBaru);
                  _muat();
                },
              ),

              // Indikator tipis saat memuat ulang (tinggi tetap agar tidak "loncat").
              SizedBox(
                height: AppSpacing.s3,
                child: (vm.sedangMemuat && baris.isNotEmpty)
                    ? const Align(
                        alignment: Alignment.center,
                        child: LinearProgressIndicator(minHeight: 3),
                      )
                    : null,
              ),

              // Galat saat data lama masih tampil (mis. gagal pindah halaman).
              if (vm.adaError && baris.isNotEmpty) ...[
                _BannerError(
                  pesan: vm.pesanError ?? 'Terjadi kesalahan.',
                  onUlang: () => _muat(halaman: vm.halamanSekarang),
                ),
                const SizedBox(height: AppSpacing.s3),
              ],

              // ---- 4. Data
              isiData,

              // ---- 5. Footer & paginasi
              if (baris.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s4),
                _Footer(
                  halaman: vm.halamanSekarang,
                  terakhir: vm.halamanTerakhir,
                  total: vm.total,
                  sibuk: vm.sedangMemuat,
                  onSebelumnya: () => _muat(halaman: vm.halamanSekarang - 1),
                  onBerikutnya: () => _muat(halaman: vm.halamanSekarang + 1),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Kumpulan aksi baris (dikirim ke tabel & kartu agar keduanya konsisten).
class _Aksi {
  final void Function(_Baris) lihat;
  final void Function(_Baris) ubah;
  final Future<void> Function(_Baris) selesai;
  final void Function(_Baris) resep;
  final void Function(_Baris) imunisasi;
  final void Function(_Baris) kb;

  const _Aksi({
    required this.lihat,
    required this.ubah,
    required this.selesai,
    required this.resep,
    required this.imunisasi,
    required this.kb,
  });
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

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Data Pemeriksaan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Rekam pemeriksaan pasien: tanda vital, keluhan, diagnosa, dan jadwal kontrol.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Pemeriksaan'),
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: judul),
              const SizedBox(width: AppSpacing.s4),
              tombol,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            judul,
            const SizedBox(height: AppSpacing.s4),
            tombol,
          ],
        );
      },
    );
  }
}

// =============================================================================
// 2. KARTU KPI (ikon pastel di kiri, label kecil, angka tebal)
// =============================================================================

class _DataKpi {
  final IconData ikon;
  final String label;
  final String nilai;
  final String? catatan;
  final _Nada nada;

  const _DataKpi({
    required this.ikon,
    required this.label,
    required this.nilai,
    required this.nada,
    this.catatan,
  });
}

/// Jumlah kolom KPI mengikuti lebar area konten (bukan lebar layar),
/// karena sebagian layar dipakai sidebar.
int _kolomKpi(double lebar) {
  if (lebar >= 900) {
    return 4;
  }
  if (lebar >= 340) {
    return 2;
  }
  return 1;
}

class _BarisKpi extends StatelessWidget {
  final List<_DataKpi> kartu;

  const _BarisKpi({required this.kartu});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, k) {
        const double jarak = AppSpacing.s4;
        final int kolom = _kolomKpi(k.maxWidth);
        final double lebar = (k.maxWidth - jarak * (kolom - 1)) / kolom;

        final List<Widget> isi = [];
        for (final data in kartu) {
          isi.add(SizedBox(width: lebar, child: _KartuKpi(data: data)));
        }

        return Wrap(spacing: jarak, runSpacing: jarak, children: isi);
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

    // MergeSemantics: pembaca layar membacakan "Selesai, 3" sebagai satu kesatuan.
    return MergeSemantics(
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
                color: data.nada.latar(context),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.nada.teks(context)),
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
                  Text(
                    data.nilai,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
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
    );
  }
}

// =============================================================================
// 3. PENCARIAN & FILTER
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController kontrol;
  final String status;
  final ValueChanged<String> onMengetik;
  final VoidCallback onHapus;
  final ValueChanged<String> onStatus;

  const _BarFilter({
    required this.kontrol,
    required this.status,
    required this.onMengetik,
    required this.onHapus,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget pencarian = TextField(
      controller: kontrol,
      onChanged: onMengetik,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau diagnosa...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onHapus,
              ),
      ),
    );

    Widget filter(bool penuh) {
      return DropdownMenu<String>(
        initialSelection: status,
        label: const Text('Status'),
        leadingIcon: const Icon(Icons.filter_list),
        expandedInsets: penuh ? EdgeInsets.zero : null,
        width: penuh ? null : 220,
        requestFocusOnTap: false,
        onSelected: (nilai) => onStatus(nilai ?? ''),
        dropdownMenuEntries: const [
          DropdownMenuEntry<String>(value: '', label: 'Semua status'),
          DropdownMenuEntry<String>(value: 'diperiksa', label: 'Sedang Diperiksa'),
          DropdownMenuEntry<String>(value: 'selesai', label: 'Selesai'),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth >= 640) {
          return Row(
            children: [
              Expanded(child: pencarian),
              const SizedBox(width: AppSpacing.s3),
              filter(false),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pencarian,
            const SizedBox(height: AppSpacing.s3),
            filter(true),
          ],
        );
      },
    );
  }
}

// =============================================================================
// 4a. TABEL (layar lebar, full-width)
// Kolom: Pasien | Tanggal | Tanda Vital | Diagnosa & Keluhan | Status | Aksi
// =============================================================================

class _TabelData extends StatelessWidget {
  final List<_Baris> baris;
  final _Aksi aksi;

  const _TabelData({required this.baris, required this.aksi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<DataRow> barisTabel = [];
    for (final b in baris) {
      barisTabel.add(
        DataRow(
          cells: [
            // 1. Identitas utama (dapat ditekan -> detail)
            DataCell(
              onTap: () => aksi.lihat(b),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.pasien,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text('Pemeriksaan #${b.id}', style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ),

            // 2. Tanggal & nomor antrian
            DataCell(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.tanggal ?? '—'),
                  if (b.noAntrian != null)
                    Text('Antrian No. ${b.noAntrian}',
                        style: tema.textTheme.bodySmall),
                ],
              ),
            ),

            // 3. Tanda vital
            DataCell(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TeksTekanan(b: b),
                  Text(_ringkasTubuh(b), style: tema.textTheme.bodySmall),
                ],
              ),
            ),

            // 4. Diagnosa, keluhan, kontrol
            DataCell(
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.diagnosa ?? 'Belum ada diagnosa',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: b.diagnosa == null
                          ? TextStyle(color: tema.colorScheme.onSurfaceVariant)
                          : null,
                    ),
                    if (b.keluhan != null)
                      Text(
                        'Keluhan: ${b.keluhan}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                    if (b.kontrol != null)
                      Text('Kontrol: ${b.kontrol}',
                          style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
            ),

            // 5. Status
            DataCell(_Lencana.status(b.status)),

            // 6. Aksi (rata kanan)
            DataCell(_TombolAksi(b: b, aksi: aksi)),
          ],
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, k) {
          // minWidth = lebar kontainer -> tabel SELALU memenuhi 100% lebar.
          // Jika kolom lebih lebar dari layar, tabel bisa digeser ke samping.
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: k.maxWidth),
              child: DataTable(
                showCheckboxColumn: false,
                dataRowMinHeight: 64,
                dataRowMaxHeight: 96,
                columns: const [
                  DataColumn(label: Text('PASIEN')),
                  DataColumn(label: Text('TANGGAL')),
                  DataColumn(label: Text('TANDA VITAL')),
                  DataColumn(label: Text('DIAGNOSA & KELUHAN')),
                  DataColumn(label: Text('STATUS')),
                  DataColumn(label: Text('AKSI'), numeric: true),
                ],
                rows: barisTabel,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "BB 55 kg · TB 160 cm" (bagian yang kosong dilewati).
String _ringkasTubuh(_Baris b) {
  final List<String> bagian = [];
  if (b.beratBadan != null) {
    bagian.add('BB ${b.beratBadan} kg');
  }
  if (b.tinggiBadan != null) {
    bagian.add('TB ${b.tinggiBadan} cm');
  }
  if (bagian.isEmpty) {
    return 'BB/TB belum diisi';
  }
  return bagian.join(' · ');
}

/// Tekanan darah. Jika >= 140/90 mmHg, diberi ikon peringatan + teks merah
/// (ikon ikut menandai, jadi tidak hanya mengandalkan warna).
class _TeksTekanan extends StatelessWidget {
  final _Baris b;

  const _TeksTekanan({required this.b});

  @override
  Widget build(BuildContext context) {
    if (b.tekanan == null) {
      return const Text('TD belum diisi');
    }

    final Widget teks = Text(
      'TD ${b.tekanan} mmHg',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: b.tekananTinggi ? _nadaMerah.teks(context) : null,
      ),
    );

    if (!b.tekananTinggi) {
      return teks;
    }

    return Tooltip(
      message: 'Tekanan darah di atas 140/90 mmHg',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded,
              size: 16, color: _nadaMerah.teks(context)),
          const SizedBox(width: AppSpacing.s1),
          teks,
        ],
      ),
    );
  }
}

// =============================================================================
// TOMBOL AKSI BARIS: Lihat | Ubah | Lainnya (tanpa Hapus: rekam medis)
// =============================================================================

enum _MenuLain { selesai, resep, imunisasi, kb }

class _TombolAksi extends StatelessWidget {
  final _Baris b;
  final _Aksi aksi;

  const _TombolAksi({required this.b, required this.aksi});

  Widget _item(IconData ikon, String teks) {
    return Row(
      children: [
        Icon(ikon, size: 20),
        const SizedBox(width: AppSpacing.s3),
        Text(teks),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => aksi.lihat(b),
        ),
        IconButton(
          tooltip: 'Ubah pemeriksaan',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => aksi.ubah(b),
        ),
        PopupMenuButton<_MenuLain>(
          tooltip: 'Aksi lainnya',
          icon: const Icon(Icons.more_vert),
          onSelected: (pilihan) {
            if (pilihan == _MenuLain.selesai) {
              aksi.selesai(b);
            } else if (pilihan == _MenuLain.resep) {
              aksi.resep(b);
            } else if (pilihan == _MenuLain.imunisasi) {
              aksi.imunisasi(b);
            } else {
              aksi.kb(b);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _MenuLain.selesai,
              enabled: b.bisaSelesai,
              child: _item(Icons.task_alt, 'Tandai selesai'),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: _MenuLain.resep,
              child: _item(Icons.receipt_long_outlined, 'Lihat resep'),
            ),
            PopupMenuItem(
              value: _MenuLain.imunisasi,
              child: _item(Icons.vaccines_outlined, 'Lihat imunisasi'),
            ),
            PopupMenuItem(
              value: _MenuLain.kb,
              child: _item(Icons.family_restroom_outlined, 'Lihat pelayanan KB'),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// 4b. DAFTAR KARTU (layar sempit)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<_Baris> baris;
  final _Aksi aksi;

  const _DaftarKartu({required this.baris, required this.aksi});

  @override
  Widget build(BuildContext context) {
    final List<Widget> isi = [];
    for (final b in baris) {
      if (isi.isNotEmpty) {
        isi.add(const SizedBox(height: AppSpacing.s3));
      }
      isi.add(_KartuPemeriksaan(b: b, aksi: aksi));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: isi);
  }
}

class _KartuPemeriksaan extends StatelessWidget {
  final _Baris b;
  final _Aksi aksi;

  const _KartuPemeriksaan({required this.b, required this.aksi});

  Widget _info(BuildContext context, IconData ikon, String teks) {
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s1),
        Text(teks, style: tema.textTheme.bodySmall),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Material(
      color: tema.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.xlAll,
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => aksi.lihat(b),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.pasien,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        Text('Pemeriksaan #${b.id}',
                            style: tema.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s2),
                  _Lencana.status(b.status),
                ],
              ),
              const SizedBox(height: AppSpacing.s3),
              Wrap(
                spacing: AppSpacing.s4,
                runSpacing: AppSpacing.s2,
                children: [
                  _info(context, Icons.calendar_today_outlined,
                      b.tanggal ?? 'Tanggal belum ada'),
                  if (b.noAntrian != null)
                    _info(context, Icons.format_list_numbered,
                        'Antrian No. ${b.noAntrian}'),
                  _info(context, Icons.monitor_heart_outlined,
                      b.tekanan == null ? 'TD belum diisi' : 'TD ${b.tekanan} mmHg'),
                  _info(context, Icons.monitor_weight_outlined, _ringkasTubuh(b)),
                ],
              ),
              if (b.tekananTinggi) ...[
                const SizedBox(height: AppSpacing.s2),
                _Lencana(
                  label: 'Tekanan darah tinggi',
                  ikon: Icons.warning_amber_rounded,
                  nada: _nadaMerah,
                ),
              ],
              const SizedBox(height: AppSpacing.s3),
              Text(
                b.diagnosa ?? 'Belum ada diagnosa',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: b.diagnosa == null
                    ? TextStyle(color: tema.colorScheme.onSurfaceVariant)
                    : null,
              ),
              if (b.kontrol != null) ...[
                const SizedBox(height: AppSpacing.s1),
                Text('Kontrol berikutnya: ${b.kontrol}',
                    style: tema.textTheme.bodySmall),
              ],
              const Divider(height: AppSpacing.s6),
              Align(
                alignment: Alignment.centerRight,
                child: _TombolAksi(b: b, aksi: aksi),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 5. FOOTER & PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final int halaman;
  final int terakhir;
  final int total;
  final bool sibuk;
  final VoidCallback onSebelumnya;
  final VoidCallback onBerikutnya;

  const _Footer({
    required this.halaman,
    required this.terakhir,
    required this.total,
    required this.sibuk,
    required this.onSebelumnya,
    required this.onBerikutnya,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Tombol redup (disabled) di halaman batas atau saat sedang memuat.
    final bool bisaMundur = halaman > 1 && !sibuk;
    final bool bisaMaju = halaman < terakhir && !sibuk;

    final Widget info = Text(
      'Halaman $halaman dari $terakhir · Total $total data',
      style: tema.textTheme.bodySmall,
    );

    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: bisaMundur ? onSebelumnya : null,
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: bisaMaju ? onBerikutnya : null,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth >= 480) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [info, tombol],
          );
        }
        return Column(
          children: [info, const SizedBox(height: AppSpacing.s2), tombol],
        );
      },
    );
  }
}

// =============================================================================
// STATE: KOSONG / ERROR / BANNER
// =============================================================================

/// Dipakai untuk state kosong dan state error (tengah kontainer full-width).
class _PanelStatus extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String tombol;
  final IconData? ikonTombol;
  final VoidCallback onTombol;

  const _PanelStatus({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.tombol,
    required this.onTombol,
    this.ikonTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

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
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(ikon,
                size: 32, color: tema.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(judul,
              textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan,
              textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.s4),
          if (ikonTombol != null)
            OutlinedButton.icon(
              onPressed: onTombol,
              icon: Icon(ikonTombol),
              label: Text(tombol),
            )
          else
            FilledButton(onPressed: onTombol, child: Text(tombol)),
        ],
      ),
    );
  }
}

class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlang;

  const _BannerError({required this.pesan, required this.onUlang});

  @override
  Widget build(BuildContext context) {
    final Color warna = _nadaMerah.teks(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: _nadaMerah.latar(context),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: warna.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: warna),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan, style: TextStyle(color: warna))),
          TextButton(onPressed: onUlang, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE MEMUAT: SKELETON (bentuknya meniru KPI + tabel, 100% lebar)
// =============================================================================

/// Membuat isi berdenyut pelan. Jika pengguna mematikan animasi di sistem
/// (Reduce Motion), isi ditampilkan diam.
class _Denyut extends StatefulWidget {
  final Widget child;

  const _Denyut({required this.child});

  @override
  State<_Denyut> createState() => _DenyutState();
}

class _DenyutState extends State<_Denyut> with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget isi = Semantics(
      label: 'Memuat data',
      liveRegion: true,
      child: ExcludeSemantics(child: widget.child),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return isi;
    }

    return FadeTransition(
      opacity: Tween<double>(begin: 0.5, end: 1).animate(
        CurvedAnimation(parent: _kontrol, curve: Curves.easeInOut),
      ),
      child: isi,
    );
  }
}

class _Kotak extends StatelessWidget {
  final double tinggi;
  final double? lebar;

  const _Kotak({required this.tinggi, this.lebar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }
}

class _SkeletonKpi extends StatelessWidget {
  const _SkeletonKpi();

  @override
  Widget build(BuildContext context) {
    return _Denyut(
      child: LayoutBuilder(
        builder: (context, k) {
          const double jarak = AppSpacing.s4;
          final int kolom = _kolomKpi(k.maxWidth);
          final double lebar = (k.maxWidth - jarak * (kolom - 1)) / kolom;

          final List<Widget> isi = [];
          for (int i = 0; i < 4; i++) {
            isi.add(_Kotak(tinggi: 82, lebar: lebar));
          }
          return Wrap(spacing: jarak, runSpacing: jarak, children: isi);
        },
      ),
    );
  }
}

class _SkeletonData extends StatelessWidget {
  const _SkeletonData();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> baris = [];
    for (int i = 0; i < 6; i++) {
      if (baris.isNotEmpty) {
        baris.add(const SizedBox(height: AppSpacing.s3));
      }
      baris.add(const _Kotak(tinggi: 48));
    }

    return _Denyut(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Column(children: baris),
      ),
    );
  }
}