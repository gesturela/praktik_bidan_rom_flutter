import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kehamilan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/kehamilan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// KehamilanViewModel (extends BaseViewModel)
//   KehamilanModel? kehamilan               data yang ditampilkan
//   Future<void> ambil(int id)              GET /kehamilan/{id}
//   Future<bool> hapus(int id)              DELETE; true = berhasil
//   String namaPasienDari(int pasienId)     nama pasien (dari JSON, bukan dari model)
//   (dari BaseViewModel) sedangMemuat, sedangMenyimpan, adaError, pesanError, error
//
// KehamilanModel
//   int id, int pasienId,
//   DateTime hpht, int kehamilanKe, DateTime? tanggalBerakhir
// =============================================================================

/// Halaman detail kehamilan (peran Admin). Rute: /admin/kehamilan/:id
class AdminKehamilanShow extends StatelessWidget {
  final String id;

  const AdminKehamilanShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => KehamilanViewModel(),
      child: _Isi(id: id),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

DateTime _hariIni() {
  final DateTime n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime _hpl(DateTime hpht) {
  return DateTime(hpht.year, hpht.month, hpht.day + 280);
}

/// Jumlah hari sejak HPHT (negatif bila HPHT di masa depan).
int _hariSejakHpht(KehamilanModel k) {
  return _hariIni().difference(DateTime(k.hpht.year, k.hpht.month, k.hpht.day)).inDays;
}

/// Nama pasien diambil dari view model (model tabel tidak menyimpan nama).
String _namaPasien(BuildContext context, KehamilanModel k) {
  return context.read<KehamilanViewModel>().namaPasienDari(k.pasienId);
}

enum _Status { hamil, segera, lewat, selesai }

_Status _statusDari(KehamilanModel k) {
  if (k.tanggalBerakhir != null) {
    return _Status.selesai;
  }
  final int sisa = _hpl(k.hpht).difference(_hariIni()).inDays;
  if (sisa < 0) {
    return _Status.lewat;
  }
  if (sisa <= 30) {
    return _Status.segera;
  }
  return _Status.hamil;
}

Color _warnaTeks(BuildContext context, Color dasar) {
  final bool gelap = Theme.of(context).brightness == Brightness.dark;
  return Color.lerp(dasar, gelap ? Colors.white : Colors.black, gelap ? 0.4 : 0.35)!;
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatefulWidget {
  final String id;

  const _Isi({required this.id});

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  int? get _idAngka => int.tryParse(widget.id);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  Future<void> _muat() async {
    final int? id = _idAngka;
    if (id == null) {
      return;
    }
    await context.read<KehamilanViewModel>().ambil(id);
  }

  void _kembali() {
    context.go(AppRoutes.adminKehamilan);
  }

  void _ubah() {
    context.go(AppRoutes.toAdminKehamilanEdit(widget.id));
  }

  Future<void> _hapus(KehamilanModel k) async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: 'Kehamilan ke-${k.kehamilanKe} - ${_namaPasien(context, k)}',
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(k.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data kehamilan berhasil dihapus.');
      _kembali();
      return;
    }

    if (vm.error != null && vm.error!.konflik) {
      Notifier.gagal(
        context,
        'Kehamilan ini sudah dipakai pada kunjungan, sehingga tidak dapat dihapus.',
      );
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menghapus data.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KehamilanViewModel vm = context.watch<KehamilanViewModel>();
    final KehamilanModel? k = vm.kehamilan;

    Widget isi;
    if (k == null && vm.sedangMemuat) {
      isi = const _Kerangka();
    } else if (k == null) {
      final bool hilang = _idAngka == null || (vm.error?.tidakDitemukan ?? false);
      isi = _PesanTengah(
        ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Data tidak ditemukan' : 'Data tidak dapat dimuat',
        pesan: hilang
            ? 'Data kehamilan ini mungkin sudah dihapus.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        aksi: hilang
            ? OutlinedButton.icon(
                onPressed: _kembali,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke daftar'),
              )
            : FilledButton.icon(
                onPressed: _muat,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
      );
    } else {
      isi = _Detail(k: k);
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(
                data: k,
                sibuk: vm.sedangMenyimpan,
                onKembali: _kembali,
                onUbah: _ubah,
                onHapus: k == null ? null : () => _hapus(k),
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
// KEPALA: judul + aksi
// =============================================================================

class _Kepala extends StatelessWidget {
  final KehamilanModel? data;
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback onUbah;
  final VoidCallback? onHapus;

  const _Kepala({
    required this.data,
    required this.sibuk,
    required this.onKembali,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool bisaAksi = data != null && !sibuk;

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Kembali ke daftar',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Kehamilan', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Ringkasan kehamilan, perkiraan lahir, dan tautan ke data pasien.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final Widget tombol = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: bisaAksi ? onHapus : null,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Hapus'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: bisaAksi ? const BorderSide(color: AppColors.danger) : null,
          ),
        ),
        FilledButton.icon(
          onPressed: bisaAksi ? onUbah : null,
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Ubah'),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, ukuran) {
        if (ukuran.maxWidth < 700) {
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
// DETAIL
// =============================================================================

class _Detail extends StatelessWidget {
  final KehamilanModel k;

  const _Detail({required this.k});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, ukuran) {
        final Widget ringkasan = _KartuRingkasan(k: k);
        final Widget rincian = _KartuRincian(k: k);
        final Widget tautan = _KartuTautan(k: k);

        // Layar lebar: rincian di kiri (lebih lebar), tautan di kanan.
        if (ukuran.maxWidth >= 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ringkasan,
              const SizedBox(height: AppSpacing.s4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: rincian),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 2, child: tautan),
                ],
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ringkasan,
            const SizedBox(height: AppSpacing.s4),
            rincian,
            const SizedBox(height: AppSpacing.s4),
            tautan,
          ],
        );
      },
    );
  }
}

/// Bingkai kartu standar.
class _Kartu extends StatelessWidget {
  final String? judul;
  final Widget child;

  const _Kartu({this.judul, required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (judul != null) ...[
            Text(judul!, style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s4),
          ],
          child,
        ],
      ),
    );
  }
}

// ---- Ringkasan: nama, status, progres usia kehamilan ------------------------

class _KartuRingkasan extends StatelessWidget {
  final KehamilanModel k;

  const _KartuRingkasan({required this.k});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final _Status status = _statusDari(k);

    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: tema.colorScheme.primaryContainer,
                foregroundColor: tema.colorScheme.onPrimaryContainer,
                child: const Icon(Icons.pregnant_woman_outlined, size: 28),
              ),
              const SizedBox(width: AppSpacing.s4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _namaPasien(context, k),
                      style: tema.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text('Kehamilan ke-${k.kehamilanKe}', style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s2),
              _LencanaStatus(status: status),
            ],
          ),
          const SizedBox(height: AppSpacing.s6),
          _Progres(k: k, status: status),
        ],
      ),
    );
  }
}

/// Bilah progres 0-40 minggu + keterangan trimester.
class _Progres extends StatelessWidget {
  final KehamilanModel k;
  final _Status status;

  const _Progres({required this.k, required this.status});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Kehamilan sudah berakhir: tidak ada progres, tampilkan tanggalnya.
    if (status == _Status.selesai) {
      return Row(
        children: [
          Icon(Icons.check_circle_outline, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              'Kehamilan berakhir pada ${_tanggal(k.tanggalBerakhir)}.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
        ],
      );
    }

    final int hari = _hariSejakHpht(k);
    if (hari < 0) {
      return Text(
        'HPHT berada di masa depan. Periksa kembali tanggalnya.',
        style: tema.textTheme.bodyMedium?.copyWith(color: AppColors.danger),
      );
    }

    final int minggu = hari ~/ 7;
    final int sisaHari = hari % 7;
    final double nilai = (hari / 280).clamp(0.0, 1.0);

    String trimester = 'Trimester 1';
    if (minggu >= 28) {
      trimester = 'Trimester 3';
    } else if (minggu >= 13) {
      trimester = 'Trimester 2';
    }

    final Color warna = status == _Status.lewat ? AppColors.danger : tema.colorScheme.primary;

    return Semantics(
      container: true,
      label: 'Usia kehamilan $minggu minggu $sisaHari hari, $trimester',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$minggu minggu $sisaHari hari',
                  style: tema.textTheme.titleMedium,
                ),
              ),
              Text(trimester, style: tema.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          ClipRRect(
            borderRadius: AppRadius.smAll,
            child: LinearProgressIndicator(
              value: nilai,
              minHeight: 10,
              color: warna,
              backgroundColor: tema.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: AppSpacing.s1),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('HPHT', style: tema.textTheme.bodySmall),
              Text('HPL ${_tanggal(_hpl(k.hpht))}', style: tema.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

// ---- Rincian data -----------------------------------------------------------

class _KartuRincian extends StatelessWidget {
  final KehamilanModel k;

  const _KartuRincian({required this.k});

  @override
  Widget build(BuildContext context) {
    final bool selesai = k.tanggalBerakhir != null;

    return _Kartu(
      judul: 'Rincian kehamilan',
      child: Column(
        children: [
          _BarisInfo(
            ikon: Icons.event_outlined,
            label: 'HPHT',
            nilai: _tanggal(k.hpht),
          ),
          const Divider(),
          _BarisInfo(
            ikon: Icons.cake_outlined,
            label: 'Perkiraan lahir (HPL)',
            nilai: _tanggal(_hpl(k.hpht)),
          ),
          const Divider(),
          _BarisInfo(
            ikon: Icons.tag,
            label: 'Kehamilan ke-',
            nilai: '${k.kehamilanKe}',
          ),
          const Divider(),
          _BarisInfo(
            ikon: Icons.flag_outlined,
            label: 'Tanggal persalinan / berakhir',
            nilai: selesai ? _tanggal(k.tanggalBerakhir) : 'Belum ada (masih berjalan)',
          ),
        ],
      ),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;

  const _BarisInfo({required this.ikon, required this.label, required this.nilai});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s3),
          Expanded(flex: 2, child: Text(label, style: tema.textTheme.bodySmall)),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            flex: 3,
            child: Text(
              nilai,
              textAlign: TextAlign.end,
              style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Tautan ke data pasien --------------------------------------------------

class _KartuTautan extends StatelessWidget {
  final KehamilanModel k;

  const _KartuTautan({required this.k});

  @override
  Widget build(BuildContext context) {
    final String id = k.pasienId.toString();

    return _Kartu(
      judul: 'Data pasien terkait',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tautan(
            ikon: Icons.person_outline,
            label: 'Profil pasien',
            onTap: () => context.go(AppRoutes.toAdminPasienShow(id)),
          ),
          _Tautan(
            ikon: Icons.history,
            label: 'Riwayat pasien',
            onTap: () => context.go(AppRoutes.toAdminRiwayatPasien(pasienId: id)),
          ),
          _Tautan(
            ikon: Icons.report_problem_outlined,
            label: 'Alergi pasien',
            onTap: () => context.go(AppRoutes.toAdminAlergi(pasienId: id)),
          ),
          _Tautan(
            ikon: Icons.pregnant_woman_outlined,
            label: 'Kehamilan lain milik pasien ini',
            onTap: () => context.go(AppRoutes.toAdminKehamilan(pasienId: id)),
          ),
        ],
      ),
    );
  }
}

class _Tautan extends StatelessWidget {
  final IconData ikon;
  final String label;
  final VoidCallback onTap;

  const _Tautan({required this.ikon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(ikon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

// =============================================================================
// LENCANA STATUS (warna + ikon + teks)
// =============================================================================

class _LencanaStatus extends StatelessWidget {
  final _Status status;

  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    late final String label;
    late final IconData ikon;
    late final Color warna;

    switch (status) {
      case _Status.hamil:
        label = 'Sedang hamil';
        ikon = Icons.pregnant_woman_outlined;
        warna = AppColors.success;
      case _Status.segera:
        label = 'Segera lahir';
        ikon = Icons.hourglass_bottom_outlined;
        warna = AppColors.warning;
      case _Status.lewat:
        label = 'Lewat HPL';
        ikon = Icons.warning_amber_outlined;
        warna = AppColors.danger;
      case _Status.selesai:
        label = 'Berakhir';
        ikon = Icons.check_circle_outline;
        warna = AppColors.slate[500]!;
    }

    final Color teks = _warnaTeks(context, warna);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 4),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: warna.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: teks),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: teks),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: MEMUAT & ERROR
// =============================================================================

class _Kerangka extends StatelessWidget {
  const _Kerangka();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    Widget balok(double tinggi) {
      return Container(
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
      );
    }

    Widget kartu(List<Widget> isi) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.s6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: isi),
      );
    }

    return Semantics(
      label: 'Memuat detail kehamilan',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            kartu([balok(56), const SizedBox(height: AppSpacing.s6), balok(12)]),
            const SizedBox(height: AppSpacing.s4),
            kartu([
              balok(20),
              const SizedBox(height: AppSpacing.s4),
              balok(40),
              const SizedBox(height: AppSpacing.s3),
              balok(40),
              const SizedBox(height: AppSpacing.s3),
              balok(40),
            ]),
          ],
        ),
      ),
    );
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget aksi;

  const _PesanTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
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
                child: Icon(ikon, size: 32, color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s6),
              aksi,
            ],
          ),
        ),
      ),
    );
  }
}