import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kunjungan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/kunjungan_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar Kunjungan (peran Staf).
///
/// Mengikuti CRUD_DESIGN.md: header -> 4 kartu KPI -> pencarian & filter
/// -> tabel full-width -> footer paginasi. Di layar sempit tabel berubah
/// menjadi daftar kartu supaya tidak perlu scroll horizontal.
///
/// KONTRAK DATA dari KunjunganViewModel (staf) — sesuaikan view model Anda:
///   ApiPage<KunjunganModel>? halaman;        // data + info paginasi
///   Map<String, int> ringkasan;              // {'selesai': 3, 'menunggu': 5, ...}
///   Future<bool> muat({int page, String? cari, String? status, String? tanggal});
///   Future<bool> batal(String id);           // PATCH /kunjungan/{id}/batal
///   (+ sedangMemuat, sedangMenyimpan, adaError, pesanError dari BaseViewModel)
///
/// Properti KunjunganModel hanya dibaca di satu tempat: _Baris.dari() di bawah.
class StafKunjunganIndex extends StatelessWidget {
  const StafKunjunganIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KunjunganViewModel>(
      create: (_) => KunjunganViewModel()..muat(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// DATA BARIS (adapter model -> tampilan)
// =============================================================================

/// Satu-satunya tempat yang membaca properti KunjunganModel.
/// Jika nama properti model berbeda, ubah di sini saja.
class _Baris {
  final String id;
  final int noAntrian;
  final String namaPasien;
  final dynamic tanggal; // String 'yyyy-MM-dd' atau DateTime
  final dynamic waktuDipanggil; // String / DateTime / null
  final String status;

  const _Baris({
    required this.id,
    required this.noAntrian,
    required this.namaPasien,
    required this.tanggal,
    required this.waktuDipanggil,
    required this.status,
  });

  factory _Baris.dari(KunjunganModel k, {String? namaPasien}) {
    return _Baris(
      id: k.id.toString(),
      noAntrian: k.noAntrian,
      namaPasien: namaPasien ?? 'Pasien #${k.pasienId}',
      tanggal: k.tanggal,
      waktuDipanggil: k.waktuDipanggil,
      status: k.status.toLowerCase(),
    );
  }

  /// Kunjungan hanya boleh diubah / dibatalkan sebelum diperiksa.
  bool get bisaUbah => status == 'menunggu' || status == 'dipanggil';
  bool get bisaBatal => bisaUbah;
  bool get bisaTambahLayanan => status != 'batal';
}

// =============================================================================
// FORMAT & STATUS
// =============================================================================

const List<String> _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

DateTime? _keTanggal(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String && nilai.isNotEmpty) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

String _dua(int n) => n.toString().padLeft(2, '0');

/// 2026-12-01 -> "1 Des 2026"
String _formatTanggal(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

/// -> "09:30" (tanda "-" jika belum dipanggil)
String _formatJam(dynamic nilai) {
  final DateTime? t = _keTanggal(nilai);
  if (t == null) {
    return '-';
  }
  return '${_dua(t.hour)}:${_dua(t.minute)}';
}

String _tanggalApi(DateTime t) => '${t.year}-${_dua(t.month)}-${_dua(t.day)}';

/// Tampilan satu status. Penanda TIDAK hanya warna: ada ikon + teks.
class _InfoStatus {
  final String label;
  final IconData ikon;
  final Color latar;
  final Color teks;
  const _InfoStatus(this.label, this.ikon, this.latar, this.teks);
}

const Map<String, _InfoStatus> _daftarStatus = {
  'menunggu': _InfoStatus('Menunggu', Icons.hourglass_empty,
      Color(0xFFFEF3C7), Color(0xFF92400E)),
  'dipanggil': _InfoStatus('Dipanggil', Icons.campaign_outlined,
      Color(0xFFE0F2FE), Color(0xFF075985)),
  'diperiksa': _InfoStatus('Diperiksa', Icons.medical_services_outlined,
      Color(0xFFEDE9FE), Color(0xFF5B21B6)),
  'selesai': _InfoStatus('Selesai', Icons.check_circle_outline,
      Color(0xFFD1FAE5), Color(0xFF065F46)),
  'batal': _InfoStatus('Batal', Icons.cancel_outlined,
      Color(0xFFFEE2E2), Color(0xFF991B1B)),
};

_InfoStatus _infoStatus(String status) {
  return _daftarStatus[status] ??
      _InfoStatus(status, Icons.help_outline,
          AppColors.slate[100]!, AppColors.slate[700]!);
}

// =============================================================================
// HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _cari = TextEditingController();
  Timer? _tunda;
  String? _status;
  DateTime? _tanggal;

  bool get _adaFilter =>
      _cari.text.trim().isNotEmpty || _status != null || _tanggal != null;

  @override
  void dispose() {
    _tunda?.cancel();
    _cari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) async {
    await context.read<KunjunganViewModel>().muat(
          page: halaman,
          cari: _cari.text.trim().isEmpty ? null : _cari.text.trim(),
          status: _status,
          tanggal: _tanggal == null ? null : _tanggalApi(_tanggal!),
        );
  }

  /// Menunggu pengguna selesai mengetik (400 ms) sebelum memanggil API.
  void _saatMengetik(String _) {
    setState(() {});
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), _muat);
  }

  void _gantiStatus(String? nilai) {
    setState(() => _status = nilai);
    _muat();
  }

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggal ?? sekarang,
      firstDate: DateTime(2020),
      lastDate: DateTime(sekarang.year + 1, 12, 31),
      helpText: 'Filter tanggal kunjungan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() => _tanggal = hasil);
    _muat();
  }

  void _resetFilter() {
    _cari.clear();
    setState(() {
      _status = null;
      _tanggal = null;
    });
    _muat();
  }

  void _lihat(_Baris b) => context.go(AppRoutes.toStafKunjunganShow(b.id));
  void _ubah(_Baris b) => context.go(AppRoutes.toStafKunjunganEdit(b.id));
  void _layanan(_Baris b) =>
      context.go(AppRoutes.toStafKunjunganLayanan(kunjunganId: b.id));

  Future<void> _batalkan(_Baris b) async {
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Batalkan kunjungan?',
      pesan: 'Antrian nomor ${b.noAntrian} atas nama ${b.namaPasien} akan '
          'dibatalkan. Data tidak dihapus dan tetap tercatat.',
      teksYa: 'Batalkan kunjungan',
      teksTidak: 'Kembali',
      warnaYa: AppColors.danger,
    );
    if (!yakin || !mounted) {
      return;
    }

    final KunjunganViewModel vm = context.read<KunjunganViewModel>();
    final bool berhasil = await vm.batal(b.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Kunjungan ${b.namaPasien} dibatalkan.');
      await _muat(halaman: vm.halaman?.halamanSekarang ?? 1);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Kunjungan gagal dibatalkan.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KunjunganViewModel vm = context.watch<KunjunganViewModel>();
    final List<_Baris> baris = [
      for (final k in vm.halaman?.data ?? <KunjunganModel>[]) _Baris.dari(k, namaPasien: vm.namaPasienPer[k.pasienId.toString()]),
    ];

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halaman?.halamanSekarang ?? 1),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onTambah: () => context.go(AppRoutes.stafKunjunganCreate)),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarFilter(
                cari: _cari,
                status: _status,
                tanggal: _tanggal,
                onMengetik: _saatMengetik,
                onStatus: _gantiStatus,
                onTanggal: _pilihTanggal,
                onHapusTanggal: () {
                  setState(() => _tanggal = null);
                  _muat();
                },
              ),
              const SizedBox(height: AppSpacing.s4),
              _AreaData(
                vm: vm,
                baris: baris,
                adaFilter: _adaFilter,
                onCobaLagi: _muat,
                onResetFilter: _resetFilter,
                onTambah: () => context.go(AppRoutes.stafKunjunganCreate),
                onLihat: _lihat,
                onUbah: _ubah,
                onLayanan: _layanan,
                onBatal: _batalkan,
              ),
              const SizedBox(height: AppSpacing.s4),
              _Footer(
                vm: vm,
                onHalaman: (h) => _muat(halaman: h),
              ),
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
          child: Text('Data Kunjungan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau pendaftaran, nomor antrian, dan status kunjungan pasien.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Daftarkan Kunjungan'),
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s4), tombol],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [Expanded(child: judul), const SizedBox(width: AppSpacing.s4), tombol],
    );
  }
}

// =============================================================================
// ZONA 2: KARTU KPI (ikon di kiri, warna pastel)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final KunjunganViewModel vm;
  const _BarisKpi({required this.vm});

  String _angka(int? n) => n == null ? '-' : n.toString();

  @override
  Widget build(BuildContext context) {
    final Map<String, int> r = vm.ringkasan;
    final bool belumAdaData = vm.halaman == null;

    final List<_DataKpi> kartu = [
      _DataKpi(
        label: 'Total Kunjungan',
        nilai: _angka(vm.halaman?.total),
        ikon: Icons.event_note_outlined,
        latar: const Color(0xFFE0F2FE), // sky-100
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _DataKpi(
        label: 'Selesai',
        nilai: belumAdaData ? '-' : _angka(r['selesai'] ?? 0),
        ikon: Icons.check_circle_outline,
        latar: const Color(0xFFD1FAE5), // emerald-100
        warna: const Color(0xFF059669), // emerald-600
      ),
      _DataKpi(
        label: 'Menunggu',
        nilai: belumAdaData ? '-' : _angka(r['menunggu'] ?? 0),
        ikon: Icons.hourglass_empty,
        latar: const Color(0xFFFEF3C7), // amber-100
        warna: const Color(0xFFD97706), // amber-600
      ),
      _DataKpi(
        label: 'Sedang Diperiksa',
        nilai: belumAdaData
            ? '-'
            : _angka((r['diperiksa'] ?? 0) + (r['dipanggil'] ?? 0)),
        ikon: Icons.medical_services_outlined,
        latar: AppColors.pink[100]!, // pink-100
        warna: AppColors.pink[600]!, // pink-600
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 480 ? 2 : 1);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final k in kartu) SizedBox(width: lebar, child: _KartuKpi(data: k)),
          ],
        );
      },
    );
  }
}

class _DataKpi {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warna;
  const _DataKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warna,
  });
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;
  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '${data.label}: ${data.nilai}',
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
                color: data.latar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warna),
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
// ZONA 3: PENCARIAN & FILTER
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController cari;
  final String? status;
  final DateTime? tanggal;
  final ValueChanged<String> onMengetik;
  final ValueChanged<String?> onStatus;
  final VoidCallback onTanggal;
  final VoidCallback onHapusTanggal;

  const _BarFilter({
    required this.cari,
    required this.status,
    required this.tanggal,
    required this.onMengetik,
    required this.onStatus,
    required this.onTanggal,
    required this.onHapusTanggal,
  });

  @override
  Widget build(BuildContext context) {
    final Widget kolomCari = TextField(
      controller: cari,
      onChanged: onMengetik,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau nomor antrian...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: cari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: () {
                  cari.clear();
                  onMengetik('');
                },
              ),
      ),
    );

    final Widget dropdownStatus = DropdownButtonFormField<String?>(
      value: status,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Status',
        prefixIcon: Icon(Icons.filter_list),
      ),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Semua status')),
        for (final e in _daftarStatus.entries)
          DropdownMenuItem<String?>(value: e.key, child: Text(e.value.label)),
      ],
      onChanged: onStatus,
    );

    final Widget tombolTanggal = SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onTanggal,
        icon: const Icon(Icons.calendar_today_outlined, size: 18),
        label: Text(tanggal == null ? 'Semua tanggal' : _formatTanggal(tanggal)),
      ),
    );

    final Widget hapusTanggal = tanggal == null
        ? const SizedBox.shrink()
        : IconButton(
            tooltip: 'Hapus filter tanggal',
            icon: const Icon(Icons.close),
            onPressed: onHapusTanggal,
          );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kolomCari,
              const SizedBox(height: AppSpacing.s3),
              dropdownStatus,
              const SizedBox(height: AppSpacing.s3),
              Row(children: [Expanded(child: tombolTanggal), hapusTanggal]),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: kolomCari),
            const SizedBox(width: AppSpacing.s3),
            SizedBox(width: 200, child: dropdownStatus),
            const SizedBox(width: AppSpacing.s3),
            tombolTanggal,
            hapusTanggal,
          ],
        );
      },
    );
  }
}

// =============================================================================
// ZONA 4: AREA DATA (loading / error / kosong / tabel / kartu)
// =============================================================================

class _AreaData extends StatelessWidget {
  final KunjunganViewModel vm;
  final List<_Baris> baris;
  final bool adaFilter;
  final VoidCallback onCobaLagi;
  final VoidCallback onResetFilter;
  final VoidCallback onTambah;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onUbah;
  final ValueChanged<_Baris> onLayanan;
  final ValueChanged<_Baris> onBatal;

  const _AreaData({
    required this.vm,
    required this.baris,
    required this.adaFilter,
    required this.onCobaLagi,
    required this.onResetFilter,
    required this.onTambah,
    required this.onLihat,
    required this.onUbah,
    required this.onLayanan,
    required this.onBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (vm.sedangMemuat && baris.isEmpty) {
      isi = const _Skeleton();
    } else if (vm.adaError && baris.isEmpty) {
      isi = _Keadaan(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    } else if (baris.isEmpty) {
      isi = adaFilter
          ? _Keadaan(
              ikon: Icons.search_off,
              judul: 'Tidak ada hasil',
              pesan: 'Tidak ada kunjungan yang cocok dengan pencarian atau filter.',
              teksTombol: 'Hapus filter',
              ikonTombol: Icons.filter_alt_off_outlined,
              onTombol: onResetFilter,
            )
          : _Keadaan(
              ikon: Icons.event_busy_outlined,
              judul: 'Belum ada kunjungan',
              pesan: 'Daftarkan kunjungan pertama untuk mulai mengisi antrian.',
              teksTombol: 'Daftarkan Kunjungan',
              ikonTombol: Icons.add,
              onTombol: onTambah,
            );
    } else if (context.isMobile) {
      isi = Column(
        children: [
          for (int i = 0; i < baris.length; i++) ...[
            if (i > 0) const Divider(),
            _KartuKunjungan(
              data: baris[i],
              onLihat: onLihat,
              onUbah: onUbah,
              onLayanan: onLayanan,
              onBatal: onBatal,
            ),
          ],
        ],
      );
    } else {
      isi = _Tabel(
        baris: baris,
        onLihat: onLihat,
        onUbah: onUbah,
        onLayanan: onLayanan,
        onBatal: onBatal,
      );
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
          // Indikator tipis saat memuat ulang (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: vm.sedangMemuat && baris.isNotEmpty
                ? const LinearProgressIndicator()
                : null,
          ),
          if (vm.adaError && baris.isNotEmpty) _Banner(pesan: vm.pesanError ?? ''),
          isi,
        ],
      ),
    );
  }
}

/// Pesan error ringan saat data lama masih ditampilkan.
class _Banner extends StatelessWidget {
  final String pesan;
  const _Banner({required this.pesan});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFEE2E2),
      padding: const EdgeInsets.all(AppSpacing.s3),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: Color(0xFF991B1B)),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              pesan,
              style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// TABEL (layar >= 768): lebar 100%, kolom AKSI di sisi kanan
// -----------------------------------------------------------------------------

class _Tabel extends StatelessWidget {
  final List<_Baris> baris;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onUbah;
  final ValueChanged<_Baris> onLayanan;
  final ValueChanged<_Baris> onBatal;

  const _Tabel({
    required this.baris,
    required this.onLihat,
    required this.onUbah,
    required this.onLayanan,
    required this.onBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return LayoutBuilder(
      builder: (context, c) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            // Memaksa tabel selalu selebar kartu (tanpa celah di kanan).
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              dataRowMinHeight: 64,
              dataRowMaxHeight: 64,
              columns: const [
                DataColumn(label: Text('ANTRIAN')),
                DataColumn(label: Text('PASIEN')),
                DataColumn(label: Text('TANGGAL')),
                DataColumn(label: Text('WAKTU DIPANGGIL')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('AKSI'), numeric: true),
              ],
              rows: [
                for (final b in baris)
                  DataRow(
                    onSelectChanged: (_) => onLihat(b),
                    cells: [
                      DataCell(
                        Text(
                          'No. ${b.noAntrian}',
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 260),
                          child: Text(
                            b.namaPasien,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.titleSmall,
                          ),
                        ),
                      ),
                      DataCell(Text(_formatTanggal(b.tanggal))),
                      DataCell(Text(_formatJam(b.waktuDipanggil))),
                      DataCell(_LencanaStatus(status: b.status)),
                      DataCell(
                        _Aksi(
                          data: b,
                          ringkas: false,
                          onLihat: onLihat,
                          onUbah: onUbah,
                          onLayanan: onLayanan,
                          onBatal: onBatal,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU (layar < 768)
// -----------------------------------------------------------------------------

class _KartuKunjungan extends StatelessWidget {
  final _Baris data;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onUbah;
  final ValueChanged<_Baris> onLayanan;
  final ValueChanged<_Baris> onBatal;

  const _KartuKunjungan({
    required this.data,
    required this.onLihat,
    required this.onUbah,
    required this.onLayanan,
    required this.onBatal,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: () => onLihat(data),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tema.colorScheme.primaryContainer,
                borderRadius: AppRadius.lgAll,
              ),
              child: Text(
                '${data.noAntrian}',
                style: tema.textTheme.titleMedium?.copyWith(
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.namaPasien,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    '${_formatTanggal(data.tanggal)} • dipanggil ${_formatJam(data.waktuDipanggil)}',
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  _LencanaStatus(status: data.status),
                ],
              ),
            ),
            _Aksi(
              data: data,
              ringkas: true,
              onLihat: onLihat,
              onUbah: onUbah,
              onLayanan: onLayanan,
              onBatal: onBatal,
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// LENCANA STATUS & AKSI
// -----------------------------------------------------------------------------

class _LencanaStatus extends StatelessWidget {
  final String status;
  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final _InfoStatus info = _infoStatus(status);

    return Semantics(
      label: 'Status ${info.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2 + 2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: info.latar,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(info.ikon, size: 14, color: info.teks),
            const SizedBox(width: AppSpacing.s1),
            Text(
              info.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: info.teks,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mata (detail), pensil (ubah), titik tiga (lainnya).
/// [ringkas] = true (layar sempit): semuanya masuk ke menu titik tiga.
class _Aksi extends StatelessWidget {
  final _Baris data;
  final bool ringkas;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onUbah;
  final ValueChanged<_Baris> onLayanan;
  final ValueChanged<_Baris> onBatal;

  const _Aksi({
    required this.data,
    required this.ringkas,
    required this.onLihat,
    required this.onUbah,
    required this.onLayanan,
    required this.onBatal,
  });

  @override
  Widget build(BuildContext context) {
    final menu = PopupMenuButton<String>(
      tooltip: 'Opsi lainnya',
      icon: const Icon(Icons.more_vert),
      onSelected: (nilai) {
        if (nilai == 'lihat') {
          onLihat(data);
        } else if (nilai == 'ubah') {
          onUbah(data);
        } else if (nilai == 'layanan') {
          onLayanan(data);
        } else if (nilai == 'batal') {
          onBatal(data);
        }
      },
      itemBuilder: (_) => [
        if (ringkas)
          const PopupMenuItem(
            value: 'lihat',
            child: _ItemMenu(Icons.visibility_outlined, 'Lihat detail'),
          ),
        if (ringkas && data.bisaUbah)
          const PopupMenuItem(
            value: 'ubah',
            child: _ItemMenu(Icons.edit_outlined, 'Ubah'),
          ),
        if (data.bisaTambahLayanan)
          const PopupMenuItem(
            value: 'layanan',
            child: _ItemMenu(Icons.playlist_add_check_outlined, 'Layanan kunjungan'),
          ),
        if (data.bisaBatal)
          const PopupMenuItem(
            value: 'batal',
            child: _ItemMenu(Icons.block, 'Batalkan kunjungan',
                warna: AppColors.danger),
          ),
      ],
    );

    if (ringkas) {
      return menu;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(data),
        ),
        IconButton(
          tooltip: data.bisaUbah
              ? 'Ubah'
              : 'Tidak dapat diubah (kunjungan ${_infoStatus(data.status).label.toLowerCase()})',
          icon: const Icon(Icons.edit_outlined),
          onPressed: data.bisaUbah ? () => onUbah(data) : null,
        ),
        menu,
      ],
    );
  }
}

class _ItemMenu extends StatelessWidget {
  final IconData ikon;
  final String teks;
  final Color? warna;
  const _ItemMenu(this.ikon, this.teks, {this.warna});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(ikon, size: 20, color: warna),
        const SizedBox(width: AppSpacing.s3),
        Text(teks, style: TextStyle(color: warna)),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// STATE KOSONG / ERROR & SKELETON
// -----------------------------------------------------------------------------

class _Keadaan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _Keadaan({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.s12,
        horizontal: AppSpacing.s4,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(ikon, size: 32, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(pesan,
                  textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol, size: 18),
                label: Text(teksTombol),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka loading selebar kartu (meniru bentuk baris tabel).
class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Widget _kotak(Color warna, {double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    // Hormati pengaturan "kurangi animasi" milik pengguna.
    final bool diam = MediaQuery.disableAnimationsOf(context);

    final Widget isi = Column(
      children: [
        for (int i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Row(
              children: [
                _kotak(warna, lebar: 56),
                const SizedBox(width: AppSpacing.s6),
                Expanded(flex: 3, child: _kotak(warna)),
                const SizedBox(width: AppSpacing.s6),
                Expanded(flex: 2, child: _kotak(warna)),
                const SizedBox(width: AppSpacing.s6),
                Expanded(flex: 2, child: _kotak(warna)),
                const SizedBox(width: AppSpacing.s6),
                _kotak(warna, lebar: 80, tinggi: 24),
                const SizedBox(width: AppSpacing.s6),
                _kotak(warna, lebar: 72, tinggi: 24),
              ],
            ),
          ),
      ],
    );

    return Semantics(
      label: 'Memuat data kunjungan',
      child: ExcludeSemantics(
        child: diam
            ? isi
            : FadeTransition(
                opacity: Tween<double>(begin: 0.4, end: 1).animate(_anim),
                child: isi,
              ),
      ),
    );
  }
}

// =============================================================================
// ZONA 5: FOOTER & PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final KunjunganViewModel vm;
  final ValueChanged<int> onHalaman;

  const _Footer({required this.vm, required this.onHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final halaman = vm.halaman;

    if (halaman == null || halaman.kosong) {
      return const SizedBox.shrink();
    }

    final bool bisaMundur = halaman.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = halaman.adaHalamanBerikutnya && !vm.sedangMemuat;

    final Widget info = Text(
      'Halaman ${halaman.halamanSekarang} dari ${halaman.halamanTerakhir} '
      '- Total ${halaman.total} data',
      style: tema.textTheme.bodySmall,
    );

    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          onPressed: bisaMundur
              ? () => onHalaman(halaman.halamanSekarang - 1)
              : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
          child: const Icon(Icons.chevron_left, semanticLabel: 'Halaman sebelumnya'),
        ),
        const SizedBox(width: AppSpacing.s2),
        OutlinedButton(
          onPressed:
              bisaMaju ? () => onHalaman(halaman.halamanSekarang + 1) : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
          child: const Icon(Icons.chevron_right, semanticLabel: 'Halaman berikutnya'),
        ),
      ],
    );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: AppSpacing.s3,
      children: [info, tombol],
    );
  }
}