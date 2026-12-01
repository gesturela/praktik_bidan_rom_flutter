import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kunjungan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/kunjungan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN DAFTAR KUNJUNGAN (ADMIN) - READ ONLY (index -> show)
// =============================================================================
//
// Mengikuti CRUD_DESIGN.md:
//   1. Header  : judul + deskripsi (kiri), tombol aksi (kanan)
//   2. 4 kartu KPI (ikon pastel di kiri)
//   3. Bar pencarian + filter (status, tanggal)
//   4. Tabel full-width (kartu daftar pada layar sempit)
//   5. Footer paginasi: "Halaman X dari Y - Total Z data"
//   + state: memuat (skeleton), kosong, error (dengan tombol coba lagi)
//
// Admin hanya boleh MELIHAT kunjungan (matriks akses: kunjungan = R), maka:
//   - tidak ada tombol "+ Tambah", edit, atau hapus;
//   - kolom Aksi hanya berisi ikon mata (Lihat Detail).
//
// ---------------------------------------------------------------------------
// KONTRAK KunjunganViewModel (extends BaseViewModel) yang dibutuhkan halaman ini
// ---------------------------------------------------------------------------
//   List<KunjunganModel> get daftar;          // isi halaman yang sedang tampil
//   int get halamanSekarang;                  // mulai dari 1
//   int get halamanTerakhir;
//   int get total;                            // total data (seluruh halaman)
//   int get jumlahSelesai;                    // untuk kartu KPI
//   int get jumlahBerjalan;                   // menunggu + dipanggil + diperiksa
//   int get jumlahBatal;
//   String namaPasien(KunjunganModel k);      // nama pasien dari kunjungan
//   Future<bool> muat({                       // true = berhasil (pakai jalankan())
//     int halaman = 1,
//     String? cari,                           // nama pasien / no. antrian
//     String? status,                         // menunggu|dipanggil|diperiksa|selesai|batal
//     DateTime? tanggal,                      // filter tanggal kunjungan
//   });
//   (dari BaseViewModel) sedangMemuat, adaError, pesanError
//
// Field KunjunganModel yang dibaca (lihat _Baris.dari di bawah; hanya di satu
// tempat, jadi mudah disesuaikan): id, pasienId, noAntrian, tanggal, status,
// waktuDipanggil, waktuSelesai.
// =============================================================================

/// Pintu masuk halaman. Dipasang di app_router.dart (child ShellRoute admin).
/// View model dibuat di sini, jadi tidak perlu didaftarkan di main.dart.
class AdminKunjunganIndex extends StatelessWidget {
  const AdminKunjunganIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KunjunganViewModel>(
      create: (_) => KunjunganViewModel(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// DATA TAMPILAN
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Pilihan filter status: nilai API -> teks tampil.
const List<(String, String)> _pilihanStatus = [
  ('semua', 'Semua status'),
  ('menunggu', 'Menunggu'),
  ('dipanggil', 'Dipanggil'),
  ('diperiksa', 'Diperiksa'),
  ('selesai', 'Selesai'),
  ('batal', 'Batal'),
];

/// Mengubah String / DateTime menjadi DateTime lokal (null jika tidak valid).
DateTime? _keTanggal(dynamic nilai) {
  DateTime? hasil;
  if (nilai is DateTime) {
    hasil = nilai;
  } else if (nilai is String && nilai.isNotEmpty) {
    hasil = DateTime.tryParse(nilai);
  }
  if (hasil != null && hasil.isUtc) {
    return hasil.toLocal();
  }
  return hasil;
}

/// 5 Nov 2026
String _formatTanggal(dynamic nilai) {
  final DateTime? d = _keTanggal(nilai);
  if (d == null) {
    return '-';
  }
  return '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';
}

/// 09:05
String _formatJam(dynamic nilai) {
  final DateTime? d = _keTanggal(nilai);
  if (d == null) {
    return '-';
  }
  final String jam = d.hour.toString().padLeft(2, '0');
  final String menit = d.minute.toString().padLeft(2, '0');
  return '$jam:$menit';
}

/// Satu baris data yang siap ditampilkan (sudah berupa teks).
/// Jika nama field KunjunganModel berbeda, ubah HANYA di factory ini.
class _Baris {
  final String id;
  final String noAntrian;
  final String namaPasien;
  final String idPasien;
  final String tanggal;
  final String jamDipanggil;
  final String jamSelesai;
  final String status; // huruf kecil

  const _Baris({
    required this.id,
    required this.noAntrian,
    required this.namaPasien,
    required this.idPasien,
    required this.tanggal,
    required this.jamDipanggil,
    required this.jamSelesai,
    required this.status,
  });

  factory _Baris.dari(KunjunganModel k, String namaPasien) {
    // Jika status berupa enum ("Status.selesai"), ambil bagian akhirnya.
    final String status = k.status.toString().split('.').last.toLowerCase();

    return _Baris(
      id: k.id.toString(),
      noAntrian: k.noAntrian.toString(),
      namaPasien: namaPasien.isEmpty ? 'Pasien #${k.pasienId}' : namaPasien,
      idPasien: k.pasienId.toString(),
      tanggal: _formatTanggal(k.tanggal),
      jamDipanggil: _formatJam(k.waktuDipanggil),
      jamSelesai: _formatJam(k.waktuSelesai),
      status: status,
    );
  }

  String get ringkasanSuara =>
      'Antrian $noAntrian, $namaPasien, $tanggal, status $status';
}

/// Warna + ikon + teks per status. Status TIDAK hanya dibedakan lewat warna,
/// tetapi juga ikon dan tulisan (ramah pengguna buta warna).
class _GayaStatus {
  final String label;
  final IconData ikon;
  final Color latar;
  final Color teks;

  const _GayaStatus(this.label, this.ikon, this.latar, this.teks);

  static _GayaStatus dari(String status) {
    switch (status) {
      case 'menunggu': // kuning = pending
        return const _GayaStatus('Menunggu', Icons.hourglass_empty,
            Color(0xFFFEF3C7), Color(0xFF92400E));
      case 'dipanggil':
        return const _GayaStatus('Dipanggil', Icons.campaign_outlined,
            Color(0xFFE0F2FE), Color(0xFF0369A1));
      case 'diperiksa':
        return const _GayaStatus('Diperiksa', Icons.medical_services_outlined,
            Color(0xFFEDE9FE), Color(0xFF6D28D9));
      case 'selesai': // hijau = sukses
        return const _GayaStatus('Selesai', Icons.check_circle_outline,
            Color(0xFFD1FAE5), Color(0xFF047857));
      case 'batal': // merah
        return const _GayaStatus('Batal', Icons.cancel_outlined,
            Color(0xFFFEE2E2), Color(0xFFB91C1C));
      default:
        return _GayaStatus(status.isEmpty ? '-' : status, Icons.help_outline,
            const Color(0xFFF1F5F9), const Color(0xFF334155));
    }
  }
}

/// Pasangan warna pastel kartu KPI (sesuai CRUD_DESIGN.md bagian 3.B).
class _Pastel {
  final Color latar;
  final Color ikon;
  const _Pastel(this.latar, this.ikon);

  static const biru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7)); // sky
  static const hijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669)); // emerald
  static const kuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706)); // amber
  static final pink = _Pastel(AppColors.pink[100]!, AppColors.pink[600]!);
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _kolomCari = TextEditingController();
  Timer? _tundaCari;

  int _halaman = 1;
  String _cari = '';
  String _status = 'semua';
  DateTime? _tanggal;

  bool get _adaFilter =>
      _cari.isNotEmpty || _status != 'semua' || _tanggal != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int? halaman}) async {
    if (halaman != null) {
      _halaman = halaman;
    }
    final vm = context.read<KunjunganViewModel>();

    final bool berhasil = await vm.muat(
      halaman: _halaman,
      cari: _cari.isEmpty ? null : _cari,
      status: _status == 'semua' ? null : _status,
      tanggal: _tanggal,
    );

    // Jika daftar masih ada, error cukup berupa toast (daftar tidak dikosongkan).
    if (!berhasil && mounted && vm.daftar.isNotEmpty) {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dimuat.');
    }
  }

  /// Menunggu pengguna berhenti mengetik 0,4 detik sebelum memanggil API.
  void _saatCariBerubah(String teks) {
    setState(() {}); // untuk menampilkan / menyembunyikan tombol hapus teks
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      final String baru = teks.trim();
      if (baru == _cari) {
        return;
      }
      _cari = baru;
      _muat(halaman: 1);
    });
  }

  void _gantiStatus(String? nilai) {
    if (nilai == null || nilai == _status) {
      return;
    }
    setState(() => _status = nilai);
    _muat(halaman: 1);
  }

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? dipilih = await showDatePicker(
      context: context,
      initialDate: _tanggal ?? sekarang,
      firstDate: DateTime(2020),
      lastDate: DateTime(sekarang.year + 1, 12, 31),
      helpText: 'Pilih tanggal kunjungan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (dipilih == null || !mounted) {
      return;
    }
    setState(() => _tanggal = dipilih);
    _muat(halaman: 1);
  }

  void _hapusTanggal() {
    setState(() => _tanggal = null);
    _muat(halaman: 1);
  }

  void _resetFilter() {
    _tundaCari?.cancel();
    _kolomCari.clear();
    setState(() {
      _cari = '';
      _status = 'semua';
      _tanggal = null;
    });
    _muat(halaman: 1);
  }

  void _bukaDetail(String id) {
    context.go(AppRoutes.toAdminKunjunganShow(id));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<KunjunganViewModel>();

    final List<_Baris> baris = [];
    for (final k in vm.daftar) {
      baris.add(_Baris.dari(k, vm.namaPasien(k)));
    }

    // Pertama kali memuat (belum ada data sama sekali) -> tampilkan skeleton.
    final bool memuatAwal = vm.sedangMemuat && baris.isEmpty;

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              sedangMemuat: vm.sedangMemuat,
              onMuatUlang: () => _muat(),
            ),
            const SizedBox(height: AppSpacing.s6),
            _BarisKpi(
              total: memuatAwal ? null : vm.total.toString(),
              selesai: memuatAwal ? null : vm.jumlahSelesai.toString(),
              berjalan: memuatAwal ? null : vm.jumlahBerjalan.toString(),
              batal: memuatAwal ? null : vm.jumlahBatal.toString(),
            ),
            const SizedBox(height: AppSpacing.s6),
            _BarFilter(
              kolomCari: _kolomCari,
              status: _status,
              tanggal: _tanggal,
              onCari: _saatCariBerubah,
              onHapusCari: () {
                _kolomCari.clear();
                _saatCariBerubah('');
              },
              onStatus: _gantiStatus,
              onPilihTanggal: _pilihTanggal,
              onHapusTanggal: _hapusTanggal,
            ),
            const SizedBox(height: AppSpacing.s4),
            _KartuDaftar(
              baris: baris,
              memuatAwal: memuatAwal,
              sedangMemuat: vm.sedangMemuat,
              pesanError: vm.adaError && baris.isEmpty ? vm.pesanError : null,
              adaFilter: _adaFilter,
              halaman: vm.halamanSekarang,
              halamanTerakhir: vm.halamanTerakhir,
              total: vm.total,
              onCobaLagi: () => _muat(),
              onResetFilter: _resetFilter,
              onBukaDetail: _bukaDetail,
              onHalaman: (h) => _muat(halaman: h),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final bool sedangMemuat;
  final VoidCallback onMuatUlang;

  const _Header({required this.sedangMemuat, required this.onMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Data Kunjungan',
            style: context.isMobile
                ? tema.textTheme.headlineSmall
                : tema.textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau antrian dan status kunjungan pasien (hanya untuk dilihat).',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    // Admin tidak punya hak tambah data, jadi aksi di kanan = muat ulang.
    final Widget tombol = OutlinedButton.icon(
      onPressed: sedangMemuat ? null : onMuatUlang,
      icon: const Icon(Icons.refresh, size: 20),
      label: const Text('Muat Ulang'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: teks),
              const SizedBox(width: AppSpacing.s4),
              tombol,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [teks, const SizedBox(height: AppSpacing.s4), tombol],
        );
      },
    );
  }
}

// =============================================================================
// 2. KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  // null = sedang memuat (tampilkan skeleton kecil)
  final String? total;
  final String? selesai;
  final String? berjalan;
  final String? batal;

  const _BarisKpi({
    required this.total,
    required this.selesai,
    required this.berjalan,
    required this.batal,
  });

  @override
  Widget build(BuildContext context) {
    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Kunjungan',
        nilai: total,
        ikon: Icons.event_note_outlined,
        warna: _Pastel.biru,
      ),
      _KartuKpi(
        label: 'Selesai',
        nilai: selesai,
        ikon: Icons.check_circle_outline,
        warna: _Pastel.hijau,
      ),
      _KartuKpi(
        label: 'Sedang Berjalan',
        nilai: berjalan,
        ikon: Icons.hourglass_empty,
        warna: _Pastel.kuning,
      ),
      _KartuKpi(
        label: 'Dibatalkan',
        nilai: batal,
        ikon: Icons.cancel_outlined,
        warna: _Pastel.pink,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        // >= 900: 4 kolom, >= 480: 2 kolom, selain itu 1 kolom (full width).
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 480 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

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
  final String? nilai;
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
      label: '$label: ${nilai ?? 'sedang dimuat'}',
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
              child: Icon(ikon, color: warna.ikon, size: 24),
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
                  if (nilai == null)
                    Container(
                      width: 40,
                      height: 24,
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surfaceContainerHighest,
                        borderRadius: AppRadius.smAll,
                      ),
                    )
                  else
                    Text(
                      nilai!,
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
// 3. BAR PENCARIAN & FILTER
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController kolomCari;
  final String status;
  final DateTime? tanggal;
  final ValueChanged<String> onCari;
  final VoidCallback onHapusCari;
  final ValueChanged<String?> onStatus;
  final VoidCallback onPilihTanggal;
  final VoidCallback onHapusTanggal;

  const _BarFilter({
    required this.kolomCari,
    required this.status,
    required this.tanggal,
    required this.onCari,
    required this.onHapusCari,
    required this.onStatus,
    required this.onPilihTanggal,
    required this.onHapusTanggal,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: kolomCari,
      onChanged: onCari,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau no. antrian...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kolomCari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onHapusCari,
              ),
      ),
    );

    final Widget filterStatus = DropdownMenu<String>(
      key: ValueKey('status-$status'),
      initialSelection: status,
      expandedInsets: EdgeInsets.zero, // isi lebar penuh induknya
      requestFocusOnTap: false, // perilaku dropdown biasa (tidak bisa diketik)
      leadingIcon: const Icon(Icons.filter_list),
      onSelected: onStatus,
      dropdownMenuEntries: [
        for (final p in _pilihanStatus)
          DropdownMenuEntry<String>(value: p.$1, label: p.$2),
      ],
    );

    final Widget filterTanggal = Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onPilihTanggal,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(
                tanggal == null ? 'Semua tanggal' : _formatTanggal(tanggal),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        if (tanggal != null)
          IconButton(
            tooltip: 'Hapus filter tanggal',
            icon: const Icon(Icons.close),
            onPressed: onHapusTanggal,
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: cari),
              const SizedBox(width: AppSpacing.s3),
              SizedBox(width: 200, child: filterStatus),
              const SizedBox(width: AppSpacing.s3),
              SizedBox(width: 230, child: filterTanggal),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cari,
            const SizedBox(height: AppSpacing.s3),
            filterStatus,
            const SizedBox(height: AppSpacing.s3),
            filterTanggal,
          ],
        );
      },
    );
  }
}

// =============================================================================
// 4 + 5. KARTU DAFTAR (tabel / kartu, state, paginasi)
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final List<_Baris> baris;
  final bool memuatAwal;
  final bool sedangMemuat;
  final String? pesanError;
  final bool adaFilter;
  final int halaman;
  final int halamanTerakhir;
  final int total;
  final VoidCallback onCobaLagi;
  final VoidCallback onResetFilter;
  final ValueChanged<String> onBukaDetail;
  final ValueChanged<int> onHalaman;

  const _KartuDaftar({
    required this.baris,
    required this.memuatAwal,
    required this.sedangMemuat,
    required this.pesanError,
    required this.adaFilter,
    required this.halaman,
    required this.halamanTerakhir,
    required this.total,
    required this.onCobaLagi,
    required this.onResetFilter,
    required this.onBukaDetail,
    required this.onHalaman,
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
        boxShadow: AppShadows.sm,
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final bool lebar = c.maxWidth >= 720;

          Widget isi;
          if (memuatAwal) {
            isi = const _KerangkaDaftar();
          } else if (pesanError != null) {
            isi = _KeadaanError(pesan: pesanError!, onCobaLagi: onCobaLagi);
          } else if (baris.isEmpty) {
            isi = _KeadaanKosong(
              adaFilter: adaFilter,
              onResetFilter: onResetFilter,
            );
          } else if (lebar) {
            isi = _TabelKunjungan(baris: baris, onBukaDetail: onBukaDetail);
          } else {
            isi = _DaftarKartu(baris: baris, onBukaDetail: onBukaDetail);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Garis progres tipis saat pindah halaman / muat ulang.
              SizedBox(
                height: 3,
                child: sedangMemuat && !memuatAwal
                    ? const LinearProgressIndicator()
                    : null,
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 150),
                opacity: sedangMemuat && !memuatAwal ? 0.5 : 1,
                child: isi,
              ),
              const Divider(height: 1),
              _FooterPaginasi(
                halaman: halaman,
                halamanTerakhir: halamanTerakhir,
                total: total,
                sibuk: sedangMemuat,
                onHalaman: onHalaman,
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tabel (layar lebar). Kolom dibagi proporsional (flex) sehingga selalu
// memenuhi 100% lebar; kolom Aksi terkunci di sisi kanan.
// ---------------------------------------------------------------------------

const double _lebarAksi = 72;

class _TabelKunjungan extends StatelessWidget {
  final List<_Baris> baris;
  final ValueChanged<String> onBukaDetail;

  const _TabelKunjungan({required this.baris, required this.onBukaDetail});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gayaHeader = tema.dataTableTheme.headingTextStyle;

    Widget sel(int flex, String teks) {
      return Expanded(
        flex: flex,
        child: Text(teks, style: gayaHeader),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Kepala tabel
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              sel(2, 'No. Antrian'),
              sel(5, 'Pasien'),
              sel(3, 'Tanggal'),
              sel(3, 'Waktu'),
              sel(3, 'Status'),
              SizedBox(
                width: _lebarAksi,
                child: Text('Aksi', style: gayaHeader, textAlign: TextAlign.right),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // ---- Isi tabel
        for (int i = 0; i < baris.length; i++) ...[
          _BarisTabel(data: baris[i], onBuka: () => onBukaDetail(baris[i].id)),
          if (i != baris.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final _Baris data;
  final VoidCallback onBuka;

  const _BarisTabel({required this.data, required this.onBuka});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final muted = tema.textTheme.bodySmall;

    return Semantics(
      button: true,
      label: data.ringkasanSuara,
      excludeSemantics: true,
      onTap: onBuka,
      child: InkWell(
        onTap: onBuka,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: Row(
              children: [
                // Kolom 1: identitas utama (nomor antrian)
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _LencanaAntrian(nomor: data.noAntrian),
                  ),
                ),
                // Kolom 2: pasien
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.namaPasien,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text('ID pasien: ${data.idPasien}', style: muted),
                    ],
                  ),
                ),
                // Kolom 3: tanggal
                Expanded(
                  flex: 3,
                  child: Text(data.tanggal, style: tema.textTheme.bodyMedium),
                ),
                // Kolom 4: waktu dipanggil & selesai
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Dipanggil: ${data.jamDipanggil}', style: muted),
                      Text('Selesai: ${data.jamSelesai}', style: muted),
                    ],
                  ),
                ),
                // Kolom 5: status
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _LencanaStatus(status: data.status),
                  ),
                ),
                // Kolom 6: aksi (kanan)
                SizedBox(
                  width: _lebarAksi,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Lihat detail',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: onBuka,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Daftar kartu (layar sempit / ponsel): lebih nyaman daripada tabel yang
// harus digeser ke samping.
// ---------------------------------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<_Baris> baris;
  final ValueChanged<String> onBukaDetail;

  const _DaftarKartu({required this.baris, required this.onBukaDetail});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < baris.length; i++) ...[
          Semantics(
            button: true,
            label: baris[i].ringkasanSuara,
            excludeSemantics: true,
            onTap: () => onBukaDetail(baris[i].id),
            child: InkWell(
              onTap: () => onBukaDetail(baris[i].id),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LencanaAntrian(nomor: baris[i].noAntrian),
                    const SizedBox(width: AppSpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            baris[i].namaPasien,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${baris[i].tanggal}  |  Dipanggil ${baris[i].jamDipanggil}  |  Selesai ${baris[i].jamSelesai}',
                            style: tema.textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.s2),
                          _LencanaStatus(status: baris[i].status),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    Icon(
                      Icons.chevron_right,
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (i != baris.length - 1) const Divider(height: 1),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Lencana (badge)
// ---------------------------------------------------------------------------

class _LencanaAntrian extends StatelessWidget {
  final String nomor;
  const _LencanaAntrian({required this.nomor});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(minWidth: 44),
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: skema.primaryContainer,
        borderRadius: AppRadius.lgAll,
      ),
      child: Text(
        nomor,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: skema.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _LencanaStatus extends StatelessWidget {
  final String status;
  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final gaya = _GayaStatus.dari(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2 + 2,
        vertical: AppSpacing.s1,
      ),
      decoration: ShapeDecoration(
        color: gaya.latar,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(gaya.ikon, size: 14, color: gaya.teks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            gaya.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: gaya.teks,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// State: memuat / kosong / error
// ---------------------------------------------------------------------------

/// Skeleton loader berbentuk baris tabel (lebar 100%).
class _KerangkaDaftar extends StatefulWidget {
  const _KerangkaDaftar();

  @override
  State<_KerangkaDaftar> createState() => _KerangkaDaftarState();
}

class _KerangkaDaftarState extends State<_KerangkaDaftar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi animasi" milik pengguna.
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

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget kotak(int flex, double tinggi) {
      return Expanded(
        flex: flex,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.s4),
          child: Container(
            height: tinggi,
            decoration: BoxDecoration(
              color: warna,
              borderRadius: AppRadius.mdAll,
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Memuat data kunjungan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Row(
                    children: [
                      kotak(2, 36),
                      kotak(5, 20),
                      kotak(3, 16),
                      kotak(3, 16),
                      kotak(3, 24),
                    ],
                  ),
                ),
                if (i != 5) const Divider(height: 1),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KeadaanKosong extends StatelessWidget {
  final bool adaFilter;
  final VoidCallback onResetFilter;

  const _KeadaanKosong({required this.adaFilter, required this.onResetFilter});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_outlined,
              size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(
            adaFilter ? 'Tidak ada kunjungan yang cocok' : 'Belum ada data kunjungan',
            style: tema.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(
            adaFilter
                ? 'Coba ubah kata kunci, status, atau tanggal yang dipilih.'
                : 'Kunjungan akan muncul di sini setelah staf mendaftarkan pasien.',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          if (adaFilter) ...[
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton.icon(
              onPressed: onResetFilter,
              icon: const Icon(Icons.filter_alt_off_outlined, size: 20),
              label: const Text('Reset filter'),
            ),
          ],
        ],
      ),
    );
  }
}

class _KeadaanError extends StatelessWidget {
  final String pesan;
  final VoidCallback onCobaLagi;

  const _KeadaanError({required this.pesan, required this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 48, color: tema.colorScheme.error),
          const SizedBox(height: AppSpacing.s3),
          Text(
            'Data gagal dimuat',
            style: tema.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.s4),
          FilledButton.icon(
            onPressed: onCobaLagi,
            icon: const Icon(Icons.refresh, size: 20),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Footer paginasi
// ---------------------------------------------------------------------------

class _FooterPaginasi extends StatelessWidget {
  final int halaman;
  final int halamanTerakhir;
  final int total;
  final bool sibuk;
  final ValueChanged<int> onHalaman;

  const _FooterPaginasi({
    required this.halaman,
    required this.halamanTerakhir,
    required this.total,
    required this.sibuk,
    required this.onHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final int sekarang = halaman < 1 ? 1 : halaman;
    final int akhir = halamanTerakhir < 1 ? 1 : halamanTerakhir;

    final bool bisaMundur = !sibuk && sekarang > 1;
    final bool bisaMaju = !sibuk && sekarang < akhir;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: AppSpacing.s2,
        spacing: AppSpacing.s4,
        children: [
          Text(
            'Halaman $sekarang dari $akhir - Total $total data',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.outlined(
                tooltip: 'Halaman sebelumnya',
                icon: const Icon(Icons.chevron_left),
                onPressed: bisaMundur ? () => onHalaman(sekarang - 1) : null,
              ),
              const SizedBox(width: AppSpacing.s2),
              IconButton.outlined(
                tooltip: 'Halaman berikutnya',
                icon: const Icon(Icons.chevron_right),
                onPressed: bisaMaju ? () => onHalaman(sekarang + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}