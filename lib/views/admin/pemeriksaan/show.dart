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
//     PemeriksaanAdmin? detail;                   // hasil GET /admin/pemeriksaan/{id}
//     Future<void> muatDetail(String id);        // isi `detail` lewat jalankan()
//   }
//
// Dari BaseViewModel dipakai: sedangMemuat, adaError, error, pesanError.
// (error.tidakDitemukan = 404 -> tampil "Data tidak ditemukan")
//
// detail berisi PemeriksaanAdmin (services/admin/pemeriksaan_service.dart):
//   .pemeriksaan  = PemeriksaanModel murni (kolom tabel `pemeriksaan`)
//   .pasienId, .namaPasien, .namaBidan, .tanggalKunjungan, .noAntrian = hasil JOIN API
//
// Seluruh pembacaan data ada di SATU fungsi: _Data.dari().
//
// Peran Admin = pengawasan (read-only): halaman ini tidak punya tombol ubah / hapus.

// =============================================================================
// HALAMAN (dipanggil app_router.dart: AdminPemeriksaanShow(id: ...))
// =============================================================================

class AdminPemeriksaanShow extends StatelessWidget {
  final String id;

  const AdminPemeriksaanShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PemeriksaanViewModel>(
      create: (_) => PemeriksaanViewModel(),
      child: _Halaman(id: id),
    );
  }
}

class _Halaman extends StatefulWidget {
  final String id;

  const _Halaman({required this.id});

  @override
  State<_Halaman> createState() => _HalamanState();
}

class _HalamanState extends State<_Halaman> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _muat());
  }

  @override
  void didUpdateWidget(covariant _Halaman lama) {
    super.didUpdateWidget(lama);
    if (lama.id != widget.id) {
      _muat();
    }
  }

  Future<void> _muat() async {
    final vm = context.read<PemeriksaanViewModel>();
    await vm.muatDetail(widget.id);

    if (!mounted) {
      return;
    }
    // Data lama masih tampil tetapi muat ulang gagal -> beri tahu lewat toast.
    if (vm.adaError && vm.detail != null) {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal memuat data.');
    }
  }

  void _kembali() => context.go(AppRoutes.adminPemeriksaan);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PemeriksaanViewModel>();
    final PemeriksaanAdmin? model = vm.detail;
    final _Data? data = model == null ? null : _Data.dari(model);

    final Widget isi;
    if (vm.sedangMemuat && data == null) {
      isi = const _Skeleton();
    } else if (data == null && vm.error?.tidakDitemukan == true) {
      isi = _KeadaanTengah(
        ikon: Icons.search_off,
        judul: 'Data pemeriksaan tidak ditemukan',
        pesan: 'Data mungkin sudah tidak tersedia atau alamatnya keliru.',
        label: 'Kembali ke Daftar',
        onTekan: _kembali,
      );
    } else if (data == null && vm.adaError) {
      isi = _KeadaanTengah(
        ikon: Icons.error_outline,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba Lagi',
        onTekan: _muat,
        warna: AppColors.danger,
      );
    } else if (data == null) {
      isi = const _Skeleton();
    } else {
      isi = _Isi(data: data);
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BarAtas(
                data: data,
                sibuk: vm.sibuk,
                onKembali: _kembali,
                onMuatUlang: _muat,
              ),
              const SizedBox(height: AppSpacing.s6),
              if (vm.sedangMemuat && data != null)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.s4),
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              isi,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// DATA (satu-satunya tempat yang membaca PemeriksaanModel)
// =============================================================================

enum _TingkatTd { normal, tinggi, rendah }

class _Data {
  final String id;
  final String kunjunganId;
  final String pasienId;
  final String pasien;
  final String pemeriksa;
  final String noAntrian;
  final DateTime? tanggal;
  final DateTime? kontrol;
  final int? sistolik;
  final int? diastolik;
  final double? beratBadan;
  final double? tinggiBadan;
  final String keluhan;
  final String riwayat;
  final String diagnosa;

  const _Data({
    required this.id,
    required this.kunjunganId,
    required this.pasienId,
    required this.pasien,
    required this.pemeriksa,
    required this.noAntrian,
    required this.tanggal,
    required this.kontrol,
    required this.sistolik,
    required this.diastolik,
    required this.beratBadan,
    required this.tinggiBadan,
    required this.keluhan,
    required this.riwayat,
    required this.diagnosa,
  });

  factory _Data.dari(PemeriksaanAdmin a) {
    final PemeriksaanModel m = a.pemeriksaan;
    final String nama = _teks(a.namaPasien);
    return _Data(
      id: m.id.toString(),
      kunjunganId: m.kunjunganId.toString(),
      pasienId: _teks(a.pasienId),
      pasien: nama.isEmpty ? 'Kunjungan #${m.kunjunganId}' : nama,
      pemeriksa: _teks(a.namaBidan),
      noAntrian: _teks(a.noAntrian),
      tanggal: _waktu(a.tanggalKunjungan),
      kontrol: _waktu(m.kontrolBerikutnya),
      sistolik: _angka(m.tekananSistolik)?.round(),
      diastolik: _angka(m.tekananDiastolik)?.round(),
      beratBadan: _angka(m.beratBadanKg),
      tinggiBadan: _angka(m.tinggiBadanCm),
      keluhan: _teks(m.keluhanUtama),
      riwayat: _teks(m.riwayatSakit),
      diagnosa: _teks(m.diagnosa),
    );
  }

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

  /// Indeks massa tubuh = kg / (m x m). Null bila data belum lengkap.
  double? get imt {
    if (beratBadan == null || tinggiBadan == null || tinggiBadan! <= 0) {
      return null;
    }
    final double meter = tinggiBadan! / 100;
    return beratBadan! / (meter * meter);
  }
}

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
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
}

// =============================================================================
// BAR ATAS: kembali, judul, aksi
// =============================================================================

class _BarAtas extends StatelessWidget {
  final _Data? data;
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback onMuatUlang;

  const _BarAtas({
    required this.data,
    required this.sibuk,
    required this.onKembali,
    required this.onMuatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar pemeriksaan',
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
                child: Text('Detail Pemeriksaan',
                    style: tema.textTheme.headlineSmall),
              ),
              Text(
                'Rekam pemeriksaan pasien (hanya dapat dilihat oleh Admin).',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    final List<Widget> aksi = [
      OutlinedButton.icon(
        onPressed: sibuk ? null : onMuatUlang,
        icon: const Icon(Icons.refresh, size: 20),
        label: const Text('Muat Ulang'),
      ),
      if (data != null)
        OutlinedButton.icon(
          onPressed: () => context
              .go(AppRoutes.toAdminKunjunganShow(data!.kunjunganId)),
          icon: const Icon(Icons.event_note_outlined, size: 20),
          label: const Text('Lihat Kunjungan'),
        ),
      if (data != null && data!.pasienId.isNotEmpty)
        OutlinedButton.icon(
          onPressed: () => context
              .go(AppRoutes.toAdminRiwayatPasien(pasienId: data!.pasienId)),
          icon: const Icon(Icons.history, size: 20),
          label: const Text('Riwayat Pasien'),
        ),
    ];

    return LayoutBuilder(
      builder: (context, k) {
        final Widget tombol = Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s2,
          children: aksi,
        );

        if (k.maxWidth < Breakpoints.lg) {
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
            Flexible(child: tombol),
          ],
        );
      },
    );
  }
}

// =============================================================================
// ISI: header ringkasan, tanda vital, informasi klinis
// =============================================================================

class _Isi extends StatelessWidget {
  final _Data data;

  const _Isi({required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuRingkasan(data: data),
        const SizedBox(height: AppSpacing.s6),
        _BarisVital(data: data),
        const SizedBox(height: AppSpacing.s6),
        _GridKlinis(data: data),
      ],
    );
  }
}

// ---- Header ringkasan (100% lebar) -------------------------------------------

class _KartuRingkasan extends StatelessWidget {
  final _Data data;

  const _KartuRingkasan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String inisial =
        data.pasien.isEmpty ? '?' : data.pasien.characters.first.toUpperCase();

    final Widget profil = Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: tema.colorScheme.primaryContainer,
          foregroundColor: tema.colorScheme.onPrimaryContainer,
          child: Text(
            inisial,
            style: tema.textTheme.titleLarge
                ?.copyWith(color: tema.colorScheme.onPrimaryContainer),
          ),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data.pasien, style: tema.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(
                data.noAntrian.isEmpty
                    ? 'Kunjungan #${data.kunjunganId}'
                    : 'Kunjungan #${data.kunjunganId}, antrian ${data.noAntrian}',
                style: tema.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );

    final Widget status = _BadgeStatus(lengkap: data.lengkap);

    final List<Widget> meta = [
      _Meta(ikon: Icons.calendar_today_outlined, label: 'Tanggal kunjungan',
          nilai: _tanggal(data.tanggal)),
      _Meta(ikon: Icons.person_outline, label: 'Diperiksa oleh',
          nilai: data.pemeriksa.isEmpty ? '-' : data.pemeriksa),
      _Meta(ikon: Icons.tag, label: 'ID pemeriksaan', nilai: '#${data.id}'),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s5),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: LayoutBuilder(
        builder: (context, k) {
          final bool lebar = k.maxWidth >= Breakpoints.md;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (lebar)
                Row(
                  children: [Expanded(child: profil), status],
                )
              else ...[
                profil,
                const SizedBox(height: AppSpacing.s3),
                Align(alignment: Alignment.centerLeft, child: status),
              ],
              const SizedBox(height: AppSpacing.s4),
              const Divider(),
              const SizedBox(height: AppSpacing.s4),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s4,
                children: meta,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;

  const _Meta({required this.ikon, required this.label, required this.nilai});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s2),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: tema.textTheme.bodySmall),
            Text(nilai, style: tema.textTheme.titleSmall),
          ],
        ),
      ],
    );
  }
}

// ---- Kartu tanda vital (pola KPI: ikon kiri, pastel) -------------------------

class _BarisVital extends StatelessWidget {
  final _Data data;

  const _BarisVital({required this.data});

  @override
  Widget build(BuildContext context) {
    final double? imt = data.imt;

    final List<_KartuVital> kartu = [
      _KartuVital(
        label: 'Tekanan Darah',
        nilai: data.adaTd ? '${data.teksTd} mmHg' : '-',
        tambahan: _lencanaTd(data.tingkatTd),
        ikon: Icons.favorite_border,
        warna: AppColors.pink[600]!,
        pastel: AppColors.pink[100]!,
      ),
      _KartuVital(
        label: 'Berat Badan',
        nilai: data.beratBadan == null ? '-' : '${_fmtAngka(data.beratBadan!)} kg',
        ikon: Icons.monitor_weight_outlined,
        warna: const Color(0xFF0284C7),
        pastel: const Color(0xFFE0F2FE),
      ),
      _KartuVital(
        label: 'Tinggi Badan',
        nilai: data.tinggiBadan == null ? '-' : '${_fmtAngka(data.tinggiBadan!)} cm',
        ikon: Icons.height,
        warna: const Color(0xFF059669),
        pastel: const Color(0xFFD1FAE5),
      ),
      _KartuVital(
        label: 'IMT (perkiraan)',
        nilai: imt == null ? '-' : _fmtAngka(double.parse(imt.toStringAsFixed(1))),
        ikon: Icons.calculate_outlined,
        warna: const Color(0xFFD97706),
        pastel: const Color(0xFFFEF3C7),
      ),
    ];

    return LayoutBuilder(
      builder: (context, k) {
        final int kolom = k.maxWidth >= 720 ? 4 : 2;
        final double lebar = (k.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom;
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

  Widget? _lencanaTd(_TingkatTd? t) {
    if (t == _TingkatTd.tinggi) {
      return const _Badge(
          label: 'Tinggi', warna: AppColors.danger, ikon: Icons.arrow_upward);
    }
    if (t == _TingkatTd.rendah) {
      return const _Badge(
          label: 'Rendah', warna: AppColors.warning, ikon: Icons.arrow_downward);
    }
    if (t == _TingkatTd.normal) {
      return const _Badge(
          label: 'Normal', warna: AppColors.success, ikon: Icons.check);
    }
    return null;
  }
}

class _KartuVital extends StatelessWidget {
  final String label;
  final String nilai;
  final Widget? tambahan;
  final IconData ikon;
  final Color warna;
  final Color pastel;

  const _KartuVital({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
    required this.pastel,
    this.tambahan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;

    return Container(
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
            child: ExcludeSemantics(child: Icon(ikon, color: warna)),
          ),
          const SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tema.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  nilai,
                  style: tema.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (tambahan != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s1),
                    child: tambahan,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Informasi klinis: 2 kolom sejajar (1 kolom di layar sempit) -------------

class _GridKlinis extends StatelessWidget {
  final _Data data;

  const _GridKlinis({required this.data});

  @override
  Widget build(BuildContext context) {
    final Widget kiri = _Bagian(
      judul: 'Keluhan dan Riwayat',
      ikon: Icons.notes_outlined,
      isi: [
        _Bidang(label: 'Keluhan utama', nilai: data.keluhan),
        _Bidang(label: 'Riwayat sakit', nilai: data.riwayat),
      ],
    );

    final Widget kanan = _Bagian(
      judul: 'Diagnosa dan Tindak Lanjut',
      ikon: Icons.fact_check_outlined,
      isi: [
        _Bidang(label: 'Diagnosa', nilai: data.diagnosa),
        _Bidang(
          label: 'Kontrol berikutnya',
          nilai: data.kontrol == null ? '' : _tanggal(data.kontrol),
          kosong: 'Tidak ada jadwal kontrol',
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth < Breakpoints.md) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [kiri, const SizedBox(height: AppSpacing.s4), kanan],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: kiri),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: kanan),
            ],
          ),
        );
      },
    );
  }
}

class _Bagian extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final List<Widget> isi;

  const _Bagian({required this.judul, required this.ikon, required this.isi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s5),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 20, color: tema.colorScheme.primary),
              const SizedBox(width: AppSpacing.s2),
              Semantics(
                header: true,
                child: Text(judul, style: tema.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          const Divider(),
          for (final b in isi) ...[
            const SizedBox(height: AppSpacing.s4),
            b,
          ],
        ],
      ),
    );
  }
}

class _Bidang extends StatelessWidget {
  final String label;
  final String nilai;
  final String kosong;

  const _Bidang({
    required this.label,
    required this.nilai,
    this.kosong = 'Belum diisi',
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool ada = nilai.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: tema.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.s1),
        // Teks klinis dapat disalin (SelectableText).
        ada
            ? SelectableText(nilai, style: tema.textTheme.bodyLarge)
            : Text(
                kosong,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
      ],
    );
  }
}

// =============================================================================
// BADGE
// =============================================================================

class _BadgeStatus extends StatelessWidget {
  final bool lengkap;

  const _BadgeStatus({required this.lengkap});

  @override
  Widget build(BuildContext context) {
    return lengkap
        ? const _Badge(
            label: 'Lengkap',
            warna: AppColors.success,
            ikon: Icons.check_circle_outline)
        : const _Badge(
            label: 'Belum lengkap',
            warna: AppColors.warning,
            ikon: Icons.schedule);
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
                fontSize: 12, fontWeight: FontWeight.w600, color: teks),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KEADAAN: ERROR / TIDAK DITEMUKAN, DAN MEMUAT (SKELETON)
// =============================================================================

class _KeadaanTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String label;
  final VoidCallback onTekan;
  final Color? warna;

  const _KeadaanTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.label,
    required this.onTekan,
    this.warna,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color w = warna ?? tema.colorScheme.onSurfaceVariant;

    return Semantics(
      liveRegion: true,
      child: Container(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: w.withValues(alpha: 0.12),
                child: Icon(ikon, size: 32, color: w),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul,
                  textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              FilledButton(onPressed: onTekan, child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka pemuatan: meniru susunan halaman (ringkasan, 4 kartu, 2 bagian).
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
    // Hormati pengaturan "kurangi animasi".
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

  Widget _kotak(double tinggi) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Container(
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.xlAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat detail pemeriksaan',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: LayoutBuilder(
            builder: (context, k) {
              final bool lebar = k.maxWidth >= Breakpoints.md;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _kotak(120),
                  const SizedBox(height: AppSpacing.s6),
                  Row(
                    children: [
                      Expanded(child: _kotak(84)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(child: _kotak(84)),
                      if (lebar) ...[
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: _kotak(84)),
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: _kotak(84)),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s6),
                  if (lebar)
                    Row(
                      children: [
                        Expanded(child: _kotak(200)),
                        const SizedBox(width: AppSpacing.s4),
                        Expanded(child: _kotak(200)),
                      ],
                    )
                  else
                    _kotak(200),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}