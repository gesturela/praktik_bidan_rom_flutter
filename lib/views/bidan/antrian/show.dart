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
// Selain anggota yang sudah dipakai index.dart, halaman ini membutuhkan:
//
//   KunjunganModel? detail;                  // hasil GET /bidan/antrian/{id}
//   Future<bool> muatDetail(int id);         // mengisi `detail` + data pasien
//   PasienModel? pasienDari(int pasienId);   // data pasien untuk detail
//   Future<bool> panggil(int id);
//
// Field yang dibaca (hanya di _keDetail):
//   KunjunganModel: id, pasienId, noAntrian, status, tanggal, waktuDipanggil,
//                   waktuSelesai
//   PasienModel   : nama, tanggalLahir, noHpPribadi, alamat
//
// Catatan: "Didaftarkan oleh" dan "Layanan yang dipilih" tidak ditampilkan
// karena kolom tabel kunjungan hanya menyimpan ID (didaftarkan_oleh), dan
// kunjungan_layanan tidak punya endpoint untuk peran Bidan.

/// Halaman detail satu antrian (peran Bidan).
///
/// Rute  : AppRoutes.bidanAntrianShow  ->  /bidan/antrian/:id
/// Layout: dibungkus BidanLayout oleh ShellRoute, jadi tidak memakai Scaffold.
///
/// Jika AntrianViewModel sudah didaftarkan global di main.dart, hapus
/// ChangeNotifierProvider di bawah dan panggil muatDetail dari initState.
class BidanAntrianShow extends StatelessWidget {
  final String id;

  const BidanAntrianShow({super.key, required this.id});

  /// Rute memberi id berupa teks; API & model memakai int.
  /// Tidak valid -> 0 (server menjawab 404, halaman menampilkan "tidak ditemukan").
  int get idAngka => int.tryParse(id) ?? 0;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AntrianViewModel>(
      create: (_) => AntrianViewModel()..muatDetail(idAngka),
      child: _DetailHalaman(id: idAngka),
    );
  }
}

// =============================================================================
// DATA TAMPILAN
// =============================================================================

class _Detail {
  final int id;
  final String pasienId;
  final String nomor;
  final String status;
  final String nama;
  final String umur;
  final String tanggalLahir;
  final String noHp;
  final String alamat;
  final String tanggalKunjungan;
  final String dipanggil;
  final String selesai;

  const _Detail({
    required this.id,
    required this.pasienId,
    required this.nomor,
    required this.status,
    required this.nama,
    required this.umur,
    required this.tanggalLahir,
    required this.noHp,
    required this.alamat,
    required this.tanggalKunjungan,
    required this.dipanggil,
    required this.selesai,
  });

  bool get bisaDipanggil => status == 'menunggu';
  bool get bisaMulaiPemeriksaan => status == 'dipanggil';
  bool get sedangDiperiksa => status == 'diperiksa';
}

/// Satu-satunya tempat yang membaca field model.
_Detail _keDetail(KunjunganModel k, PasienModel? pasien) {
  final String nama = (pasien?.nama ?? '').toString().trim();

  return _Detail(
    id: k.id,
    pasienId: k.pasienId.toString(),
    nomor: k.noAntrian.toString(),
    status: k.status.toString().toLowerCase(),
    nama: nama.isEmpty ? 'Pasien tanpa nama' : nama,
    umur: _hitungUmur(pasien?.tanggalLahir),
    tanggalLahir: _formatTanggal(pasien?.tanggalLahir),
    noHp: _teksAtauStrip(pasien?.noHpPribadi),
    alamat: _teksAtauStrip(pasien?.alamat),
    tanggalKunjungan: _formatTanggal(k.tanggal),
    dipanggil: _formatTanggalJam(k.waktuDipanggil),
    selesai: _formatTanggalJam(k.waktuSelesai),
  );
}

String _teksAtauStrip(dynamic nilai) {
  final String teks = (nilai ?? '').toString().trim();
  return teks.isEmpty ? '-' : teks;
}

DateTime? _keWaktu(dynamic nilai) {
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is String) {
    return DateTime.tryParse(nilai);
  }
  return null;
}

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');

/// "12 November 2026" atau "-".
String _formatTanggal(dynamic nilai) {
  final DateTime? w = _keWaktu(nilai);
  if (w == null) {
    return '-';
  }
  return '${w.day} ${_namaBulan[w.month - 1]} ${w.year}';
}

/// "12 November 2026, 14:05" atau "-".
String _formatTanggalJam(dynamic nilai) {
  final DateTime? w = _keWaktu(nilai);
  if (w == null) {
    return '-';
  }
  return '${_formatTanggal(w)}, ${_dua(w.hour)}:${_dua(w.minute)}';
}

/// "28 tahun" atau "-".
String _hitungUmur(dynamic tanggalLahir) {
  final DateTime? lahir = _keWaktu(tanggalLahir);
  if (lahir == null) {
    return '-';
  }
  final DateTime sekarang = DateTime.now();
  int umur = sekarang.year - lahir.year;
  final bool belumUlangTahun = sekarang.month < lahir.month ||
      (sekarang.month == lahir.month && sekarang.day < lahir.day);
  if (belumUlangTahun) {
    umur = umur - 1;
  }
  return umur < 0 ? '-' : '$umur tahun';
}

/// Tampilan satu status: teks + ikon + warna (tidak hanya warna).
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

// =============================================================================
// HALAMAN
// =============================================================================

class _DetailHalaman extends StatefulWidget {
  final int id;

  const _DetailHalaman({required this.id});

  @override
  State<_DetailHalaman> createState() => _DetailHalamanState();
}

class _DetailHalamanState extends State<_DetailHalaman> {
  Future<void> _muat() {
    return context.read<AntrianViewModel>().muatDetail(widget.id);
  }

  void _kembali() {
    context.go(AppRoutes.bidanAntrian);
  }

  Future<void> _panggil(_Detail d) async {
    final AntrianViewModel vm = context.read<AntrianViewModel>();

    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Panggil pasien?',
      pesan: 'Panggil ${d.nama} dengan nomor antrian ${d.nomor}?',
      teksYa: 'Panggil',
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.panggil(d.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, '${d.nama} dipanggil.');
      await _muat();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Pasien gagal dipanggil.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AntrianViewModel>(
      builder: (context, vm, _) {
        final KunjunganModel? model = vm.detail;
        final _Detail? d =
            model == null ? null : _keDetail(model, vm.pasienDari(model.pasienId));

        Widget isi;
        if (d == null && vm.sedangMemuat) {
          isi = const _SkeletonDetail();
        } else if (d == null) {
          isi = _StateError(
            tidakDitemukan: vm.error?.tidakDitemukan == true,
            masalahJaringan: vm.error?.masalahJaringan == true,
            pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
            onCobaLagi: _muat,
            onKembali: _kembali,
          );
        } else {
          isi = _Isi(
            d: d,
            terkunci: vm.sedangMenyimpan,
            onPanggil: () => _panggil(d),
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
                  _Header(
                    status: d?.status,
                    sibuk: vm.sedangMemuat,
                    onKembali: _kembali,
                    onMuatUlang: _muat,
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  isi,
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
  final String? status;
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback onMuatUlang;

  const _Header({
    required this.status,
    required this.sibuk,
    required this.onKembali,
    required this.onMuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar antrian',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Antrian', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Data pasien, waktu pelayanan, dan tindakan untuk antrian ini.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        IconButton(
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
          onPressed: sibuk ? null : onMuatUlang,
        ),
      ],
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatelessWidget {
  final _Detail d;
  final bool terkunci;
  final VoidCallback onPanggil;

  const _Isi({
    required this.d,
    required this.terkunci,
    required this.onPanggil,
  });

  @override
  Widget build(BuildContext context) {
    final List<Widget> kartuPasien = [_KartuPasien(d: d)];
    final List<Widget> kartuKunjungan = [_KartuKunjungan(d: d)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Ringkasan(d: d, terkunci: terkunci, onPanggil: onPanggil),
        const SizedBox(height: AppSpacing.s4),
        if (d.status == 'batal') ...[
          const _BannerBatal(),
          const SizedBox(height: AppSpacing.s4),
        ] else ...[
          _Progres(d: d),
          const SizedBox(height: AppSpacing.s4),
        ],

        // Dua kolom sejajar di layar lebar, satu kolom di layar sempit.
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= Breakpoints.md) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: kartuPasien)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: Column(children: kartuKunjungan)),
                ],
              );
            }
            return Column(
              children: [
                ...kartuPasien,
                const SizedBox(height: AppSpacing.s4),
                ...kartuKunjungan,
              ],
            );
          },
        ),
      ],
    );
  }
}

// =============================================================================
// KARTU RINGKASAN (nomor, nama, status, tombol tindakan)
// =============================================================================

class _Ringkasan extends StatelessWidget {
  final _Detail d;
  final bool terkunci;
  final VoidCallback onPanggil;

  const _Ringkasan({
    required this.d,
    required this.terkunci,
    required this.onPanggil,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> tindakan = [];
    if (d.bisaDipanggil) {
      tindakan.add(
        FilledButton.icon(
          onPressed: terkunci ? null : onPanggil,
          icon: const Icon(Icons.campaign_outlined, size: 20),
          label: const Text('Panggil pasien'),
        ),
      );
    }
    if (d.bisaMulaiPemeriksaan) {
      tindakan.add(
        FilledButton.icon(
          onPressed: () => context.go(
            AppRoutes.toBidanPemeriksaanCreate(kunjunganId: d.id.toString()),
          ),
          icon: const Icon(Icons.medical_services_outlined, size: 20),
          label: const Text('Mulai pemeriksaan'),
        ),
      );
    }
    if (d.sedangDiperiksa) {
      tindakan.add(
        FilledButton.icon(
          onPressed: () => context.go(AppRoutes.bidanPemeriksaan),
          icon: const Icon(Icons.assignment_outlined, size: 20),
          label: const Text('Lihat pemeriksaan'),
        ),
      );
    }

    return _Bingkai(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: 'Nomor antrian ${d.nomor}',
                  child: ExcludeSemantics(
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 72),
                      height: 72,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tema.colorScheme.primaryContainer,
                        borderRadius: AppRadius.xlAll,
                      ),
                      child: Text(
                        d.nomor,
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: tema.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        'Kunjungan ${d.tanggalKunjungan}',
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      _LencanaStatus(status: d.status),
                    ],
                  ),
                ),
              ],
            ),
            if (tindakan.isNotEmpty)
              Wrap(spacing: AppSpacing.s2, runSpacing: AppSpacing.s2, children: tindakan),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// PROGRES PELAYANAN (urutan nyata: menunggu -> dipanggil -> diperiksa -> selesai)
// =============================================================================

class _Progres extends StatelessWidget {
  final _Detail d;

  const _Progres({required this.d});

  static const List<(String, String, IconData)> _langkah = [
    ('menunggu', 'Menunggu', Icons.hourglass_empty),
    ('dipanggil', 'Dipanggil', Icons.campaign_outlined),
    ('diperiksa', 'Diperiksa', Icons.medical_services_outlined),
    ('selesai', 'Selesai', Icons.check),
  ];

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;

    int posisi = 0;
    for (int i = 0; i < _langkah.length; i++) {
      if (_langkah[i].$1 == d.status) {
        posisi = i;
      }
    }

    // Keterangan waktu di bawah langkah yang punya catatan waktu.
    String? waktu(int i) {
      if (i == 1 && d.dipanggil != '-') {
        return d.dipanggil.split(', ').last;
      }
      if (i == 3 && d.selesai != '-') {
        return d.selesai.split(', ').last;
      }
      return null;
    }

    return _Kartu(
      judul: 'Progres pelayanan',
      ikon: Icons.timeline,
      child: Semantics(
        label: 'Progres pelayanan, tahap saat ini ${_langkah[posisi].$2}',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < _langkah.length; i++)
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: i == 0
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 2,
                                  color: i <= posisi ? skema.primary : skema.outlineVariant,
                                ),
                        ),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i <= posisi ? skema.primary : skema.surface,
                            border: Border.all(
                              color: i <= posisi ? skema.primary : skema.outline,
                              width: 2,
                            ),
                          ),
                          // Selesai = centang, saat ini = ikon tahap, belum = ikon redup.
                          child: Icon(
                            i < posisi ? Icons.check : _langkah[i].$3,
                            size: 18,
                            color: i <= posisi ? skema.onPrimary : skema.onSurfaceVariant,
                          ),
                        ),
                        Expanded(
                          child: i == _langkah.length - 1
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 2,
                                  color: i < posisi ? skema.primary : skema.outlineVariant,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(
                      _langkah[i].$2,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodySmall?.copyWith(
                        fontWeight: i == posisi ? FontWeight.w700 : FontWeight.w400,
                        color: i == posisi ? skema.onSurface : skema.onSurfaceVariant,
                      ),
                    ),
                    if (waktu(i) != null)
                      Text(waktu(i)!, style: tema.textTheme.labelSmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BannerBatal extends StatelessWidget {
  const _BannerBatal();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;
    final Color teks = gelap
        ? Color.lerp(AppColors.danger, Colors.white, 0.45)!
        : Color.lerp(AppColors.danger, Colors.black, 0.35)!;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.10),
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cancel_outlined, color: teks),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Antrian ini dibatalkan',
                    style: tema.textTheme.titleSmall?.copyWith(color: teks),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pasien tidak dapat dipanggil. Pendaftaran ulang dilakukan oleh staf.',
                    style: tema.textTheme.bodyMedium,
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
// KARTU INFORMASI
// =============================================================================

class _KartuPasien extends StatelessWidget {
  final _Detail d;

  const _KartuPasien({required this.d});

  @override
  Widget build(BuildContext context) {
    final bool adaPasien = d.pasienId.isNotEmpty;

    return _Kartu(
      judul: 'Data pasien',
      ikon: Icons.person_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisInfo('Nama', d.nama),
          _BarisInfo('Usia', d.umur),
          _BarisInfo('Tanggal lahir', d.tanggalLahir),
          _BarisInfo('No. HP', d.noHp),
          _BarisInfo('Alamat', d.alamat),
          if (adaPasien) ...[
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.go(
                    AppRoutes.toBidanRiwayatPasien(pasienId: d.pasienId),
                  ),
                  icon: const Icon(Icons.manage_search_outlined, size: 20),
                  label: const Text('Riwayat pasien'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go(
                    AppRoutes.toBidanAlergi(pasienId: d.pasienId),
                  ),
                  icon: const Icon(Icons.report_problem_outlined, size: 20),
                  label: const Text('Alergi pasien'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KartuKunjungan extends StatelessWidget {
  final _Detail d;

  const _KartuKunjungan({required this.d});

  @override
  Widget build(BuildContext context) {
    return _Kartu(
      judul: 'Informasi kunjungan',
      ikon: Icons.event_note_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisInfo('No. antrian', d.nomor),
          _BarisInfo('Tanggal', d.tanggalKunjungan),
          _BarisInfo('Dipanggil', d.dipanggil),
          _BarisInfo('Selesai', d.selesai),
        ],
      ),
    );
  }
}

// =============================================================================
// KOMPONEN DASAR
// =============================================================================

/// Bingkai kartu: putih, rounded-xl, border tipis, shadow-sm.
class _Bingkai extends StatelessWidget {
  final Widget child;

  const _Bingkai({required this.child});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: skema.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: skema.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: child,
    );
  }
}

/// Kartu dengan judul berikon + garis pemisah + isi.
class _Kartu extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget child;

  const _Kartu({required this.judul, required this.ikon, required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return _Bingkai(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Row(
              children: [
                Icon(ikon, size: 22, color: tema.colorScheme.primary),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(judul, style: tema.textTheme.titleMedium),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Satu baris "label : nilai".
class _BarisInfo extends StatelessWidget {
  final String label;
  final String nilai;

  const _BarisInfo(this.label, this.nilai);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
      child: Semantics(
        container: true,
        label: '$label: $nilai',
        child: ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(label, style: tema.textTheme.bodySmall),
              ),
              Expanded(
                flex: 3,
                child: Text(nilai, style: tema.textTheme.bodyMedium),
              ),
            ],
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

// =============================================================================
// STATE: ERROR & SKELETON
// =============================================================================

class _StateError extends StatelessWidget {
  final bool tidakDitemukan;
  final bool masalahJaringan;
  final String pesan;
  final VoidCallback onCobaLagi;
  final VoidCallback onKembali;

  const _StateError({
    required this.tidakDitemukan,
    required this.masalahJaringan,
    required this.pesan,
    required this.onCobaLagi,
    required this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final IconData ikon = tidakDitemukan
        ? Icons.search_off
        : (masalahJaringan ? Icons.cloud_off : Icons.error_outline);
    final String judul =
        tidakDitemukan ? 'Antrian tidak ditemukan' : 'Detail antrian tidak dapat dimuat';

    return _Bingkai(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s6,
          vertical: AppSpacing.s12,
        ),
        child: Column(
          children: [
            Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: onKembali,
                  child: const Text('Kembali ke daftar'),
                ),
                if (!tidakDitemukan)
                  FilledButton.icon(
                    onPressed: onCobaLagi,
                    icon: const Icon(Icons.refresh, size: 20),
                    label: const Text('Coba lagi'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kerangka loading yang mengikuti bentuk halaman (statis, tanpa animasi).
class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang(double tinggi, {double lebar = double.infinity}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    Widget kartu(int baris) {
      return _Bingkai(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              batang(20, lebar: 160),
              const SizedBox(height: AppSpacing.s4),
              for (int i = 0; i < baris; i++) ...[
                batang(14),
                const SizedBox(height: AppSpacing.s3),
              ],
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Memuat detail antrian',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kartu(2),
            const SizedBox(height: AppSpacing.s4),
            LayoutBuilder(
              builder: (context, c) {
                if (c.maxWidth >= Breakpoints.md) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: kartu(5)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: kartu(5)),
                    ],
                  );
                }
                return Column(
                  children: [
                    kartu(5),
                    const SizedBox(height: AppSpacing.s4),
                    kartu(5),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}