import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../app_theme.dart';
import '../../../../routes/app_routes.dart';
import '../../../../view_models/staf/antrian_view_model.dart';

/// Layar Antrian / monitor ruang tunggu (peran Staf)  ->  GET /api/staf/antrian/layar
///
/// Halaman ini berdiri di LUAR ShellRoute (lihat app_router.dart), jadi
/// membuat Scaffold sendiri tanpa sidebar. Dirancang untuk dilihat dari jauh
/// (TV / monitor): angka sangat besar, kontras tinggi, tanpa scroll di layar
/// lebar, dan diperbarui otomatis.
///
/// -----------------------------------------------------------------------------
/// KONTRAK VIEW MODEL (view_models/staf/antrian_view_model.dart)
/// -----------------------------------------------------------------------------
/// AntrianItem sama dengan yang dipakai halaman Antrian (index.dart):
///   id, noAntrian, namaPasien, status (menunggu|dipanggil|diperiksa|selesai|batal),
///   waktuDipanggil, waktuSelesai.
///
/// Anggota TAMBAHAN yang dibutuhkan halaman ini pada AntrianViewModel
/// (data layar tidak berhalaman & tidak terpengaruh filter halaman Antrian):
///
///   List<AntrianItem> daftarLayar;     // semua kunjungan HARI INI, urutan bebas
///   DateTime? terakhirDiperbarui;      // null = belum pernah berhasil dimuat
///   Future<void> muatLayar();          // GET /staf/antrian/layar -> isi kedua field di atas
///
/// Dari BaseViewModel dipakai: sedangMemuat, adaError, pesanError.
/// Pengelompokan (dipanggil / diperiksa / menunggu / selesai) dilakukan di view,
/// jadi VM cukup menyerahkan daftar apa adanya.
///
/// Privasi: nama pasien DISAMARKAN di monitor umum (mis. "Sa** Wu******").
/// Ubah [_samarkanNamaPasien] bila klinik ingin menampilkan nama lengkap.
class StafAntrianLayarIndex extends StatelessWidget {
  const StafAntrianLayarIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AntrianViewModel>(
      create: (_) => AntrianViewModel()..muatLayar(),
      child: const _IsiLayar(),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Layar harus terasa "langsung": muat ulang tiap 10 detik.
const Duration _jedaMuatOtomatis = Duration(seconds: 10);

/// Nama pasien tampil di monitor ruang tunggu yang dilihat banyak orang.
const bool _samarkanNamaPasien = true;

/// Batas nomor menunggu yang ditampilkan (sisanya diringkas "+N lainnya").
const int _maksNomorMenunggu = 12;

/// Lebar minimum untuk tata letak dua kolom (TV / tablet landscape).
const double _lebarDuaKolom = 900;

const List<String> _namaHari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');

String _tanggalPanjang(DateTime d) =>
    '${_namaHari[d.weekday - 1]}, ${d.day} ${_namaBulan[d.month - 1]} ${d.year}';

String _jam(DateTime d) => '${_dua(d.hour)}:${_dua(d.minute)}';

String _jamDetik(DateTime d) => '${_dua(d.hour)}:${_dua(d.minute)}:${_dua(d.second)}';

/// "Sari Wulandari" -> "Sa** Wu*******"
String _tampilNama(String nama) {
  final String bersih = nama.trim();
  if (bersih.isEmpty) {
    return '-';
  }
  if (!_samarkanNamaPasien) {
    return bersih;
  }
  final List<String> kata =
      bersih.split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
  return kata.map((k) {
    if (k.length <= 2) {
      return k;
    }
    return '${k.substring(0, 2)}${'*' * (k.length - 2)}';
  }).join(' ');
}

/// Warna teks yang lebih gelap dari warna dasar (kontras di atas latar pucat).
Color _gelap(Color warna) {
  return HSLColor.fromColor(warna).withLightness(0.26).toColor();
}

// Pastel KPI sesuai CRUD_DESIGN.md.
const Color _skyLatar = Color(0xFFE0F2FE);
const Color _skyIkon = Color(0xFF0284C7);
const Color _emeraldLatar = Color(0xFFD1FAE5);
const Color _emeraldIkon = Color(0xFF059669);
const Color _amberLatar = Color(0xFFFEF3C7);
const Color _amberIkon = Color(0xFFD97706);

// =============================================================================
// PENGELOMPOKAN DATA
// =============================================================================

/// Mengelompokkan daftar kunjungan hari ini menjadi bagian-bagian layar.
class _DataLayar {
  final List<AntrianItem> dipanggil; // terbaru dipanggil = urutan pertama
  final List<AntrianItem> diperiksa;
  final List<AntrianItem> menunggu; // nomor terkecil = urutan pertama
  final int selesai;

  const _DataLayar({
    required this.dipanggil,
    required this.diperiksa,
    required this.menunggu,
    required this.selesai,
  });

  AntrianItem? get utama => dipanggil.isEmpty ? null : dipanggil.first;
  List<AntrianItem> get dipanggilLain =>
      dipanggil.length <= 1 ? const [] : dipanggil.sublist(1);

  factory _DataLayar.dari(List<AntrianItem> semua) {
    final List<AntrianItem> dipanggil = [];
    final List<AntrianItem> diperiksa = [];
    final List<AntrianItem> menunggu = [];
    int selesai = 0;

    for (final item in semua) {
      switch (item.status) {
        case 'dipanggil':
          dipanggil.add(item);
        case 'diperiksa':
          diperiksa.add(item);
        case 'menunggu':
          menunggu.add(item);
        case 'selesai':
          selesai++;
      }
    }

    dipanggil.sort((a, b) {
      final DateTime? wa = a.waktuDipanggil;
      final DateTime? wb = b.waktuDipanggil;
      if (wa == null && wb == null) {
        return a.noAntrian.compareTo(b.noAntrian);
      }
      if (wa == null) {
        return 1;
      }
      if (wb == null) {
        return -1;
      }
      return wb.compareTo(wa);
    });
    diperiksa.sort((a, b) => a.noAntrian.compareTo(b.noAntrian));
    menunggu.sort((a, b) => a.noAntrian.compareTo(b.noAntrian));

    return _DataLayar(
      dipanggil: dipanggil,
      diperiksa: diperiksa,
      menunggu: menunggu,
      selesai: selesai,
    );
  }
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiLayar extends StatefulWidget {
  const _IsiLayar();

  @override
  State<_IsiLayar> createState() => _IsiLayarState();
}

class _IsiLayarState extends State<_IsiLayar> {
  Timer? _muatOtomatis;

  @override
  void initState() {
    super.initState();

    // Layar penuh tanpa bilah sistem (Android / iOS). Diabaikan di platform lain.
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));

    // Muat ulang berkala; lewati bila permintaan sebelumnya belum selesai.
    _muatOtomatis = Timer.periodic(_jedaMuatOtomatis, (_) {
      if (!mounted) {
        return;
      }
      final AntrianViewModel vm = context.read<AntrianViewModel>();
      if (!vm.sedangMemuat) {
        vm.muatLayar();
      }
    });
  }

  @override
  void dispose() {
    _muatOtomatis?.cancel();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _keluar() => context.go(AppRoutes.stafAntrian);

  @override
  Widget build(BuildContext context) {
    final AntrianViewModel vm = context.watch<AntrianViewModel>();
    final _DataLayar data = _DataLayar.dari(vm.daftarLayar);

    final bool belumPernahMuat = vm.terakhirDiperbarui == null;
    final bool gagalAwal = belumPernahMuat && vm.adaError;
    final bool memuatAwal = belumPernahMuat && !vm.adaError;

    Widget isi;
    if (memuatAwal) {
      isi = const _SkeletonLayar();
    } else if (gagalAwal) {
      isi = _Keadaan(
        ikon: Icons.cloud_off_outlined,
        judul: 'Layar antrian gagal dimuat',
        pesan: '${vm.pesanError ?? 'Terjadi kesalahan.'} Mencoba lagi otomatis.',
        tombol: FilledButton.icon(
          onPressed: () => vm.muatLayar(),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Coba Lagi'),
        ),
      );
    } else {
      isi = _KontenLayar(data: data, gagalMemperbarui: vm.adaError);
    }

    // Esc = kembali ke halaman Antrian (praktis di komputer / monitor).
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _keluar,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(context.pagePadding),
              child: Column(
                children: [
                  _Kepala(saatKeluar: _keluar),
                  const SizedBox(height: AppSpacing.s4),
                  Expanded(child: isi),
                  const SizedBox(height: AppSpacing.s3),
                  _Kaki(
                    terakhir: vm.terakhirDiperbarui,
                    terputus: vm.adaError,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KEPALA: identitas klinik + tanggal & jam
// =============================================================================

class _Kepala extends StatelessWidget {
  final VoidCallback saatKeluar;

  const _Kepala({required this.saatKeluar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke halaman Antrian (Esc)',
          onPressed: saatKeluar,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: AppSpacing.s3),
        CircleAvatar(
          radius: 24,
          backgroundColor: tema.colorScheme.primaryContainer,
          foregroundColor: tema.colorScheme.onPrimaryContainer,
          child: const Icon(Icons.favorite_outline, size: 26),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Praktik Bidan Rom',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.headlineSmall,
                ),
              ),
              Text(
                'Antrian Pasien',
                style: tema.textTheme.bodyLarge?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        const _JamDinding(),
      ],
    );
  }
}

/// Jam & tanggal yang berdetak sendiri (hanya widget ini yang dibangun ulang).
class _JamDinding extends StatefulWidget {
  const _JamDinding();

  @override
  State<_JamDinding> createState() => _JamDindingState();
}

class _JamDindingState extends State<_JamDinding> {
  late DateTime _sekarang = DateTime.now();
  Timer? _detak;

  @override
  void initState() {
    super.initState();
    _detak = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _sekarang = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _detak?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Jam berdetak tiap detik: tidak dibacakan pembaca layar (excludeSemantics).
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            _jamDetik(_sekarang),
            style: tema.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (!context.isMobile)
            Text(
              _tanggalPanjang(_sekarang),
              style: tema.textTheme.bodyLarge?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// KAKI: status pembaruan
// =============================================================================

class _Kaki extends StatelessWidget {
  final DateTime? terakhir;
  final bool terputus;

  const _Kaki({required this.terakhir, required this.terputus});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Status dibedakan oleh ikon + teks, bukan hanya warna.
    final IconData ikon = terputus ? Icons.cloud_off_outlined : Icons.sync;
    final Color warna =
        terputus ? _gelap(AppColors.danger) : tema.colorScheme.onSurfaceVariant;
    final String teks = terputus
        ? 'Koneksi terputus. Menampilkan data terakhir'
            '${terakhir == null ? '' : ' pukul ${_jam(terakhir!)}'}. Mencoba lagi otomatis.'
        : 'Diperbarui ${terakhir == null ? '-' : _jamDetik(terakhir!)}'
            ' · otomatis tiap ${_jedaMuatOtomatis.inSeconds} detik';

    return Row(
      children: [
        Icon(ikon, size: 18, color: warna),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Text(
            teks,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodyMedium?.copyWith(color: warna),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// KONTEN: tata letak dua kolom (lebar) atau satu kolom (sempit)
// =============================================================================

class _KontenLayar extends StatelessWidget {
  final _DataLayar data;
  final bool gagalMemperbarui;

  const _KontenLayar({required this.data, required this.gagalMemperbarui});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool duaKolom =
            constraints.maxWidth >= _lebarDuaKolom && constraints.maxHeight >= 480;

        // Layar lebar: tanpa scroll, semua informasi terlihat sekaligus.
        if (duaKolom) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _HeroDipanggil(data: data)),
                    if (data.dipanggilLain.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s4),
                      _DipanggilLain(daftar: data.dipanggilLain),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _KartuDiperiksa(daftar: data.diperiksa),
                    const SizedBox(height: AppSpacing.s4),
                    Expanded(child: _KartuMenunggu(daftar: data.menunggu, mengisi: true)),
                    const SizedBox(height: AppSpacing.s4),
                    _BarisKpi(data: data),
                  ],
                ),
              ),
            ],
          );
        }

        // Layar sempit / potret: satu kolom yang bisa di-scroll.
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 300, child: _HeroDipanggil(data: data)),
              if (data.dipanggilLain.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s4),
                _DipanggilLain(daftar: data.dipanggilLain),
              ],
              const SizedBox(height: AppSpacing.s4),
              _KartuDiperiksa(daftar: data.diperiksa),
              const SizedBox(height: AppSpacing.s4),
              _KartuMenunggu(daftar: data.menunggu, mengisi: false),
              const SizedBox(height: AppSpacing.s4),
              _BarisKpi(data: data),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// HERO: nomor yang sedang dipanggil
// =============================================================================

class _HeroDipanggil extends StatefulWidget {
  final _DataLayar data;

  const _HeroDipanggil({required this.data});

  @override
  State<_HeroDipanggil> createState() => _HeroDipanggilState();
}

class _HeroDipanggilState extends State<_HeroDipanggil>
    with SingleTickerProviderStateMixin {
  // value: 1 = keadaan diam (tanpa cahaya). forward(from: 0) = denyut panggilan baru.
  late final AnimationController _denyut = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: 1,
  );

  @override
  void didUpdateWidget(covariant _HeroDipanggil oldWidget) {
    super.didUpdateWidget(oldWidget);

    final AntrianItem? lama = oldWidget.data.utama;
    final AntrianItem? baru = widget.data.utama;

    // Nomor baru dipanggil -> denyut sekali untuk menarik perhatian.
    // Hormati pengaturan "kurangi gerakan" milik pengguna.
    if (baru != null && (lama == null || lama.id != baru.id)) {
      if (!MediaQuery.disableAnimationsOf(context)) {
        _denyut.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _denyut.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AntrianItem? item = widget.data.utama;
    if (item == null) {
      return _HeroKosong(adaMenunggu: widget.data.menunggu.isNotEmpty);
    }

    final skema = Theme.of(context).colorScheme;
    final String nama = _tampilNama(item.namaPasien);

    // liveRegion: pembaca layar langsung membacakan saat nomor berganti.
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: 'Nomor antrian ${item.noAntrian}, $nama, silakan menuju ruang pemeriksaan',
      child: AnimatedBuilder(
        animation: _denyut,
        builder: (context, child) {
          final double t = _denyut.value;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.s6),
            decoration: BoxDecoration(
              color: skema.primary,
              borderRadius: AppRadius.xxlAll,
              boxShadow: [
                BoxShadow(
                  color: skema.primary.withValues(alpha: 0.45 * (1 - t)),
                  blurRadius: 4 + 28 * t,
                  spreadRadius: 18 * t,
                ),
              ],
            ),
            child: child,
          );
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.campaign_outlined, color: skema.onPrimary, size: 32),
                const SizedBox(width: AppSpacing.s2),
                Flexible(
                  child: Text(
                    'SEDANG DIPANGGIL',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                      color: skema.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${item.noAntrian}',
                  style: TextStyle(
                    fontSize: 220,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: skema.onPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Text(
              nama,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w600,
                color: skema.onPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            Text(
              'Silakan menuju ruang pemeriksaan'
              '${item.waktuDipanggil == null ? '' : ' · dipanggil ${_jam(item.waktuDipanggil!)}'}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                color: skema.onPrimary.withValues(alpha: 0.92),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hero saat belum ada nomor yang dipanggil.
class _HeroKosong extends StatelessWidget {
  final bool adaMenunggu;

  const _HeroKosong({required this.adaMenunggu});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xxlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: _Keadaan(
        ikon: adaMenunggu ? Icons.hourglass_top_rounded : Icons.event_available_outlined,
        judul: adaMenunggu ? 'Belum ada pasien yang dipanggil' : 'Belum ada antrian hari ini',
        pesan: adaMenunggu
            ? 'Mohon menunggu, nomor Anda akan segera dipanggil.'
            : 'Antrian terbentuk otomatis saat kunjungan pasien didaftarkan.',
        besar: true,
      ),
    );
  }
}

/// Bila lebih dari satu nomor berstatus "dipanggil" (mis. dua bidan bekerja).
class _DipanggilLain extends StatelessWidget {
  final List<AntrianItem> daftar;

  const _DipanggilLain({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Wrap(
      spacing: AppSpacing.s3,
      runSpacing: AppSpacing.s3,
      children: [
        for (final item in daftar)
          Semantics(
            container: true,
            excludeSemantics: true,
            label: 'Nomor ${item.noAntrian} juga dipanggil, ${_tampilNama(item.namaPasien)}',
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s3),
              decoration: BoxDecoration(
                color: tema.colorScheme.primaryContainer,
                borderRadius: AppRadius.xlAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.campaign_outlined,
                      color: tema.colorScheme.onPrimaryContainer),
                  const SizedBox(width: AppSpacing.s2),
                  Text(
                    '${item.noAntrian}',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: tema.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Text(
                    _tampilNama(item.namaPasien),
                    style: tema.textTheme.titleMedium?.copyWith(
                      color: tema.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// KARTU SAMPING: sedang diperiksa & menunggu
// =============================================================================

/// Pembungkus kartu bagian: judul + ikon di atas, isi di bawah.
class _KartuBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String? keterangan; // teks kecil di kanan judul
  final Widget isi;
  final bool mengisi; // true: isi memenuhi sisa tinggi & bisa di-scroll

  const _KartuBagian({
    required this.ikon,
    required this.judul,
    required this.isi,
    this.keterangan,
    this.mengisi = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        mainAxisSize: mengisi ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(ikon, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.s2),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(judul, style: tema.textTheme.titleMedium),
                ),
              ),
              if (keterangan != null)
                Text(keterangan!, style: tema.textTheme.bodyMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.s3),
          if (mengisi)
            Expanded(child: SingleChildScrollView(child: isi))
          else
            isi,
        ],
      ),
    );
  }
}

class _KartuDiperiksa extends StatelessWidget {
  final List<AntrianItem> daftar;

  const _KartuDiperiksa({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return _KartuBagian(
      ikon: Icons.medical_services_outlined,
      judul: 'Sedang Diperiksa',
      keterangan: daftar.isEmpty ? null : '${daftar.length} pasien',
      isi: daftar.isEmpty
          ? Text(
              'Tidak ada pasien yang sedang diperiksa.',
              style: tema.textTheme.bodyLarge?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            )
          : Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                for (final item in daftar) _TileNomor(nomor: item.noAntrian),
              ],
            ),
    );
  }
}

class _KartuMenunggu extends StatelessWidget {
  final List<AntrianItem> daftar;
  final bool mengisi;

  const _KartuMenunggu({required this.daftar, required this.mengisi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (daftar.isEmpty) {
      isi = Text(
        'Tidak ada pasien yang menunggu.',
        style: tema.textTheme.bodyLarge?.copyWith(
          color: tema.colorScheme.onSurfaceVariant,
        ),
      );
    } else {
      final AntrianItem berikutnya = daftar.first;
      final List<AntrianItem> sisa = daftar.skip(1).toList();
      final List<AntrianItem> tampil = sisa.take(_maksNomorMenunggu).toList();
      final int tersembunyi = sisa.length - tampil.length;

      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Nomor berikutnya: diberi label teks + penanda, bukan hanya posisi.
          Semantics(
            container: true,
            excludeSemantics: true,
            label: 'Berikutnya nomor ${berikutnya.noAntrian}, ${_tampilNama(berikutnya.namaPasien)}',
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.s3),
              decoration: BoxDecoration(
                color: _amberLatar,
                borderRadius: AppRadius.lgAll,
              ),
              child: Row(
                children: [
                  _TileNomor(nomor: berikutnya.noAntrian, besar: true),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BERIKUTNYA',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: _gelap(AppColors.warning),
                          ),
                        ),
                        Text(
                          _tampilNama(berikutnya.namaPasien),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleMedium?.copyWith(
                            color: _gelap(AppColors.warning),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (tampil.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                for (final item in tampil) _TileNomor(nomor: item.noAntrian),
                if (tersembunyi > 0)
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
                    alignment: Alignment.center,
                    child: Text('+$tersembunyi lainnya', style: tema.textTheme.titleSmall),
                  ),
              ],
            ),
          ],
        ],
      );
    }

    return _KartuBagian(
      ikon: Icons.hourglass_top_rounded,
      judul: 'Antrian Berikutnya',
      keterangan: daftar.isEmpty ? null : '${daftar.length} menunggu',
      mengisi: mengisi,
      isi: isi,
    );
  }
}

/// Kotak nomor antrian (angka tebal di atas latar pastel).
class _TileNomor extends StatelessWidget {
  final int nomor;
  final bool besar;

  const _TileNomor({required this.nomor, this.besar = false});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final double sisi = besar ? 64 : 48;

    return Semantics(
      label: 'Nomor $nomor',
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minWidth: sisi),
        height: sisi,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: skema.primaryContainer,
          borderRadius: AppRadius.lgAll,
        ),
        child: Text(
          '$nomor',
          style: TextStyle(
            fontSize: besar ? 30 : 22,
            fontWeight: FontWeight.w800,
            color: skema.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KPI RINGKAS (mengikuti pola kartu KPI di CRUD_DESIGN.md)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final _DataLayar data;

  const _BarisKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Kpi(
            ikon: Icons.hourglass_top_rounded,
            label: 'Menunggu',
            nilai: '${data.menunggu.length}',
            latar: _amberLatar,
            warnaIkon: _amberIkon,
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: _Kpi(
            ikon: Icons.medical_services_outlined,
            label: 'Diperiksa',
            nilai: '${data.diperiksa.length}',
            latar: _skyLatar,
            warnaIkon: _skyIkon,
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: _Kpi(
            ikon: Icons.check_circle_outline,
            label: 'Selesai',
            nilai: '${data.selesai}',
            latar: _emeraldLatar,
            warnaIkon: _emeraldIkon,
          ),
        ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final Color latar;
  final Color warnaIkon;

  const _Kpi({
    required this.ikon,
    required this.label,
    required this.nilai,
    required this.latar,
    required this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label: $nilai',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: latar, borderRadius: AppRadius.lgAll),
              child: Icon(ikon, color: warnaIkon, size: 22),
            ),
            const SizedBox(width: AppSpacing.s2),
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
                  Text(
                    nilai,
                    style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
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
// KEADAAN KOSONG / ERROR
// =============================================================================

class _Keadaan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget? tombol;
  final bool besar;

  const _Keadaan({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.tombol,
    this.besar = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      liveRegion: true,
      child: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: besar ? 96 : 64,
                  height: besar ? 96 : 64,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    ikon,
                    size: besar ? 48 : 32,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  judul,
                  textAlign: TextAlign.center,
                  style: besar ? tema.textTheme.headlineSmall : tema.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  pesan,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyLarge?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (tombol != null) ...[
                  const SizedBox(height: AppSpacing.s5),
                  tombol!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON (placeholder saat memuat pertama kali)
// =============================================================================

class _SkeletonLayar extends StatefulWidget {
  const _SkeletonLayar();

  @override
  State<_SkeletonLayar> createState() => _SkeletonLayarState();
}

class _SkeletonLayarState extends State<_SkeletonLayar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi gerakan" milik pengguna.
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

  Widget _kotak(BuildContext context, {double? tinggi, double radius = AppRadius.xl}) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Bentuknya meniru tata letak asli: hero besar + dua kartu samping.
    return Semantics(
      label: 'Memuat layar antrian',
      liveRegion: true,
      excludeSemantics: true,
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final Widget hero = _kotak(context, radius: AppRadius.xxl);
            final Widget samping = Column(
              children: [
                _kotak(context, tinggi: 96),
                const SizedBox(height: AppSpacing.s4),
                Expanded(child: _kotak(context)),
                const SizedBox(height: AppSpacing.s4),
                _kotak(context, tinggi: 72),
              ],
            );

            if (constraints.maxWidth >= _lebarDuaKolom) {
              return Row(
                children: [
                  Expanded(flex: 3, child: hero),
                  const SizedBox(width: AppSpacing.s6),
                  Expanded(flex: 2, child: samping),
                ],
              );
            }
            return Column(
              children: [
                Expanded(flex: 3, child: hero),
                const SizedBox(height: AppSpacing.s4),
                Expanded(flex: 2, child: samping),
              ],
            );
          },
        ),
      ),
    );
  }
}