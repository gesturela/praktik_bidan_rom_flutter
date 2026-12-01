import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kunjungan_model.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/antrian_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK VIEW MODEL (lib/view_models/bidan/antrian_view_model.dart)
// =============================================================================
// View ini hanya memakai anggota berikut. Jika nama di view model Anda
// berbeda, cukup samakan di file ini (semuanya ada di class _AntrianHalamanState
// dan fungsi _keBaris di bawah).
//
//   class AntrianViewModel extends BaseViewModel {
//     List<KunjunganModel> daftar;          // isi halaman saat ini
//     int halamanSekarang, halamanTerakhir, total;
//     int jumlahSemua, jumlahMenunggu, jumlahDilayani, jumlahSelesai; // kartu KPI
//
//     Future<bool> terapkanFilter({String? cari, String? status, int halaman = 1});
//     PasienModel? pasienDari(int pasienId);
//     Future<bool> panggil(int id);         // PATCH /bidan/antrian/{id}/panggil
//   }
//
// Field yang dibaca (hanya di _keBaris):
//   KunjunganModel: id, pasienId, noAntrian, status, waktuDipanggil
//   PasienModel   : nama   (diambil view model lewat pasien_id)

/// Halaman daftar antrian pasien (peran Bidan).
///
/// Rute  : AppRoutes.bidanAntrian  ->  /bidan/antrian
/// Layout: dibungkus BidanLayout oleh ShellRoute, jadi tidak memakai Scaffold.
///
/// Jika AntrianViewModel sudah didaftarkan global di main.dart, hapus
/// ChangeNotifierProvider di bawah dan langsung kembalikan _AntrianHalaman().
class BidanAntrianIndex extends StatelessWidget {
  const BidanAntrianIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AntrianViewModel>(
      create: (_) => AntrianViewModel()..muat(),
      child: const _AntrianHalaman(),
    );
  }
}

// =============================================================================
// DATA TAMPILAN
// =============================================================================

/// Satu baris antrian dalam bentuk siap tampil.
/// Satu-satunya tempat yang membaca field KunjunganModel.
class _Baris {
  final int id;
  final String nomor;
  final String nama;
  final String status;
  final String waktuDipanggil;

  const _Baris({
    required this.id,
    required this.nomor,
    required this.nama,
    required this.status,
    required this.waktuDipanggil,
  });

  bool get bisaDipanggil => status == 'menunggu';
}

_Baris _keBaris(KunjunganModel k, PasienModel? pasien) {
  final String nama = (pasien?.nama ?? '').toString().trim();
  return _Baris(
    id: k.id,
    nomor: k.noAntrian.toString(),
    nama: nama.isEmpty ? 'Pasien tanpa nama' : nama,
    status: k.status.toString().toLowerCase(),
    waktuDipanggil: _formatJam(k.waktuDipanggil),
  );
}

/// Menerima DateTime / String / null, hasilnya "HH:mm" atau "-".
String _formatJam(dynamic nilai) {
  DateTime? waktu;
  if (nilai is DateTime) {
    waktu = nilai;
  } else if (nilai is String) {
    waktu = DateTime.tryParse(nilai);
  }
  if (waktu == null) {
    return '-';
  }
  final String jam = waktu.hour.toString().padLeft(2, '0');
  final String menit = waktu.minute.toString().padLeft(2, '0');
  return '$jam:$menit';
}

/// Tampilan satu status: teks + ikon + warna (tidak hanya warna, agar jelas
/// bagi pengguna buta warna).
class _InfoStatus {
  final String label;
  final IconData ikon;
  final Color warna;

  const _InfoStatus(this.label, this.ikon, this.warna);
}

_InfoStatus _infoStatus(String status) {
  switch (status) {
    case 'menunggu':
      return const _InfoStatus('Menunggu', Icons.hourglass_empty, AppColors.warning);
    case 'dipanggil':
      return const _InfoStatus('Dipanggil', Icons.campaign_outlined, AppColors.info);
    case 'diperiksa':
      return _InfoStatus('Diperiksa', Icons.medical_services_outlined, AppColors.pink[600]!);
    case 'selesai':
      return const _InfoStatus('Selesai', Icons.check_circle_outline, AppColors.success);
    case 'batal':
      return const _InfoStatus('Batal', Icons.cancel_outlined, AppColors.danger);
    default:
      return _InfoStatus(
        status.isEmpty ? 'Tidak diketahui' : status,
        Icons.help_outline,
        AppColors.slate[500]!,
      );
  }
}

/// Pilihan filter status: (nilai untuk API, teks di chip). null = semua.
const List<(String?, String)> _pilihanStatus = [
  (null, 'Semua'),
  ('menunggu', 'Menunggu'),
  ('dipanggil', 'Dipanggil'),
  ('diperiksa', 'Diperiksa'),
  ('selesai', 'Selesai'),
  ('batal', 'Batal'),
];

// =============================================================================
// HALAMAN
// =============================================================================

class _AntrianHalaman extends StatefulWidget {
  const _AntrianHalaman();

  @override
  State<_AntrianHalaman> createState() => _AntrianHalamanState();
}

class _AntrianHalamanState extends State<_AntrianHalaman> {
  final TextEditingController _cariCtrl = TextEditingController();
  Timer? _tundaCari;
  String? _status; // null = semua status

  bool get _adaFilter => _status != null || _cariCtrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _tundaCari?.cancel();
    _cariCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    final String kata = _cariCtrl.text.trim();
    return context.read<AntrianViewModel>().terapkanFilter(
          halaman: halaman,
          cari: kata.isEmpty ? null : kata,
          status: _status,
        );
  }

  /// Pencarian berjalan 0,4 detik setelah pengguna berhenti mengetik.
  void _saatCariBerubah(String _) {
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _muat();
      }
    });
  }

  void _pilihStatus(String? nilai) {
    if (_status == nilai) {
      return;
    }
    setState(() => _status = nilai);
    _muat();
  }

  void _hapusFilter() {
    _tundaCari?.cancel();
    _cariCtrl.clear();
    setState(() => _status = null);
    _muat();
  }

  void _lihat(_Baris b) {
    context.go(AppRoutes.toBidanAntrianShow(b.id.toString()));
  }

  Future<void> _panggil(_Baris b) async {
    final AntrianViewModel vm = context.read<AntrianViewModel>();

    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Panggil pasien?',
      pesan: 'Panggil ${b.nama} dengan nomor antrian ${b.nomor}?',
      teksYa: 'Panggil',
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.panggil(b.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, '${b.nama} dipanggil.');
      await _muat(halaman: vm.halamanSekarang);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Pasien gagal dipanggil.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Consumer<AntrianViewModel>(
      builder: (context, vm, _) {
        final List<_Baris> baris = vm.daftar.map((k) => _keBaris(k, vm.pasienDari(k.pasienId))).toList();

        return RefreshIndicator(
          onRefresh: () => _muat(halaman: 1),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: AppContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(sibuk: vm.sedangMemuat, onMuatUlang: () => _muat()),
                  const SizedBox(height: AppSpacing.s6),
                  _BarisKpi(vm: vm),
                  const SizedBox(height: AppSpacing.s6),
                  _BarFilter(
                    controller: _cariCtrl,
                    status: _status,
                    onCari: _saatCariBerubah,
                    onCariLangsung: (_) {
                      _tundaCari?.cancel();
                      _muat();
                    },
                    onBersihkanCari: () {
                      _cariCtrl.clear();
                      _muat();
                    },
                    onPilihStatus: _pilihStatus,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _KartuData(
                    vm: vm,
                    baris: baris,
                    adaFilter: _adaFilter,
                    onLihat: _lihat,
                    onPanggil: _panggil,
                    onCobaLagi: () => _muat(),
                    onHapusFilter: _hapusFilter,
                    onHalaman: (h) => _muat(halaman: h),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onMuatUlang;

  const _Header({required this.sibuk, required this.onMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: AppSpacing.s3,
      spacing: AppSpacing.s4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text('Antrian Pasien', style: tema.textTheme.headlineMedium),
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              'Pantau urutan pasien dan panggil sesuai nomor antrian.',
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: sibuk ? null : onMuatUlang,
          icon: const Icon(Icons.refresh, size: 20),
          label: const Text('Muat ulang'),
        ),
      ],
    );
  }
}

// =============================================================================
// KARTU KPI (ikon di kiri, warna pastel - mengikuti CRUD_DESIGN.md)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final AntrianViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    // Saat pertama kali memuat, tampilkan "-" agar tidak terbaca sebagai 0.
    final bool belumAda = vm.sedangMemuat && vm.daftar.isEmpty;
    String angka(int n) => belumAda ? '-' : n.toString();

    final List<_Kpi> kartu = [
      _Kpi('Total antrian', angka(vm.jumlahSemua), Icons.format_list_numbered, AppColors.info),
      _Kpi('Selesai', angka(vm.jumlahSelesai), Icons.check_circle_outline, AppColors.success),
      _Kpi('Menunggu', angka(vm.jumlahMenunggu), Icons.hourglass_empty, AppColors.warning),
      _Kpi('Sedang dilayani', angka(vm.jumlahDilayani), Icons.medical_services_outlined, AppColors.pink[600]!),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        // 2 kolom di layar sempit, 4 kolom di layar lebar. Selalu mengisi 100% lebar.
        final int kolom = c.maxWidth < Breakpoints.md ? 2 : 4;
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

class _Kpi {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color warna;

  const _Kpi(this.label, this.nilai, this.ikon, this.warna);
}

class _KartuKpi extends StatelessWidget {
  final _Kpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.label}: ${data.nilai}',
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
                    Text(
                      data.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.nilai,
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
      ),
    );
  }
}

// =============================================================================
// BAR PENCARIAN & FILTER STATUS
// =============================================================================

class _BarFilter extends StatelessWidget {
  final TextEditingController controller;
  final String? status;
  final ValueChanged<String> onCari;
  final ValueChanged<String> onCariLangsung;
  final VoidCallback onBersihkanCari;
  final ValueChanged<String?> onPilihStatus;

  const _BarFilter({
    required this.controller,
    required this.status,
    required this.onCari,
    required this.onCariLangsung,
    required this.onBersihkanCari,
    required this.onPilihStatus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget cari = TextField(
      controller: controller,
      onChanged: onCari,
      onSubmitted: onCariLangsung,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau nomor antrian...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, nilai, _) {
            if (nilai.text.isEmpty) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: 'Hapus pencarian',
              icon: const Icon(Icons.close),
              onPressed: onBersihkanCari,
            );
          },
        ),
      ),
    );

    final Widget filter = _FilterStatus(status: status, onPilih: onPilihStatus);

    // CRUD_DESIGN.md 3.C: pencarian full-width + dropdown filter di sisi kanan.
    // Di layar sempit keduanya disusun atas-bawah.
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cari,
              const SizedBox(height: AppSpacing.s3),
              filter,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: cari),
            const SizedBox(width: AppSpacing.s4),
            SizedBox(width: 220, child: filter),
          ],
        );
      },
    );
  }
}

/// Dropdown filter status. Bentuknya mengikuti InputDecorationTheme
/// (border slate-300, sudut rounded-lg) agar sama dengan kolom pencarian.
class _FilterStatus extends StatelessWidget {
  final String? status;
  final ValueChanged<String?> onPilih;

  const _FilterStatus({required this.status, required this.onPilih});

  @override
  Widget build(BuildContext context) {
    // DropdownButton memakai '' untuk "Semua status" (null = tidak ada pilihan).
    return Semantics(
      label: 'Filter status antrian',
      child: InputDecorator(
        decoration: const InputDecoration(prefixIcon: Icon(Icons.filter_list)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: status ?? '',
            isExpanded: true,
            isDense: true,
            borderRadius: AppRadius.lgAll,
            icon: const Icon(Icons.keyboard_arrow_down),
            items: [
              for (final p in _pilihanStatus)
                DropdownMenuItem<String>(
                  value: p.$1 ?? '',
                  child: Text(p.$1 == null ? 'Semua status' : p.$2),
                ),
            ],
            onChanged: (nilai) {
              if (nilai == null) {
                return;
              }
              onPilih(nilai.isEmpty ? null : nilai);
            },
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KARTU DATA (tabel / daftar + state kosong, error, memuat + footer)
// =============================================================================

class _KartuData extends StatelessWidget {
  final AntrianViewModel vm;
  final List<_Baris> baris;
  final bool adaFilter;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onPanggil;
  final VoidCallback onCobaLagi;
  final VoidCallback onHapusFilter;
  final ValueChanged<int> onHalaman;

  const _KartuData({
    required this.vm,
    required this.baris,
    required this.adaFilter,
    required this.onLihat,
    required this.onPanggil,
    required this.onCobaLagi,
    required this.onHapusFilter,
    required this.onHalaman,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool pertamaMemuat = vm.sedangMemuat && baris.isEmpty;
    final bool gagalMemuat = vm.adaError && baris.isEmpty && !vm.sedangMemuat;
    final bool kosong = !vm.sedangMemuat && !vm.adaError && baris.isEmpty;

    Widget isi;
    if (pertamaMemuat) {
      isi = const _Skeleton();
    } else if (gagalMemuat) {
      isi = _StateTengah(
        ikon: vm.error?.masalahJaringan == true ? Icons.cloud_off : Icons.error_outline,
        judul: 'Data antrian tidak dapat dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        aksi: FilledButton.icon(
          onPressed: onCobaLagi,
          icon: const Icon(Icons.refresh, size: 20),
          label: const Text('Coba lagi'),
        ),
      );
    } else if (kosong) {
      isi = adaFilter
          ? _StateTengah(
              ikon: Icons.search_off,
              judul: 'Tidak ada antrian yang cocok',
              pesan: 'Ubah kata kunci atau pilih status lain.',
              aksi: OutlinedButton(
                onPressed: onHapusFilter,
                child: const Text('Hapus filter'),
              ),
            )
          : const _StateTengah(
              ikon: Icons.event_available_outlined,
              judul: 'Belum ada antrian',
              pesan: 'Pasien yang didaftarkan staf akan muncul di sini.',
            );
    } else {
      isi = LayoutBuilder(
        builder: (context, c) {
          final bool sempit = c.maxWidth < Breakpoints.sm;
          return sempit
              ? _DaftarKartu(
                  baris: baris,
                  terkunci: vm.sedangMenyimpan,
                  onLihat: onLihat,
                  onPanggil: onPanggil,
                )
              : _Tabel(
                  baris: baris,
                  terkunci: vm.sedangMenyimpan,
                  onLihat: onLihat,
                  onPanggil: onPanggil,
                );
        },
      );
    }

    return Container(
      width: double.infinity,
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
          // Penanda memuat ulang (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: vm.sedangMemuat && baris.isNotEmpty
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (baris.isNotEmpty) ...[
            const Divider(),
            _Footer(vm: vm, onHalaman: onHalaman),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// TABEL (layar >= 640 dp) - selalu 100% lebar
// =============================================================================

/// Susunan kolom (mengikuti CRUD_DESIGN.md, bagian 3.D):
///   0 No. antrian (kode unik) | 1 Pasien | 2 Dipanggil pukul (keterangan)
///   3 Status (badge)          | 4 Aksi (terkunci di sisi terkanan)
///
/// Kolom nomor & aksi berlebar tetap supaya tombol "Panggil" tidak pernah
/// terpotong; tiga kolom lainnya berbagi sisa lebar secara proporsional,
/// sehingga tabel selalu 100% lebar.
const int _jumlahKolom = 5;
const List<double?> _lebarTetap = [96, null, null, null, 184];
const List<int> _flexKolom = [0, 5, 3, 3, 0];

/// Satu sel tabel pada kolom ke-[i] (dipakai kepala, isi, dan skeleton).
Widget _selTabel(int i, Widget anak, {Alignment rata = Alignment.centerLeft}) {
  final Widget isi = Align(alignment: rata, child: anak);
  final double? lebar = _lebarTetap[i];
  if (lebar != null) {
    return SizedBox(width: lebar, child: isi);
  }
  return Expanded(flex: _flexKolom[i], child: isi);
}

class _Tabel extends StatelessWidget {
  final List<_Baris> baris;
  final bool terkunci;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onPanggil;

  const _Tabel({
    required this.baris,
    required this.terkunci,
    required this.onLihat,
    required this.onPanggil,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gayaKepala = tema.textTheme.labelMedium
        ?.copyWith(fontWeight: FontWeight.w600);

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
              _selTabel(0, Text('No. antrian', style: gayaKepala)),
              _selTabel(1, Text('Pasien', style: gayaKepala)),
              _selTabel(2, Text('Dipanggil pukul', style: gayaKepala)),
              _selTabel(3, Text('Status', style: gayaKepala)),
              _selTabel(4, Text('Aksi', style: gayaKepala), rata: Alignment.centerRight),
            ],
          ),
        ),
        const Divider(),

        // ---- Isi tabel
        for (int i = 0; i < baris.length; i++) ...[
          InkWell(
            onTap: () => onLihat(baris[i]),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s4,
                vertical: AppSpacing.s2,
              ),
              child: Row(
                children: [
                  _selTabel(0, _LencanaNomor(nomor: baris[i].nomor)),
                  _selTabel(
                    1,
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.s3),
                      child: Text(
                        baris[i].nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  _selTabel(
                    2,
                    Text(baris[i].waktuDipanggil, style: tema.textTheme.bodyMedium),
                  ),
                  _selTabel(3, _LencanaStatus(status: baris[i].status)),
                  _selTabel(
                    4,
                    _Aksi(
                      baris: baris[i],
                      terkunci: terkunci,
                      onLihat: onLihat,
                      onPanggil: onPanggil,
                    ),
                    rata: Alignment.centerRight,
                  ),
                ],
              ),
            ),
          ),
          if (i < baris.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// =============================================================================
// DAFTAR KARTU (layar < 640 dp)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<_Baris> baris;
  final bool terkunci;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onPanggil;

  const _DaftarKartu({
    required this.baris,
    required this.terkunci,
    required this.onLihat,
    required this.onPanggil,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < baris.length; i++) ...[
          InkWell(
            onTap: () => onLihat(baris[i]),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _LencanaNomor(nomor: baris[i].nomor),
                      const SizedBox(width: AppSpacing.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              baris[i].nama,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: tema.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Dipanggil pukul ${baris[i].waktuDipanggil}',
                              style: tema.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _LencanaStatus(status: baris[i].status),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => onLihat(baris[i]),
                          icon: const Icon(Icons.visibility_outlined, size: 20),
                          label: const Text('Lihat detail'),
                        ),
                      ),
                      if (baris[i].bisaDipanggil) ...[
                        const SizedBox(width: AppSpacing.s2),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: terkunci ? null : () => onPanggil(baris[i]),
                            icon: const Icon(Icons.campaign_outlined, size: 20),
                            label: const Text('Panggil'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (i < baris.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// =============================================================================
// KOMPONEN KECIL
// =============================================================================

/// Kotak nomor antrian (ukuran tetap 44 x 44, tidak melebar mengikuti kolom).
///
/// Catatan: Container dengan `alignment` akan memenuhi lebar yang tersedia,
/// sehingga di dalam sel tabel badge ikut melebar. Karena itu memakai
/// SizedBox + Center + FittedBox.
class _LencanaNomor extends StatelessWidget {
  final String nomor;

  const _LencanaNomor({required this.nomor});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Nomor antrian $nomor',
      child: ExcludeSemantics(
        child: Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s1),
          decoration: BoxDecoration(
            color: skema.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                nomor,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: skema.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge status: ikon + teks + warna.
class _LencanaStatus extends StatelessWidget {
  final String status;

  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    final info = _infoStatus(status);
    final bool gelap = Theme.of(context).brightness == Brightness.dark;

    // Teks dibuat lebih gelap (mode terang) / lebih terang (mode gelap)
    // supaya kontrasnya cukup terhadap latar badge.
    final Color teks = gelap
        ? Color.lerp(info.warna, Colors.white, 0.45)!
        : Color.lerp(info.warna, Colors.black, 0.35)!;

    return Semantics(
      label: 'Status: ${info.label}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s3,
            vertical: AppSpacing.s1 + 2,
          ),
          decoration: BoxDecoration(
            color: info.warna.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(info.ikon, size: 16, color: teks),
              const SizedBox(width: AppSpacing.s1 + 2),
              Text(
                info.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: teks,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kolom aksi pada tabel (rata kanan): panggil (jika menunggu) + lihat detail.
class _Aksi extends StatelessWidget {
  final _Baris baris;
  final bool terkunci;
  final ValueChanged<_Baris> onLihat;
  final ValueChanged<_Baris> onPanggil;

  const _Aksi({
    required this.baris,
    required this.terkunci,
    required this.onLihat,
    required this.onPanggil,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (baris.bisaDipanggil) ...[
          FilledButton.tonalIcon(
            onPressed: terkunci ? null : () => onPanggil(baris),
            icon: const Icon(Icons.campaign_outlined, size: 18),
            label: const Text('Panggil'),
            // Lebih ringkas daripada tombol standar agar tinggi baris tabel stabil.
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
            ),
          ),
          const SizedBox(width: AppSpacing.s1),
        ],
        IconButton(
          tooltip: 'Lihat detail antrian ${baris.nomor}',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(baris),
        ),
      ],
    );
  }
}

/// Footer: info jumlah data (kiri) + panah halaman (kanan).
class _Footer extends StatelessWidget {
  final AntrianViewModel vm;
  final ValueChanged<int> onHalaman;

  const _Footer({required this.vm, required this.onHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir;
    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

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
          Text(
            'Halaman $sekarang dari $terakhir - Total ${vm.total} data',
            style: tema.textTheme.bodySmall,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Halaman sebelumnya',
                icon: const Icon(Icons.chevron_left),
                onPressed: bisaMundur ? () => onHalaman(sekarang - 1) : null,
              ),
              IconButton(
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

// =============================================================================
// STATE: KOSONG / ERROR (di tengah kartu) & SKELETON
// =============================================================================

class _StateTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget? aksi;

  const _StateTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.s1),
          Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
          if (aksi != null) ...[
            const SizedBox(height: AppSpacing.s4),
            aksi!,
          ],
        ],
      ),
    );
  }
}

/// Kerangka loading berbentuk baris tabel 100% lebar (tanpa animasi,
/// sehingga aman bagi pengguna yang mematikan animasi).
/// Memakai pembagian kolom yang sama dengan tabel (_selTabel).
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang() {
      return FractionallySizedBox(
        widthFactor: 0.7,
        child: Container(
          height: 16,
          decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
        ),
      );
    }

    return Semantics(
      label: 'Memuat data antrian',
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (int i = 0; i < 6; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s4,
                ),
                child: Row(
                  children: [
                    for (int k = 0; k < _jumlahKolom; k++) _selTabel(k, batang()),
                  ],
                ),
              ),
              if (i < 5) const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}