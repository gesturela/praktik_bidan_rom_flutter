import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pemeriksaan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/admin/pemeriksaan_service.dart';
import '../../../view_models/admin/pemeriksaan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK VIEW MODEL (yang dibutuhkan halaman ini)
// =============================================================================
//
//   class PemeriksaanViewModel extends BaseViewModel {
//     List<PemeriksaanAdmin> daftar;         // isi halaman aktif
//     int halamanSekarang, halamanTerakhir;  // dari ApiPage
//     int total;                             // dari ApiPage
//     Future<void> muat({int halaman = 1, String? cari});   // GET /admin/pemeriksaan
//   }
//
// Dari BaseViewModel dipakai: sedangMemuat, adaError, pesanError.
//
// daftar berisi PemeriksaanAdmin (services/admin/pemeriksaan_service.dart):
//   .pemeriksaan  = PemeriksaanModel murni (kolom tabel `pemeriksaan`)
//   .namaPasien, .namaBidan, .tanggalKunjungan, .noAntrian = hasil JOIN API
//
// Seluruh pembacaan data ada di SATU fungsi: _Baris.dari() di bawah.
//
// Peran Admin = pengawasan (read-only): hanya index & show, tanpa tambah/ubah/hapus.

// =============================================================================
// HALAMAN (pintu masuk dari app_router.dart)
// =============================================================================

class AdminPemeriksaanIndex extends StatelessWidget {
  const AdminPemeriksaanIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PemeriksaanViewModel>(
      create: (_) => PemeriksaanViewModel(),
      child: const _Halaman(),
    );
  }
}

class _Halaman extends StatefulWidget {
  const _Halaman();

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tunda;
  String _cari = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  @override
  void dispose() {
    _tunda?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  /// Memuat data. Jika gagal padahal data lama masih tampil, beri toast;
  /// jika belum ada data sama sekali, kartu tabel yang menampilkan errornya.
  Future<void> _muat({int halaman = 1}) async {
    final vm = context.read<PemeriksaanViewModel>();
    await vm.muat(halaman: halaman, cari: _cari.isEmpty ? null : _cari);

    if (!mounted) {
      return;
    }
    if (vm.adaError && vm.daftar.isNotEmpty) {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal memuat data.');
    }
  }

  /// Pencarian ditunda 400 ms setelah berhenti mengetik (hemat request).
  void _saatMengetik(String teks) {
    _tunda?.cancel();
    setState(() {}); // memunculkan / menyembunyikan tombol hapus
    _tunda = Timer(const Duration(milliseconds: 400), () {
      _cari = teks.trim();
      _muat();
    });
  }

  void _hapusPencarian() {
    _tunda?.cancel();
    _kontrolCari.clear();
    setState(() {});
    _cari = '';
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PemeriksaanViewModel>();
    final List<_Baris> baris = vm.daftar.map(_Baris.dari).toList();

    // Seluruh isi memakai lebar penuh (AppContainer tanpa maxWidth).
    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                sibuk: vm.sibuk,
                onMuatUlang: () => _muat(halaman: vm.halamanSekarang),
              ),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm, baris: baris),
              const SizedBox(height: AppSpacing.s6),
              _BarCari(
                kontrol: _kontrolCari,
                onChanged: _saatMengetik,
                onHapus: _hapusPencarian,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuTabel(
                vm: vm,
                baris: baris,
                kataCari: _cari,
                onCobaLagi: () => _muat(halaman: vm.halamanSekarang),
                onHapusCari: _hapusPencarian,
                onKeHalaman: (h) => _muat(halaman: h),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// DATA BARIS (satu-satunya tempat yang membaca PemeriksaanModel)
// =============================================================================

enum _TingkatTd { normal, tinggi, rendah }

class _Baris {
  final String id;
  final String pasien;
  final String info; // contoh: "Kunjungan #12, antrian 3"
  final String pemeriksa;
  final DateTime? tanggal;
  final DateTime? kontrol;
  final int? sistolik;
  final int? diastolik;
  final double? beratBadan;
  final double? tinggiBadan;
  final String keluhan;
  final String diagnosa;

  const _Baris({
    required this.id,
    required this.pasien,
    required this.info,
    required this.pemeriksa,
    required this.tanggal,
    required this.kontrol,
    required this.sistolik,
    required this.diastolik,
    required this.beratBadan,
    required this.tinggiBadan,
    required this.keluhan,
    required this.diagnosa,
  });

  factory _Baris.dari(PemeriksaanAdmin a) {
    final PemeriksaanModel m = a.pemeriksaan;
    final String nama = _teks(a.namaPasien);
    final String antrian = _teks(a.noAntrian);

    return _Baris(
      id: m.id.toString(),
      pasien: nama.isEmpty ? 'Kunjungan #${m.kunjunganId}' : nama,
      info: antrian.isEmpty
          ? 'Kunjungan #${m.kunjunganId}'
          : 'Kunjungan #${m.kunjunganId}, antrian $antrian',
      pemeriksa: _teks(a.namaBidan),
      tanggal: _waktu(a.tanggalKunjungan),
      kontrol: _waktu(m.kontrolBerikutnya),
      sistolik: _angka(m.tekananSistolik)?.round(),
      diastolik: _angka(m.tekananDiastolik)?.round(),
      beratBadan: _angka(m.beratBadanKg),
      tinggiBadan: _angka(m.tinggiBadanCm),
      keluhan: _teks(m.keluhanUtama),
      diagnosa: _teks(m.diagnosa),
    );
  }

  /// Pemeriksaan dianggap lengkap bila diagnosa sudah diisi bidan.
  bool get lengkap => diagnosa.isNotEmpty;

  bool get adaTd => sistolik != null && diastolik != null;

  String get teksTd => adaTd ? '$sistolik/$diastolik' : '-';

  _TingkatTd? get tingkatTd {
    if (!adaTd) {
      return null;
    }
    if (sistolik! >= 140 || diastolik! >= 90) {
      return _TingkatTd.tinggi;
    }
    if (sistolik! < 90 || diastolik! < 60) {
      return _TingkatTd.rendah;
    }
    return _TingkatTd.normal;
  }

  /// Contoh: "BB 60 kg, TB 160 cm" (bagian yang kosong dilewati).
  String get teksBadan {
    final List<String> bagian = [];
    if (beratBadan != null) {
      bagian.add('BB ${_fmtAngka(beratBadan!)} kg');
    }
    if (tinggiBadan != null) {
      bagian.add('TB ${_fmtAngka(tinggiBadan!)} cm');
    }
    return bagian.isEmpty ? '' : bagian.join(', ');
  }
}

// ---- Pengubah tipe aman (model boleh menyimpan String / num / DateTime) -----

String _teks(dynamic v) => v == null ? '' : v.toString().trim();

double? _angka(dynamic v) {
  if (v is num) {
    return v.toDouble();
  }
  if (v is String) {
    return double.tryParse(v);
  }
  return null;
}

DateTime? _waktu(dynamic v) {
  if (v is DateTime) {
    return v;
  }
  if (v is String && v.isNotEmpty) {
    return DateTime.tryParse(v);
  }
  return null;
}

String _fmtAngka(double a) {
  if (a == a.roundToDouble()) {
    return a.toStringAsFixed(0);
  }
  return a.toStringAsFixed(1).replaceAll('.', ',');
}

const List<String> _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

// =============================================================================
// ZONA 1: HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onMuatUlang;

  const _Header({required this.sibuk, required this.onMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Data Pemeriksaan',
            style: tema.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau rekam pemeriksaan seluruh pasien. Admin hanya dapat melihat; '
          'data diisi oleh bidan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    // Tidak ada "+ Tambah": admin hanya mengawasi. Aksi utama = muat ulang.
    final Widget tombol = OutlinedButton.icon(
      onPressed: sibuk ? null : onMuatUlang,
      icon: const Icon(Icons.refresh, size: 20),
      label: const Text('Muat Ulang'),
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth < Breakpoints.md) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              judul,
              const SizedBox(height: AppSpacing.s3),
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
// ZONA 2: KARTU KPI (ikon di kiri, warna pastel)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final PemeriksaanViewModel vm;
  final List<_Baris> baris;

  const _BarisKpi({required this.vm, required this.baris});

  @override
  Widget build(BuildContext context) {
    final bool memuat = vm.sedangMemuat && baris.isEmpty;

    int kontrol = 0;
    int belumLengkap = 0;
    int tdTinggi = 0;
    for (final b in baris) {
      if (b.kontrol != null) {
        kontrol++;
      }
      if (!b.lengkap) {
        belumLengkap++;
      }
      if (b.tingkatTd == _TingkatTd.tinggi) {
        tdTinggi++;
      }
    }

    String nilai(int n) => memuat ? '-' : '$n';

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total Pemeriksaan',
        nilai: memuat ? '-' : '${vm.total}',
        ikon: Icons.monitor_heart_outlined,
        warna: const Color(0xFF0284C7), // sky-600
        pastel: const Color(0xFFE0F2FE), // sky-100
      ),
      _KartuKpi(
        label: 'Ada Jadwal Kontrol',
        keterangan: 'Pada halaman ini',
        nilai: nilai(kontrol),
        ikon: Icons.event_available_outlined,
        warna: const Color(0xFF059669), // emerald-600
        pastel: const Color(0xFFD1FAE5), // emerald-100
      ),
      _KartuKpi(
        label: 'Belum Ada Diagnosa',
        keterangan: 'Pada halaman ini',
        nilai: nilai(belumLengkap),
        ikon: Icons.pending_actions_outlined,
        warna: const Color(0xFFD97706), // amber-600
        pastel: const Color(0xFFFEF3C7), // amber-100
      ),
      _KartuKpi(
        label: 'Tekanan Darah Tinggi',
        keterangan: 'Pada halaman ini',
        nilai: nilai(tdTinggi),
        ikon: Icons.favorite_border,
        warna: AppColors.pink[600]!,
        pastel: AppColors.pink[100]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, k) {
        final int kolom = k.maxWidth >= 720 ? 4 : 2;
        final double lebar =
            (k.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom;

        return Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            for (final item in kartu) SizedBox(width: lebar, child: item),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final String label;
  final String? keterangan;
  final String nilai;
  final IconData ikon;
  final Color warna;
  final Color pastel;

  const _KartuKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
    required this.pastel,
    this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;

    return Semantics(
      container: true,
      label: '$label: $nilai${keterangan == null ? '' : ', $keterangan'}',
      child: ExcludeSemantics(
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
                  color: gelap ? warna.withValues(alpha: 0.2) : pastel,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: warna),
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
                    if (keterangan != null)
                      Text(keterangan!, style: tema.textTheme.labelSmall),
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
// ZONA 3: BAR PENCARIAN
// =============================================================================

class _BarCari extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onChanged;
  final VoidCallback onHapus;

  const _BarCari({
    required this.kontrol,
    required this.onChanged,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: onChanged,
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
  }
}

// =============================================================================
// ZONA 4 + 5: KARTU TABEL (isi sesuai kondisi) + FOOTER PAGINASI
// =============================================================================

class _KartuTabel extends StatelessWidget {
  final PemeriksaanViewModel vm;
  final List<_Baris> baris;
  final String kataCari;
  final VoidCallback onCobaLagi;
  final VoidCallback onHapusCari;
  final ValueChanged<int> onKeHalaman;

  const _KartuTabel({
    required this.vm,
    required this.baris,
    required this.kataCari,
    required this.onCobaLagi,
    required this.onHapusCari,
    required this.onKeHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget isi;
    if (vm.sedangMemuat && baris.isEmpty) {
      isi = const _Skeleton();
    } else if (vm.adaError && baris.isEmpty) {
      isi = _KeadaanError(pesan: vm.pesanError, onCobaLagi: onCobaLagi);
    } else if (baris.isEmpty) {
      isi = _KeadaanKosong(kataCari: kataCari, onHapusCari: onHapusCari);
    } else if (context.isMobile) {
      isi = _DaftarKartu(baris: baris);
    } else {
      isi = _Tabel(baris: baris);
    }

    return Container(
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
          // Garis kemajuan tipis saat memuat ulang / pindah halaman.
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && baris.isNotEmpty)
                ? const LinearProgressIndicator(minHeight: 3)
                : null,
          ),
          isi,
          if (baris.isNotEmpty) ...[
            const Divider(height: 1),
            _FooterPaginasi(vm: vm, onKeHalaman: onKeHalaman),
          ],
        ],
      ),
    );
  }
}

// ---- Tabel (tablet & desktop) ----------------------------------------------

class _Tabel extends StatelessWidget {
  final List<_Baris> baris;

  const _Tabel({required this.baris});

  static const double _lebarMinimum = 920;

  // Kolom proporsional sehingga tabel mengisi 100% lebar (tanpa celah kanan).
  static const Map<int, TableColumnWidth> _lebarKolom = {
    0: FlexColumnWidth(2.2), // Pasien
    1: FlexColumnWidth(1.5), // Tanggal
    2: FlexColumnWidth(1.4), // Pemeriksa
    3: FlexColumnWidth(1.7), // Tanda vital
    4: FlexColumnWidth(2.2), // Diagnosa
    5: FlexColumnWidth(1.3), // Status
    6: FixedColumnWidth(72), // Aksi
  };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return LayoutBuilder(
      builder: (context, k) {
        final bool geser = k.maxWidth < _lebarMinimum;

        final Widget tabel = Table(
          columnWidths: _lebarKolom,
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(
            horizontalInside:
                BorderSide(color: tema.colorScheme.outlineVariant),
          ),
          children: [
            _barisJudul(context),
            for (final b in baris) _barisData(context, b),
          ],
        );

        if (!geser) {
          return tabel;
        }
        // Layar sempit (tablet): tabel dapat digeser ke samping.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: _lebarMinimum, child: tabel),
        );
      },
    );
  }

  TableRow _barisJudul(BuildContext context) {
    final tema = Theme.of(context);
    final gaya = tema.textTheme.labelMedium
        ?.copyWith(fontWeight: FontWeight.w600);

    Widget sel(String teks, {Alignment rata = Alignment.centerLeft}) {
      return Container(
        alignment: rata,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Text(teks, style: gaya),
      );
    }

    return TableRow(
      decoration: BoxDecoration(color: tema.colorScheme.surfaceContainerLow),
      children: [
        sel('Pasien'),
        sel('Tanggal'),
        sel('Pemeriksa'),
        sel('Tanda Vital'),
        sel('Diagnosa'),
        sel('Status'),
        sel('Aksi', rata: Alignment.centerRight),
      ],
    );
  }

  TableRow _barisData(BuildContext context, _Baris b) {
    final tema = Theme.of(context);
    final muted = tema.textTheme.bodySmall;

    Widget sel(Widget isi, {Alignment rata = Alignment.centerLeft}) {
      return Container(
        alignment: rata,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: isi,
      );
    }

    void buka() => context.go(AppRoutes.toAdminPemeriksaanShow(b.id));

    return TableRow(
      children: [
        // Pasien (kolom identitas utama, bisa diketuk)
        InkWell(
          onTap: buka,
          child: sel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.pasien,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall,
                ),
                Text(b.info,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
              ],
            ),
          ),
        ),
        // Tanggal + jadwal kontrol
        sel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_tanggal(b.tanggal), style: tema.textTheme.bodyMedium),
              if (b.kontrol != null)
                Text('Kontrol: ${_tanggal(b.kontrol)}', style: muted),
            ],
          ),
        ),
        // Pemeriksa
        sel(
          Text(
            b.pemeriksa.isEmpty ? '-' : b.pemeriksa,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodyMedium,
          ),
        ),
        // Tanda vital
        sel(_TandaVital(b: b)),
        // Diagnosa
        sel(
          Text(
            b.diagnosa.isEmpty ? '-' : b.diagnosa,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodyMedium,
          ),
        ),
        // Status
        sel(_BadgeStatus(lengkap: b.lengkap)),
        // Aksi (rata kanan)
        sel(
          IconButton(
            tooltip: 'Lihat detail pemeriksaan ${b.pasien}',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: buka,
          ),
          rata: Alignment.centerRight,
        ),
      ],
    );
  }
}

// ---- Daftar kartu (mobile) --------------------------------------------------

class _DaftarKartu extends StatelessWidget {
  final List<_Baris> baris;

  const _DaftarKartu({required this.baris});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final muted = tema.textTheme.bodySmall;

    final List<Widget> anak = [];
    for (int i = 0; i < baris.length; i++) {
      final b = baris[i];
      if (i > 0) {
        anak.add(const Divider(height: 1));
      }
      anak.add(
        InkWell(
          onTap: () => context.go(AppRoutes.toAdminPemeriksaanShow(b.id)),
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
                          Text(b.pasien, style: tema.textTheme.titleSmall),
                          Text(
                            '${_tanggal(b.tanggal)}, ${b.info}',
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    _BadgeStatus(lengkap: b.lengkap),
                  ],
                ),
                const SizedBox(height: AppSpacing.s3),
                _TandaVital(b: b),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  b.diagnosa.isEmpty ? 'Diagnosa belum diisi' : b.diagnosa,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium,
                ),
                if (b.pemeriksa.isNotEmpty || b.kontrol != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s1),
                    child: Text(
                      [
                        if (b.pemeriksa.isNotEmpty) 'Oleh ${b.pemeriksa}',
                        if (b.kontrol != null) 'Kontrol ${_tanggal(b.kontrol)}',
                      ].join(', '),
                      style: muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: anak);
  }
}

// ---- Potongan kecil yang dipakai tabel & kartu ------------------------------

class _TandaVital extends StatelessWidget {
  final _Baris b;

  const _TandaVital({required this.b});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tingkat = b.tingkatTd;

    Widget lencana;
    if (tingkat == null) {
      lencana = Text('TD -', style: tema.textTheme.bodyMedium);
    } else {
      // Status tidak hanya warna: ada ikon + kata (ramah buta warna).
      final _Badge badge;
      if (tingkat == _TingkatTd.tinggi) {
        badge = _Badge(
          label: 'Tinggi',
          warna: AppColors.danger,
          ikon: Icons.arrow_upward,
        );
      } else if (tingkat == _TingkatTd.rendah) {
        badge = _Badge(
          label: 'Rendah',
          warna: AppColors.warning,
          ikon: Icons.arrow_downward,
        );
      } else {
        badge = _Badge(
          label: 'Normal',
          warna: AppColors.success,
          ikon: Icons.check,
        );
      }
      lencana = Wrap(
        spacing: AppSpacing.s2,
        runSpacing: AppSpacing.s1,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${b.teksTd} mmHg',
            style: tema.textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          badge,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        lencana,
        if (b.teksBadan.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(b.teksBadan, style: tema.textTheme.bodySmall),
          ),
      ],
    );
  }
}

class _BadgeStatus extends StatelessWidget {
  final bool lengkap;

  const _BadgeStatus({required this.lengkap});

  @override
  Widget build(BuildContext context) {
    if (lengkap) {
      return _Badge(
        label: 'Lengkap',
        warna: AppColors.success,
        ikon: Icons.check_circle_outline,
      );
    }
    return _Badge(
      label: 'Belum lengkap',
      warna: AppColors.warning,
      ikon: Icons.schedule,
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color warna;
  final IconData ikon;

  const _Badge({required this.label, required this.warna, required this.ikon});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;
    // Teks digelapkan / diterangkan agar kontras cukup di atas latar tipis.
    final Color teks = Color.lerp(
          warna,
          gelap ? Colors.white : Colors.black,
          gelap ? 0.35 : 0.3,
        ) ??
        warna;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 3),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: teks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: teks,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FOOTER PAGINASI
// =============================================================================

class _FooterPaginasi extends StatelessWidget {
  final PemeriksaanViewModel vm;
  final ValueChanged<int> onKeHalaman;

  const _FooterPaginasi({required this.vm, required this.onKeHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;
    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman $sekarang dari $terakhir, total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur ? () => onKeHalaman(sekarang - 1) : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju ? () => onKeHalaman(sekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN: KOSONG, ERROR, MEMUAT (SKELETON)
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final String kataCari;
  final VoidCallback onHapusCari;

  const _KeadaanKosong({required this.kataCari, required this.onHapusCari});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool karenaCari = kataCari.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.surfaceContainer,
              child: Icon(
                karenaCari ? Icons.search_off : Icons.monitor_heart_outlined,
                size: 32,
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              karenaCari
                  ? 'Tidak ada hasil untuk "$kataCari"'
                  : 'Belum ada data pemeriksaan',
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              karenaCari
                  ? 'Periksa ejaan atau coba kata kunci lain.'
                  : 'Data akan muncul setelah bidan menyimpan pemeriksaan pasien.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            if (karenaCari) ...[
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton(
                onPressed: onHapusCari,
                child: const Text('Hapus pencarian'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KeadaanError extends StatelessWidget {
  final String? pesan;
  final VoidCallback onCobaLagi;

  const _KeadaanError({required this.pesan, required this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s12,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor:
                    AppColors.danger.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.error_outline,
                  size: 32,
                  color: AppColors.danger,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text('Data gagal dimuat', style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan ?? 'Terjadi kesalahan. Silakan coba lagi.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              FilledButton.icon(
                onPressed: onCobaLagi,
                icon: const Icon(Icons.refresh, size: 20),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka pemuatan: bentuknya menyerupai baris tabel dan selebar kartu.
class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi animasi" milik pengguna.
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim.stop();
      _anim.value = 0.5;
    } else if (!_anim.isAnimating) {
      _anim.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _batang(Color warna, double lebar, double tinggi) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Semantics(
      label: 'Memuat data pemeriksaan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            children: [
              for (int i = 0; i < 6; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 22,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _batang(warna, 140, 14),
                            const SizedBox(height: AppSpacing.s2),
                            _batang(warna, 90, 10),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 15, child: _batang(warna, 80, 12)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 17, child: _batang(warna, 100, 12)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 13, child: _batang(warna, 70, 22)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}