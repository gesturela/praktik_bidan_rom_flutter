import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/api_exception.dart';
import '../../../view_models/admin/riwayat_pasien_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: ADMIN > RIWAYAT PASIEN   (rute: /admin/riwayat-pasien?pasien_id=)
// =============================================================================
//
// Halaman BACA SAJA (tanpa tambah / ubah / hapus). Menampilkan seluruh riwayat
// kunjungan + pemeriksaan milik SATU pasien. Pasien ditentukan oleh query
// `pasien_id` pada URL (sumber kebenaran tunggal), atau dipilih lewat tombol
// "Pilih Pasien" di halaman ini (yang hanya mengganti query URL).
//
// -----------------------------------------------------------------------------
// KONTRAK VIEW MODEL  (lib/view_models/admin/riwayat_pasien_view_model.dart)
// -----------------------------------------------------------------------------
// "Riwayat pasien" BUKAN tabel, jadi TIDAK punya model sendiri. Satu baris
// riwayat adalah gabungan model tabel yang sudah ada:
//
//   typedef RiwayatBaris = ({
//     KunjunganModel kunjungan,       // tabel kunjungan
//     PemeriksaanModel? pemeriksaan,  // tabel pemeriksaan (boleh kosong)
//     PenggunaModel? bidan,           // tabel pengguna (yang memeriksa)
//   });
//
//   class RiwayatPasienViewModel extends BaseViewModel {
//     PasienModel? pasien;            // tabel pasien
//     List<RiwayatBaris> daftar;      // urut terbaru -> terlama
//     Future<void> muat(String? pasienId);
//     Future<List<PasienModel>> cariPasien(String kata);
//   }
//
// Field model yang dipakai (camelCase dari kolom tabel):
//   KunjunganModel   : id, tanggal, noAntrian, status
//   PemeriksaanModel : id, keluhanUtama, diagnosa, beratBadanKg, tinggiBadanCm,
//                      tekananSistolik, tekananDiastolik, kontrolBerikutnya
//   PenggunaModel    : nama
//   PasienModel      : id, nama, tanggalLahir
//
// Jika nama field di model Anda berbeda, cukup ubah extension `_BarisRiwayat`
// di bagian FUNGSI BANTU paling bawah file ini.
// =============================================================================

/// Banyak baris per halaman (paginasi dilakukan di sisi aplikasi karena
/// riwayat satu pasien jumlahnya terbatas).
const int _perHalaman = 10;

const List<String> _daftarStatus = [
  'menunggu',
  'dipanggil',
  'diperiksa',
  'selesai',
  'batal',
];

// Warna pastel kartu KPI (sesuai CRUD_DESIGN.md bagian 3.B)
const Color _skyBg = Color(0xFFE0F2FE);
const Color _skyFg = Color(0xFF0284C7);
const Color _emeraldBg = Color(0xFFD1FAE5);
const Color _emeraldFg = Color(0xFF059669);
const Color _amberBg = Color(0xFFFEF3C7);
const Color _amberFg = Color(0xFFD97706);

// =============================================================================
// PEMBUNGKUS: membuat & membuang ViewModel, memantau perubahan ?pasien_id=
// =============================================================================

class AdminRiwayatPasienIndex extends StatefulWidget {
  final String? pasienId; // dari query ?pasien_id=

  const AdminRiwayatPasienIndex({super.key, this.pasienId});

  @override
  State<AdminRiwayatPasienIndex> createState() =>
      _AdminRiwayatPasienIndexState();
}

class _AdminRiwayatPasienIndexState extends State<AdminRiwayatPasienIndex> {
  final RiwayatPasienViewModel _vm = RiwayatPasienViewModel();

  @override
  void initState() {
    super.initState();
    _vm.muat(widget.pasienId);
  }

  @override
  void didUpdateWidget(covariant AdminRiwayatPasienIndex oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Pasien diganti (query URL berubah) -> muat ulang.
    if (oldWidget.pasienId != widget.pasienId) {
      _vm.muat(widget.pasienId);
    }
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<RiwayatPasienViewModel>.value(
      value: _vm,
      child: _Isi(key: ValueKey(widget.pasienId), pasienId: widget.pasienId),
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatefulWidget {
  final String? pasienId;

  const _Isi({super.key, required this.pasienId});

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final TextEditingController _cariCtrl = TextEditingController();
  String _kata = '';
  String? _status; // null = semua status
  int _halaman = 1;

  bool get _adaPasien => widget.pasienId != null && widget.pasienId!.isNotEmpty;

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _pilihPasien() async {
    final vm = context.read<RiwayatPasienViewModel>();

    final PasienModel? dipilih = await showDialog<PasienModel>(
      context: context,
      builder: (_) => _DialogPilihPasien(cari: vm.cariPasien),
    );

    if (dipilih == null || !mounted) {
      return;
    }
    context.go(
      AppRoutes.toAdminRiwayatPasien(pasienId: dipilih.id.toString()),
    );
  }

  void _bukaKunjungan(RiwayatBaris r) {
    context.push(AppRoutes.toAdminKunjunganShow(r.kunjunganId.toString()));
  }

  void _bukaPemeriksaan(RiwayatBaris r) {
    if (r.pemeriksaanId == null) {
      Notifier.info(context, 'Kunjungan ini belum memiliki data pemeriksaan.');
      return;
    }
    context.push(AppRoutes.toAdminPemeriksaanShow(r.pemeriksaanId.toString()));
  }

  void _bukaProfilPasien() {
    context.push(AppRoutes.toAdminPasienShow(widget.pasienId!));
  }

  Future<void> _segarkan() {
    return context.read<RiwayatPasienViewModel>().muat(widget.pasienId);
  }

  // ---------------------------------------------------------------------------
  // PENYARINGAN
  // ---------------------------------------------------------------------------

  List<RiwayatBaris> _saring(List<RiwayatBaris> semua) {
    final String k = _kata.trim().toLowerCase();
    final List<RiwayatBaris> hasil = [];

    for (final r in semua) {
      if (_status != null && r.status != _status) {
        continue;
      }
      if (k.isNotEmpty) {
        final String gabung = [
          r.tanggal,
          _tgl(r.tanggal),
          r.namaBidan ?? '',
          r.keluhanUtama ?? '',
          r.diagnosa ?? '',
        ].join(' ').toLowerCase();
        if (!gabung.contains(k)) {
          continue;
        }
      }
      hasil.add(r);
    }
    return hasil;
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RiwayatPasienViewModel>();
    final List<Widget> isi = [];

    // ---- Zona 1: header
    isi.add(_Header(
      adaPasien: _adaPasien,
      onPilihPasien: _pilihPasien,
    ));
    isi.add(const SizedBox(height: AppSpacing.s6));

    if (!_adaPasien) {
      // Belum ada pasien dipilih
      isi.add(_KeadaanKosong(
        ikon: Icons.person_search_outlined,
        judul: 'Pilih pasien terlebih dahulu',
        deskripsi:
            'Riwayat kunjungan ditampilkan per pasien. Cari pasien untuk melihat riwayatnya.',
        aksi: FilledButton.icon(
          onPressed: _pilihPasien,
          icon: const Icon(Icons.person_search_outlined),
          label: const Text('Pilih Pasien'),
        ),
      ));
    } else if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi.add(const _SkeletonHalaman());
    } else if (vm.adaError) {
      isi.add(_KeadaanError(
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        onCobaLagi: _segarkan,
      ));
    } else {
      final List<RiwayatBaris> semua = vm.daftar;
      final List<RiwayatBaris> tersaring = _saring(semua);

      // Paginasi
      final int total = tersaring.length;
      final int totalHalaman = total == 0 ? 1 : ((total - 1) ~/ _perHalaman) + 1;
      final int halaman = _halaman > totalHalaman ? totalHalaman : _halaman;
      final int mulai = (halaman - 1) * _perHalaman;
      final int akhir =
          mulai + _perHalaman > total ? total : mulai + _perHalaman;
      final List<RiwayatBaris> tampil = tersaring.sublist(mulai, akhir);

      // Kartu pasien
      if (vm.pasien != null) {
        isi.add(_KartuPasien(
          pasien: vm.pasien!,
          onLihatProfil: _bukaProfilPasien,
        ));
        isi.add(const SizedBox(height: AppSpacing.s4));
      }

      // ---- Zona 2: kartu KPI
      isi.add(_BarisKpi(daftar: semua));
      isi.add(const SizedBox(height: AppSpacing.s6));

      // ---- Zona 3: pencarian & filter
      isi.add(_BarFilter(
        controller: _cariCtrl,
        status: _status,
        onCari: (teks) => setState(() {
          _kata = teks;
          _halaman = 1;
        }),
        onStatus: (nilai) => setState(() {
          _status = nilai;
          _halaman = 1;
        }),
      ));
      isi.add(const SizedBox(height: AppSpacing.s4));

      // ---- Zona 4 & 5: tabel + paginasi
      isi.add(_KartuTabel(
        semuaKosong: semua.isEmpty,
        sedangDifilter: _kata.trim().isNotEmpty || _status != null,
        tampil: tampil,
        total: total,
        halaman: halaman,
        totalHalaman: totalHalaman,
        onSebelumnya: () => setState(() => _halaman = halaman - 1),
        onBerikutnya: () => setState(() => _halaman = halaman + 1),
        onLihatKunjungan: _bukaKunjungan,
        onLihatPemeriksaan: _bukaPemeriksaan,
        onLihatProfil: _bukaProfilPasien,
        onReset: () => setState(() {
          _cariCtrl.clear();
          _kata = '';
          _status = null;
          _halaman = 1;
        }),
      ));
    }

    return RefreshIndicator(
      onRefresh: _adaPasien ? _segarkan : () async {},
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: isi,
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
  final bool adaPasien;
  final VoidCallback onPilihPasien;

  const _Header({required this.adaPasien, required this.onPilihPasien});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Riwayat Pasien', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Catatan kunjungan dan pemeriksaan setiap pasien (hanya dapat dilihat).',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onPilihPasien,
      icon: const Icon(Icons.person_search_outlined),
      label: Text(adaPasien ? 'Ganti Pasien' : 'Pilih Pasien'),
    );

    if (context.isMobile) {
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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: judul),
        const SizedBox(width: AppSpacing.s4),
        tombol,
      ],
    );
  }
}

// =============================================================================
// KARTU IDENTITAS PASIEN
// =============================================================================

class _KartuPasien extends StatelessWidget {
  final PasienModel pasien;
  final VoidCallback onLihatProfil;

  const _KartuPasien({required this.pasien, required this.onLihatProfil});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String nama = pasien.nama.toString();
    final String awal = nama.isEmpty ? '?' : nama.substring(0, 1).toUpperCase();
    final String lahir = pasien.tanggalLahir.toString();

    final Widget info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          nama,
          style: tema.textTheme.titleMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          'Lahir ${_tgl(lahir)} • ${_umur(lahir)} • ID ${pasien.id}',
          style: tema.textTheme.bodySmall,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: _dekorasiKartu(context),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: tema.colorScheme.primaryContainer,
            foregroundColor: tema.colorScheme.onPrimaryContainer,
            child: Text(awal,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: info),
          const SizedBox(width: AppSpacing.s2),
          context.isMobile
              ? IconButton(
                  tooltip: 'Lihat profil pasien',
                  onPressed: onLihatProfil,
                  icon: const Icon(Icons.open_in_new),
                )
              : OutlinedButton.icon(
                  onPressed: onLihatProfil,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Lihat Profil'),
                ),
        ],
      ),
    );
  }
}

// =============================================================================
// ZONA 2: KARTU KPI (ikon di kiri, pastel)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final List<RiwayatBaris> daftar;

  const _BarisKpi({required this.daftar});

  @override
  Widget build(BuildContext context) {
    int selesai = 0;
    int proses = 0;
    String terakhir = '';

    for (final r in daftar) {
      if (r.status == 'selesai') {
        selesai++;
      } else if (r.status == 'menunggu' ||
          r.status == 'dipanggil' ||
          r.status == 'diperiksa') {
        proses++;
      }
      if (r.tanggal.compareTo(terakhir) > 0) {
        terakhir = r.tanggal;
      }
    }

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        ikon: Icons.event_note_outlined,
        pastel: _skyBg,
        warna: _skyFg,
        label: 'Total Kunjungan',
        nilai: '${daftar.length}',
      ),
      _KartuKpi(
        ikon: Icons.check_circle_outline,
        pastel: _emeraldBg,
        warna: _emeraldFg,
        label: 'Kunjungan Selesai',
        nilai: '$selesai',
      ),
      _KartuKpi(
        ikon: Icons.pending_actions_outlined,
        pastel: _amberBg,
        warna: _amberFg,
        label: 'Sedang Berjalan',
        nilai: '$proses',
      ),
      _KartuKpi(
        ikon: Icons.history,
        pastel: AppColors.pink[100]!,
        warna: AppColors.pink[600]!,
        label: 'Kunjungan Terakhir',
        nilai: terakhir.isEmpty ? '-' : _tgl(terakhir),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= Breakpoints.lg
            ? 4
            : (c.maxWidth >= 320 ? 2 : 1);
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
  final IconData ikon;
  final Color pastel;
  final Color warna;
  final String label;
  final String nilai;

  const _KartuKpi({
    required this.ikon,
    required this.pastel,
    required this.warna,
    required this.label,
    required this.nilai,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;

    return Semantics(
      container: true,
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: _dekorasiKartu(context),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: gelap ? warna.withValues(alpha: 0.18) : pastel,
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
                    style: tema.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nilai,
                    style: tema.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
  final TextEditingController controller;
  final String? status;
  final ValueChanged<String> onCari;
  final ValueChanged<String?> onStatus;

  const _BarFilter({
    required this.controller,
    required this.status,
    required this.onCari,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: controller,
      onChanged: onCari,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari tanggal, bidan, keluhan, atau diagnosa...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: () {
                  controller.clear();
                  onCari('');
                },
              ),
      ),
    );

    final Widget filter = DropdownButtonFormField<String?>(
      value: status,
      isExpanded: true,
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.filter_list),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua status'),
        ),
        for (final s in _daftarStatus)
          DropdownMenuItem<String?>(
            value: s,
            child: Text(_infoStatus(s).label),
          ),
      ],
      onChanged: onStatus,
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [cari, const SizedBox(height: AppSpacing.s3), filter],
      );
    }

    return Row(
      children: [
        Expanded(child: cari),
        const SizedBox(width: AppSpacing.s3),
        SizedBox(width: 220, child: filter),
      ],
    );
  }
}

// =============================================================================
// ZONA 4 & 5: TABEL / DAFTAR KARTU + PAGINASI
// =============================================================================

class _KartuTabel extends StatelessWidget {
  final bool semuaKosong;
  final bool sedangDifilter;
  final List<RiwayatBaris> tampil;
  final int total;
  final int halaman;
  final int totalHalaman;
  final VoidCallback onSebelumnya;
  final VoidCallback onBerikutnya;
  final void Function(RiwayatBaris) onLihatKunjungan;
  final void Function(RiwayatBaris) onLihatPemeriksaan;
  final VoidCallback onLihatProfil;
  final VoidCallback onReset;

  const _KartuTabel({
    required this.semuaKosong,
    required this.sedangDifilter,
    required this.tampil,
    required this.total,
    required this.halaman,
    required this.totalHalaman,
    required this.onSebelumnya,
    required this.onBerikutnya,
    required this.onLihatKunjungan,
    required this.onLihatPemeriksaan,
    required this.onLihatProfil,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget isi;

    if (tampil.isEmpty) {
      // ---- Empty state di tengah kontainer full-width
      if (semuaKosong) {
        isi = const _KeadaanKosong(
          ikon: Icons.history_toggle_off,
          judul: 'Belum ada riwayat',
          deskripsi: 'Pasien ini belum pernah melakukan kunjungan.',
          tanpaKartu: true,
        );
      } else {
        isi = _KeadaanKosong(
          ikon: Icons.search_off,
          judul: 'Data tidak ditemukan',
          deskripsi: 'Tidak ada riwayat yang cocok dengan pencarian atau filter.',
          tanpaKartu: true,
          aksi: OutlinedButton(
            onPressed: onReset,
            child: const Text('Atur Ulang Filter'),
          ),
        );
      }
    } else if (context.isMobile) {
      isi = ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.s3),
        itemCount: tampil.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.s3),
        itemBuilder: (_, i) => _BarisKartu(
          r: tampil[i],
          onLihatKunjungan: () => onLihatKunjungan(tampil[i]),
          onLihatPemeriksaan: () => onLihatPemeriksaan(tampil[i]),
        ),
      );
    } else {
      isi = _Tabel(
        data: tampil,
        onLihatKunjungan: onLihatKunjungan,
        onLihatPemeriksaan: onLihatPemeriksaan,
        onLihatProfil: onLihatProfil,
      );
    }

    // ---- Footer: info jumlah + navigasi halaman
    final Widget info = Text(
      total == 0
          ? 'Tidak ada data'
          : 'Halaman $halaman dari $totalHalaman - Total $total data',
      style: tema.textTheme.bodySmall,
    );

    final Widget navigasi = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          onPressed: halaman > 1 ? onSebelumnya : null,
          icon: const Icon(Icons.chevron_left),
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          onPressed: halaman < totalHalaman ? onBerikutnya : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );

    return Container(
      decoration: _dekorasiKartu(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Expanded(child: info),
                navigasi,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Tabel (tablet / desktop) -----------------------------------------------

class _Tabel extends StatelessWidget {
  final List<RiwayatBaris> data;
  final void Function(RiwayatBaris) onLihatKunjungan;
  final void Function(RiwayatBaris) onLihatPemeriksaan;
  final VoidCallback onLihatProfil;

  const _Tabel({
    required this.data,
    required this.onLihatKunjungan,
    required this.onLihatPemeriksaan,
    required this.onLihatProfil,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    DataColumn kolom(String teks, {bool kanan = false}) {
      return DataColumn(
        label: Text(teks, textAlign: kanan ? TextAlign.right : TextAlign.left),
      );
    }

    final List<DataRow> baris = [];
    for (final r in data) {
      baris.add(
        DataRow(
          cells: [
            // 1. Identitas utama: tanggal + no antrian
            DataCell(Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_tgl(r.tanggal),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('Antrian #${r.noAntrian}', style: tema.textTheme.bodySmall),
              ],
            )),
            // 2. Bidan
            DataCell(Text(_isi(r.namaBidan))),
            // 3. Keluhan & diagnosa
            DataCell(ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isi(r.keluhanUtama),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Dx: ${_isi(r.diagnosa)}',
                    style: tema.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            )),
            // 4. Tanda vital + kontrol
            DataCell(Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_tandaVital(r)),
                Text('Kontrol: ${_tgl(r.kontrolBerikutnya)}',
                    style: tema.textTheme.bodySmall),
              ],
            )),
            // 5. Status
            DataCell(_BadgeStatus(status: r.status)),
            // 6. Aksi (sisi kanan)
            DataCell(Align(
              alignment: Alignment.centerRight,
              child: _TombolAksi(
                onLihat: () => onLihatKunjungan(r),
                onLihatPemeriksaan: () => onLihatPemeriksaan(r),
                onLihatProfil: onLihatProfil,
                adaPemeriksaan: r.pemeriksaanId != null,
              ),
            )),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowHeight: 48,
              dataRowMinHeight: 64,
              dataRowMaxHeight: 80,
              columns: [
                kolom('TANGGAL KUNJUNGAN'),
                kolom('BIDAN'),
                kolom('KELUHAN & DIAGNOSA'),
                kolom('TANDA VITAL'),
                kolom('STATUS'),
                kolom('AKSI', kanan: true),
              ],
              rows: baris,
            ),
          ),
        );
      },
    );
  }
}

// ---- Tombol aksi: mata + titik tiga -----------------------------------------

class _TombolAksi extends StatelessWidget {
  final VoidCallback onLihat;
  final VoidCallback onLihatPemeriksaan;
  final VoidCallback onLihatProfil;
  final bool adaPemeriksaan;

  const _TombolAksi({
    required this.onLihat,
    required this.onLihatPemeriksaan,
    required this.onLihatProfil,
    required this.adaPemeriksaan,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail kunjungan',
          onPressed: onLihat,
          icon: const Icon(Icons.visibility_outlined),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya',
          icon: const Icon(Icons.more_vert),
          onSelected: (nilai) {
            if (nilai == 'pemeriksaan') {
              onLihatPemeriksaan();
            } else if (nilai == 'profil') {
              onLihatProfil();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              value: 'pemeriksaan',
              enabled: adaPemeriksaan,
              child: const Row(
                children: [
                  Icon(Icons.monitor_heart_outlined, size: 20),
                  SizedBox(width: AppSpacing.s3),
                  Text('Lihat Pemeriksaan'),
                ],
              ),
            ),
            const PopupMenuItem<String>(
              value: 'profil',
              child: Row(
                children: [
                  Icon(Icons.person_outline, size: 20),
                  SizedBox(width: AppSpacing.s3),
                  Text('Lihat Profil Pasien'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---- Kartu baris (mobile) ---------------------------------------------------

class _BarisKartu extends StatelessWidget {
  final RiwayatBaris r;
  final VoidCallback onLihatKunjungan;
  final VoidCallback onLihatPemeriksaan;

  const _BarisKartu({
    required this.r,
    required this.onLihatKunjungan,
    required this.onLihatPemeriksaan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget baris(IconData ikon, String teks) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.s2),
            Expanded(child: Text(teks, style: tema.textTheme.bodyMedium)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_tgl(r.tanggal), style: tema.textTheme.titleSmall),
                    Text('Antrian #${r.noAntrian}',
                        style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
              _BadgeStatus(status: r.status),
            ],
          ),
          baris(Icons.person_outline, 'Bidan: ${_isi(r.namaBidan)}'),
          baris(Icons.sick_outlined, 'Keluhan: ${_isi(r.keluhanUtama)}'),
          baris(Icons.assignment_outlined, 'Diagnosa: ${_isi(r.diagnosa)}'),
          baris(Icons.monitor_heart_outlined, _tandaVital(r)),
          baris(Icons.event_repeat_outlined,
              'Kontrol berikutnya: ${_tgl(r.kontrolBerikutnya)}'),
          const SizedBox(height: AppSpacing.s2),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: r.pemeriksaanId == null ? null : onLihatPemeriksaan,
                icon: const Icon(Icons.monitor_heart_outlined, size: 18),
                label: const Text('Pemeriksaan'),
              ),
              const SizedBox(width: AppSpacing.s2),
              FilledButton.icon(
                onPressed: onLihatKunjungan,
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('Detail'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// BADGE STATUS (warna + ikon + teks, tidak hanya warna)
// =============================================================================

class _InfoStatus {
  final String label;
  final IconData ikon;
  final Color warna;

  const _InfoStatus(this.label, this.ikon, this.warna);
}

_InfoStatus _infoStatus(String status) {
  switch (status) {
    case 'menunggu':
      return const _InfoStatus(
          'Menunggu', Icons.hourglass_empty, Color(0xFFB45309));
    case 'dipanggil':
      return const _InfoStatus(
          'Dipanggil', Icons.campaign_outlined, Color(0xFF0369A1));
    case 'diperiksa':
      return const _InfoStatus(
          'Diperiksa', Icons.medical_services_outlined, Color(0xFF6D28D9));
    case 'selesai':
      return const _InfoStatus(
          'Selesai', Icons.check_circle_outline, Color(0xFF15803D));
    case 'batal':
      return const _InfoStatus('Batal', Icons.cancel_outlined, Color(0xFFB91C1C));
    default:
      return _InfoStatus(
          status.isEmpty ? '-' : status, Icons.help_outline, AppColors.slate[600]!);
  }
}

class _BadgeStatus extends StatelessWidget {
  final String status;

  const _BadgeStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final _InfoStatus info = _infoStatus(status);

    return Semantics(
      label: 'Status: ${info.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2,
          vertical: AppSpacing.s1,
        ),
        decoration: BoxDecoration(
          color: info.warna.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(info.ikon, size: 14, color: info.warna),
            const SizedBox(width: AppSpacing.s1),
            Text(
              info.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: info.warna,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KEADAAN: KOSONG, ERROR, MEMUAT (SKELETON)
// =============================================================================

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String deskripsi;
  final Widget? aksi;
  final bool tanpaKartu; // true bila sudah berada di dalam kartu

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.deskripsi,
    this.aksi,
    this.tanpaKartu = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget isi = Padding(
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
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(ikon,
                    size: 32, color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul,
                  style: tema.textTheme.titleMedium,
                  textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s1),
              Text(deskripsi,
                  style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center),
              if (aksi != null) ...[
                const SizedBox(height: AppSpacing.s6),
                aksi!,
              ],
            ],
          ),
        ),
      ),
    );

    if (tanpaKartu) {
      return SizedBox(width: double.infinity, child: isi);
    }
    return Container(
      width: double.infinity,
      decoration: _dekorasiKartu(context),
      child: isi,
    );
  }
}

class _KeadaanError extends StatelessWidget {
  final String pesan;
  final Future<void> Function() onCobaLagi;

  const _KeadaanError({required this.pesan, required this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    return _KeadaanKosong(
      ikon: Icons.error_outline,
      judul: 'Gagal memuat riwayat',
      deskripsi: pesan,
      aksi: FilledButton.icon(
        onPressed: onCobaLagi,
        icon: const Icon(Icons.refresh),
        label: const Text('Coba Lagi'),
      ),
    );
  }
}

/// Skeleton: bentuknya meniru KPI + tabel (lebar 100%) agar tidak "melompat".
class _SkeletonHalaman extends StatelessWidget {
  const _SkeletonHalaman();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data',
      child: _Berdenyut(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Kotak(tinggi: 72),
            const SizedBox(height: AppSpacing.s4),
            LayoutBuilder(
              builder: (context, c) {
                final int kolom = c.maxWidth >= Breakpoints.lg ? 4 : 2;
                const double jarak = AppSpacing.s4;
                final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;
                return Wrap(
                  spacing: jarak,
                  runSpacing: jarak,
                  children: [
                    for (int i = 0; i < 4; i++)
                      SizedBox(width: lebar, child: const _Kotak(tinggi: 80)),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.s6),
            const _Kotak(tinggi: 48),
            const SizedBox(height: AppSpacing.s4),
            Container(
              decoration: _dekorasiKartu(context),
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                children: [
                  for (int i = 0; i < 6; i++) ...[
                    const _Kotak(tinggi: 40, polos: true),
                    const SizedBox(height: AppSpacing.s3),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Kotak extends StatelessWidget {
  final double tinggi;
  final bool polos;

  const _Kotak({required this.tinggi, this.polos = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: polos
            ? tema.colorScheme.surfaceContainerHighest
            : tema.colorScheme.surfaceContainer,
        borderRadius: polos ? AppRadius.mdAll : AppRadius.xlAll,
      ),
    );
  }
}

/// Animasi berdenyut sederhana untuk skeleton (tanpa package tambahan).
class _Berdenyut extends StatefulWidget {
  final Widget child;

  const _Berdenyut({required this.child});

  @override
  State<_Berdenyut> createState() => _BerdenyutState();
}

class _BerdenyutState extends State<_Berdenyut>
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

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.55, end: 1).animate(_ctrl),
      child: widget.child,
    );
  }
}

// =============================================================================
// DIALOG: PILIH PASIEN
// =============================================================================

class _DialogPilihPasien extends StatefulWidget {
  final Future<List<PasienModel>> Function(String kata) cari;

  const _DialogPilihPasien({required this.cari});

  @override
  State<_DialogPilihPasien> createState() => _DialogPilihPasienState();
}

class _DialogPilihPasienState extends State<_DialogPilihPasien> {
  final TextEditingController _ctrl = TextEditingController();
  Timer? _tunda;
  List<PasienModel> _hasil = [];
  bool _memuat = false;
  String? _pesanError;
  int _urutan = 0; // mencegah respons lama menimpa respons baru

  @override
  void initState() {
    super.initState();
    _ambil('');
  }

  @override
  void dispose() {
    _tunda?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _saatKetik(String teks) {
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () => _ambil(teks));
  }

  Future<void> _ambil(String kata) async {
    final int nomor = ++_urutan;
    setState(() {
      _memuat = true;
      _pesanError = null;
    });

    try {
      final List<PasienModel> hasil = await widget.cari(kata.trim());
      if (!mounted || nomor != _urutan) {
        return;
      }
      setState(() {
        _hasil = hasil;
        _memuat = false;
      });
    } on ApiException catch (e) {
      if (!mounted || nomor != _urutan) {
        return;
      }
      setState(() {
        _pesanError = e.pesan;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted || nomor != _urutan) {
        return;
      }
      setState(() {
        _pesanError = 'Terjadi kesalahan saat mencari pasien.';
        _memuat = false;
      });
    }
  }

  Widget _isiDaftar(BuildContext context) {
    final tema = Theme.of(context);

    if (_memuat) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pesanError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_pesanError!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s3),
            OutlinedButton(
              onPressed: () => _ambil(_ctrl.text),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }
    if (_hasil.isEmpty) {
      return Center(
        child: Text(
          'Pasien tidak ditemukan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      );
    }

    return ListView.builder(
      itemCount: _hasil.length,
      itemBuilder: (_, i) {
        final PasienModel p = _hasil[i];
        final String nama = p.nama.toString();
        final String awal =
            nama.isEmpty ? '?' : nama.substring(0, 1).toUpperCase();
        final String lahir = p.tanggalLahir.toString();

        return ListTile(
          leading: CircleAvatar(
            backgroundColor: tema.colorScheme.primaryContainer,
            foregroundColor: tema.colorScheme.onPrimaryContainer,
            child: Text(awal),
          ),
          title: Text(nama, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${_umur(lahir)} • Lahir ${_tgl(lahir)}'),
          onTap: () => Navigator.of(context).pop(p),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Pilih Pasien',
                        style: tema.textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s3),
              TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _saatKetik,
                decoration: const InputDecoration(
                  hintText: 'Cari nama pasien...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              SizedBox(height: 320, child: _isiDaftar(context)),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// Bingkai kartu standar: putih, rounded-xl, border tipis, shadow-sm.
BoxDecoration _dekorasiKartu(BuildContext context) {
  final skema = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: skema.surface,
    borderRadius: AppRadius.xlAll,
    border: Border.all(color: skema.outlineVariant),
    boxShadow: AppShadows.sm,
  );
}

const List<String> _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// '2026-11-05' -> '05 Nov 2026'. Kosong / rusak -> '-'.
String _tgl(String? iso) {
  if (iso == null || iso.isEmpty) {
    return '-';
  }
  final DateTime? d = DateTime.tryParse(iso);
  if (d == null) {
    return '-';
  }
  final String hari = d.day.toString().padLeft(2, '0');
  return '$hari ${_bulan[d.month - 1]} ${d.year}';
}

/// '1995-03-12' -> '31 tahun'.
String _umur(String? iso) {
  final DateTime? lahir = iso == null ? null : DateTime.tryParse(iso);
  if (lahir == null) {
    return '-';
  }
  final DateTime kini = DateTime.now();
  int umur = kini.year - lahir.year;
  final bool belumUlangTahun = kini.month < lahir.month ||
      (kini.month == lahir.month && kini.day < lahir.day);
  if (belumUlangTahun) {
    umur--;
  }
  return '$umur tahun';
}

/// Teks kosong / null -> '-'.
String _isi(String? teks) {
  if (teks == null || teks.trim().isEmpty) {
    return '-';
  }
  return teks;
}

/// 60.0 -> '60', 60.5 -> '60,5'
String _angka(num nilai) {
  if (nilai == nilai.roundToDouble()) {
    return nilai.toStringAsFixed(0);
  }
  return nilai.toStringAsFixed(1).replaceAll('.', ',');
}

/// Ringkasan tanda vital: 'TD 120/80 • BB 60 kg • TB 160 cm'.
String _tandaVital(RiwayatBaris r) {
  final List<String> bagian = [];

  if (r.tekananSistolik != null && r.tekananDiastolik != null) {
    bagian.add('TD ${r.tekananSistolik}/${r.tekananDiastolik}');
  }
  if (r.beratBadanKg != null) {
    bagian.add('BB ${_angka(r.beratBadanKg!)} kg');
  }
  if (r.tinggiBadanCm != null) {
    bagian.add('TB ${_angka(r.tinggiBadanCm!)} cm');
  }

  if (bagian.isEmpty) {
    return '-';
  }
  return bagian.join(' • ');
}

/// Jembatan antara model tabel dan tampilan. SEMUA pemetaan field model ->
/// tampilan ada di sini, jadi bila nama field berbeda cukup ubah di sini.
extension _BarisRiwayat on RiwayatBaris {
  int get kunjunganId => kunjungan.id;
  int? get pemeriksaanId => pemeriksaan?.id;
  String get tanggal => kunjungan.tanggal.toString();
  int get noAntrian => kunjungan.noAntrian;
  String get status => kunjungan.status.toString();
  String? get namaBidan => bidan?.nama;
  String? get keluhanUtama => pemeriksaan?.keluhanUtama;
  String? get diagnosa => pemeriksaan?.diagnosa;
  num? get beratBadanKg => pemeriksaan?.beratBadanKg;
  num? get tinggiBadanCm => pemeriksaan?.tinggiBadanCm;
  int? get tekananSistolik => pemeriksaan?.tekananSistolik;
  int? get tekananDiastolik => pemeriksaan?.tekananDiastolik;
  String? get kontrolBerikutnya => pemeriksaan?.kontrolBerikutnya?.toString();
}