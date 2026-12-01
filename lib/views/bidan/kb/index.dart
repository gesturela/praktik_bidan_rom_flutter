import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pelayanan_kb_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: DAFTAR PELAYANAN KB (BIDAN)
// =============================================================================
//
// Route : AppRoutes.bidanKb  ->  /bidan/kb
// Pola  : mengikuti CRUD_DESIGN.md (header, 4 KPI, pencarian, tabel full-width,
//         footer paginasi) + state loading / error / kosong.
//
// KONTRAK dengan KbViewModel (view_models/bidan/kb_view_model.dart):
//   extends BaseViewModel
//   List<PelayananKbModel> daftar          // data halaman aktif
//   int total, halamanSekarang, halamanTerakhir
//   Future<void> muat({int halaman = 1, String? cari})   // pakai jalankan()
//   Future<bool> hapus(String pemeriksaanId)             // pakai kirim(); true = berhasil
//   (dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError, pesanError)
//
// Satu-satunya tempat yang menyentuh field model adalah _BarisKb.dari() di
// bawah. Jika nama field model Anda berbeda, ubah di sana saja.

class BidanKbIndex extends StatelessWidget {
  const BidanKbIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini & otomatis di-dispose saat halaman ditutup.
    return ChangeNotifierProvider<KbViewModel>(
      create: (_) => KbViewModel()..muat(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// ADAPTER MODEL -> BARIS TAMPILAN
// =============================================================================

class _BarisKb {
  final String pemeriksaanId;
  final String metodeId;
  final String? namaPasien;
  final String? namaMetode;
  final String? catatan;
  final double harga;

  const _BarisKb({
    required this.pemeriksaanId,
    required this.metodeId,
    required this.harga,
    this.namaPasien,
    this.namaMetode,
    this.catatan,
  });

  /// Judul utama baris (identitas).
  String get judul => _isi(namaPasien) ?? 'Pemeriksaan #$pemeriksaanId';

  /// Nama metode KB untuk badge.
  String get metode => _isi(namaMetode) ?? 'Metode #$metodeId';

  /// Catatan, atau null jika kosong.
  String? get catatanIsi => _isi(catatan);

  static String? _isi(String? teks) {
    if (teks == null || teks.trim().isEmpty) {
      return null;
    }
    return teks.trim();
  }

  // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
  // Model hanya berisi kolom tabel: nama pasien & metode datang dari kamus
  // di view model (vm.namaPasienDari / vm.namaMetodeDari).
  factory _BarisKb.dari(PelayananKbModel m, KbViewModel vm) {
    return _BarisKb(
      pemeriksaanId: '${m.pemeriksaanId}',
      metodeId: '${m.metodeKbId}',
      harga: double.tryParse('${m.harga}') ?? 0,
      catatan: m.catatan,
      namaPasien: vm.namaPasienDari('${m.pemeriksaanId}'),
      namaMetode: vm.namaMetodeDari('${m.metodeKbId}'),
    );
  }
}

// =============================================================================
// FUNGSI BANTU TAMPILAN
// =============================================================================

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    final int sisa = angka.length - i;
    hasil.write(angka[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return 'Rp $hasil';
}

/// Pasangan warna (latar, teks) untuk badge, dipilih berdasarkan nama metode
/// supaya metode yang sama selalu berwarna sama. Teks tetap dibaca, bukan
/// hanya warna, sehingga aman bagi pengguna buta warna.
const List<List<Color>> _paletBadge = [
  [Color(0xFFE0F2FE), Color(0xFF075985)], // sky
  [Color(0xFFD1FAE5), Color(0xFF065F46)], // emerald
  [Color(0xFFFEF3C7), Color(0xFF92400E)], // amber
  [Color(0xFFEDE9FE), Color(0xFF5B21B6)], // violet
  [Color(0xFFFCE7F3), Color(0xFF9D174D)], // pink
];

List<Color> _warnaBadge(String teks) {
  int jumlah = 0;
  for (final int kode in teks.codeUnits) {
    jumlah = jumlah + kode;
  }
  return _paletBadge[jumlah % _paletBadge.length];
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
  String _cari = '';

  @override
  void dispose() {
    _tundaCari?.cancel();
    _kolomCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Mengetik -> tunggu 400 ms setelah berhenti, baru minta data ke server.
  void _saatCariBerubah(String teks) {
    setState(() {}); // memperbarui tombol hapus teks (X)
    _tundaCari?.cancel();
    _tundaCari = Timer(const Duration(milliseconds: 400), () {
      _jalankanCari(teks);
    });
  }

  void _jalankanCari(String teks) {
    _tundaCari?.cancel();
    _cari = teks.trim();
    context.read<KbViewModel>().muat(halaman: 1, cari: _cari);
  }

  void _kosongkanCari() {
    _kolomCari.clear();
    _jalankanCari('');
  }

  Future<void> _segarkan() {
    final KbViewModel vm = context.read<KbViewModel>();
    return vm.muat(halaman: vm.halamanSekarang, cari: _cari);
  }

  void _keHalaman(int halaman) {
    context.read<KbViewModel>().muat(halaman: halaman, cari: _cari);
  }

  Future<void> _hapus(_BarisKb baris) async {
    final KbViewModel vm = context.read<KbViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(context, nama: baris.judul);
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(baris.pemeriksaanId);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pelayanan KB berhasil dihapus.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal dihapus.');
    }
  }

  void _lihat(_BarisKb b) => context.go(AppRoutes.toBidanKbShow(b.pemeriksaanId));
  void _ubah(_BarisKb b) => context.go(AppRoutes.toBidanKbEdit(b.pemeriksaanId));
  void _tambah() => context.go(AppRoutes.toBidanKbCreate());

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KbViewModel vm = context.watch<KbViewModel>();

    final List<_BarisKb> baris = [];
    for (final PelayananKbModel m in vm.daftar) {
      baris.add(_BarisKb.dari(m, vm));
    }

    return RefreshIndicator(
      onRefresh: _segarkan,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onTambah: _tambah),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(baris: baris, total: vm.total),
              const SizedBox(height: AppSpacing.s6),
              _KolomPencarian(
                kontrol: _kolomCari,
                onChanged: _saatCariBerubah,
                onSubmitted: _jalankanCari,
                onBersihkan: _kosongkanCari,
              ),
              const SizedBox(height: AppSpacing.s4),
              _buatKonten(vm, baris),
              if (baris.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s4),
                _Paginasi(
                  halaman: vm.halamanSekarang,
                  terakhir: vm.halamanTerakhir,
                  total: vm.total,
                  sibuk: vm.sibuk,
                  onSebelumnya: () => _keHalaman(vm.halamanSekarang - 1),
                  onBerikutnya: () => _keHalaman(vm.halamanSekarang + 1),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Memilih tampilan: loading / error / kosong / data.
  Widget _buatKonten(KbViewModel vm, List<_BarisKb> baris) {
    if (vm.sedangMemuat && baris.isEmpty) {
      return const _KartuBungkus(child: _Kerangka());
    }

    if (vm.adaError && baris.isEmpty) {
      return _KartuBungkus(
        child: _StateTengah(
          ikon: Icons.cloud_off_outlined,
          judul: 'Data tidak dapat dimuat',
          pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
          aksiLabel: 'Coba Lagi',
          aksiIkon: Icons.refresh,
          onAksi: _segarkan,
        ),
      );
    }

    if (baris.isEmpty) {
      final bool sedangCari = _cari.isNotEmpty;
      return _KartuBungkus(
        child: _StateTengah(
          ikon: sedangCari ? Icons.search_off_outlined : Icons.family_restroom_outlined,
          judul: sedangCari ? 'Tidak ada hasil' : 'Belum ada pelayanan KB',
          pesan: sedangCari
              ? 'Tidak ditemukan data untuk "$_cari". Coba kata kunci lain.'
              : 'Data pelayanan KB akan tampil di sini setelah dicatat.',
          aksiLabel: sedangCari ? 'Hapus Pencarian' : 'Tambah Pelayanan KB',
          aksiIkon: sedangCari ? Icons.close : Icons.add,
          onAksi: sedangCari ? _kosongkanCari : _tambah,
        ),
      );
    }

    final bool lebar = MediaQuery.sizeOf(context).width >= Breakpoints.md;

    return _KartuBungkus(
      memuatUlang: vm.sedangMemuat || vm.sedangMenyimpan,
      child: lebar
          ? _TabelLebar(baris: baris, onLihat: _lihat, onUbah: _ubah, onHapus: _hapus)
          : _DaftarSempit(baris: baris, onLihat: _lihat, onUbah: _ubah, onHapus: _hapus),
    );
  }
}

// =============================================================================
// A. HEADER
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
          child: Text(
            'Pelayanan KB',
            style: tema.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola pelayanan keluarga berencana yang diberikan pada pemeriksaan pasien.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Tambah Pelayanan KB'),
    );

    // Layar sempit: tombol turun ke bawah judul dan selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [judul, const SizedBox(height: AppSpacing.s4), tombol],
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
  }
}

// =============================================================================
// B. KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final List<_BarisKb> baris;
  final int total;

  const _BarisKpi({required this.baris, required this.total});

  @override
  Widget build(BuildContext context) {
    // Angka di bawah dihitung dari data halaman yang sedang tampil,
    // kecuali "Total Pelayanan" yang berasal dari server.
    final Set<String> metodeUnik = {};
    double jumlahTarif = 0;
    double tertinggi = 0;
    for (final _BarisKb b in baris) {
      metodeUnik.add(b.metode);
      jumlahTarif = jumlahTarif + b.harga;
      if (b.harga > tertinggi) {
        tertinggi = b.harga;
      }
    }

    final bool adaData = baris.isNotEmpty;

    final List<Widget> kartu = [
      _KartuKpi(
        ikon: Icons.family_restroom_outlined,
        label: 'Total Pelayanan',
        nilai: '$total',
        latar: const Color(0xFFE0F2FE),
        warnaIkon: const Color(0xFF0284C7),
      ),
      _KartuKpi(
        ikon: Icons.category_outlined,
        label: 'Jenis Metode',
        nilai: '${metodeUnik.length}',
        keterangan: 'di halaman ini',
        latar: const Color(0xFFD1FAE5),
        warnaIkon: const Color(0xFF059669),
      ),
      _KartuKpi(
        ikon: Icons.payments_outlined,
        label: 'Jumlah Tarif',
        nilai: adaData ? _rupiah(jumlahTarif) : '-',
        keterangan: 'di halaman ini',
        latar: const Color(0xFFFEF3C7),
        warnaIkon: const Color(0xFFD97706),
      ),
      _KartuKpi(
        ikon: Icons.trending_up,
        label: 'Tarif Tertinggi',
        nilai: adaData ? _rupiah(tertinggi) : '-',
        keterangan: 'di halaman ini',
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, ukuran) {
        // Mobile & tablet: 2 kolom, desktop: 4 kolom. Selalu mengisi 100% lebar.
        final int kolom = ukuran.maxWidth >= Breakpoints.lg ? 4 : 2;
        const double jarak = AppSpacing.s4;
        final double lebarKartu = (ukuran.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final Widget k in kartu) SizedBox(width: lebarKartu, child: k),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final IconData ikon;
  final String label;
  final String nilai;
  final String? keterangan;
  final Color latar;
  final Color warnaIkon;

  const _KartuKpi({
    required this.ikon,
    required this.label,
    required this.nilai,
    required this.latar,
    required this.warnaIkon,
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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: gelap ? warnaIkon.withValues(alpha: 0.2) : latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: warnaIkon, size: 22),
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
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nilai,
                        maxLines: 1,
                        style: tema.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (keterangan != null)
                      Text(
                        keterangan!,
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
      ),
    );
  }
}

// =============================================================================
// C. PENCARIAN
// =============================================================================

class _KolomPencarian extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onBersihkan;

  const _KolomPencarian({
    required this.kontrol,
    required this.onChanged,
    required this.onSubmitted,
    required this.onBersihkan,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien atau metode KB...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kontrol.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: onBersihkan,
              ),
      ),
    );
  }
}

// =============================================================================
// D. TABEL (LAYAR LEBAR) & DAFTAR KARTU (LAYAR SEMPIT)
// =============================================================================

/// Pembungkus kartu putih full-width; menampilkan garis loading tipis
/// saat data dimuat ulang (data lama tetap terlihat).
class _KartuBungkus extends StatelessWidget {
  final Widget child;
  final bool memuatUlang;

  const _KartuBungkus({required this.child, this.memuatUlang = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 3,
            child: memuatUlang ? const LinearProgressIndicator() : null,
          ),
          child,
        ],
      ),
    );
  }
}

// Lebar kolom aksi tetap: 3 tombol x 48 dp.
const double _lebarAksi = 144;

class _TabelLebar extends StatelessWidget {
  final List<_BarisKb> baris;
  final void Function(_BarisKb) onLihat;
  final void Function(_BarisKb) onUbah;
  final Future<void> Function(_BarisKb) onHapus;

  const _TabelLebar({
    required this.baris,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaHead = tema.dataTableTheme.headingTextStyle;

    Widget kepala(String teks, int flex, {TextAlign rata = TextAlign.left}) {
      return Expanded(
        flex: flex,
        child: Text(teks.toUpperCase(),
            textAlign: rata, style: gayaHead?.copyWith(letterSpacing: 0.6)),
      );
    }

    final List<Widget> isi = [
      // ---- Kepala tabel
      Container(
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            kepala('Pasien / Pemeriksaan', 4),
            const SizedBox(width: AppSpacing.s4),
            kepala('Metode KB', 3),
            const SizedBox(width: AppSpacing.s4),
            kepala('Tarif', 2),
            const SizedBox(width: AppSpacing.s4),
            kepala('Catatan', 4),
            const SizedBox(width: AppSpacing.s4),
            SizedBox(
              width: _lebarAksi,
              child: Text('AKSI',
                  textAlign: TextAlign.right,
                  style: gayaHead?.copyWith(letterSpacing: 0.6)),
            ),
          ],
        ),
      ),
      const Divider(),
    ];

    for (int i = 0; i < baris.length; i++) {
      final _BarisKb b = baris[i];
      isi.add(
        InkWell(
          onTap: () => onLihat(b),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.judul,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall),
                      Text('ID pemeriksaan: ${b.pemeriksaanId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Lencana(teks: b.metode),
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Expanded(
                  flex: 2,
                  child: Text(_rupiah(b.harga),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(width: AppSpacing.s4),
                Expanded(
                  flex: 4,
                  child: Text(b.catatanIsi ?? '-',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: b.catatanIsi == null
                            ? tema.colorScheme.onSurfaceVariant
                            : null,
                      )),
                ),
                const SizedBox(width: AppSpacing.s4),
                SizedBox(
                  width: _lebarAksi,
                  child: _Aksi(
                    baris: b,
                    onLihat: onLihat,
                    onUbah: onUbah,
                    onHapus: onHapus,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (i < baris.length - 1) {
        isi.add(const Divider());
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: isi);
  }
}

class _DaftarSempit extends StatelessWidget {
  final List<_BarisKb> baris;
  final void Function(_BarisKb) onLihat;
  final void Function(_BarisKb) onUbah;
  final Future<void> Function(_BarisKb) onHapus;

  const _DaftarSempit({
    required this.baris,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> isi = [];

    for (int i = 0; i < baris.length; i++) {
      final _BarisKb b = baris[i];
      isi.add(
        InkWell(
          onTap: () => onLihat(b),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s3,
              AppSpacing.s2,
              AppSpacing.s2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.judul, style: tema.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.s2),
                Wrap(
                  spacing: AppSpacing.s2,
                  runSpacing: AppSpacing.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _Lencana(teks: b.metode),
                    Text(_rupiah(b.harga),
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
                if (b.catatanIsi != null) ...[
                  const SizedBox(height: AppSpacing.s2),
                  Text(b.catatanIsi!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: _Aksi(
                    baris: b,
                    onLihat: onLihat,
                    onUbah: onUbah,
                    onHapus: onHapus,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (i < baris.length - 1) {
        isi.add(const Divider());
      }
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: isi);
  }
}

/// Tiga aksi: lihat (mata), ubah (pensil), lainnya (titik tiga -> hapus).
/// Tiap tombol 48 dp dan punya tooltip (juga dibaca pembaca layar).
class _Aksi extends StatelessWidget {
  final _BarisKb baris;
  final void Function(_BarisKb) onLihat;
  final void Function(_BarisKb) onUbah;
  final Future<void> Function(_BarisKb) onHapus;

  const _Aksi({
    required this.baris,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(baris),
        ),
        IconButton(
          tooltip: 'Ubah',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => onUbah(baris),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya',
          icon: const Icon(Icons.more_vert),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
          onSelected: (pilihan) {
            if (pilihan == 'hapus') {
              onHapus(baris);
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                  SizedBox(width: AppSpacing.s3),
                  Text('Hapus', style: TextStyle(color: AppColors.danger)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Lencana extends StatelessWidget {
  final String teks;

  const _Lencana({required this.teks});

  @override
  Widget build(BuildContext context) {
    final List<Color> warna = _warnaBadge(teks);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: warna[0],
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        teks,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: warna[1],
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// =============================================================================
// E. FOOTER PAGINASI
// =============================================================================

class _Paginasi extends StatelessWidget {
  final int halaman;
  final int terakhir;
  final int total;
  final bool sibuk;
  final VoidCallback onSebelumnya;
  final VoidCallback onBerikutnya;

  const _Paginasi({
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

    final Widget info = Text(
      'Halaman $halaman dari $terakhir - Total $total data',
      style: tema.textTheme.bodySmall,
    );

    // null pada onPressed = tombol redup (disabled) di halaman batas.
    final Widget tombol = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          onPressed: (halaman > 1 && !sibuk) ? onSebelumnya : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
          child: const Icon(Icons.chevron_left, semanticLabel: 'Halaman sebelumnya'),
        ),
        const SizedBox(width: AppSpacing.s2),
        OutlinedButton(
          onPressed: (halaman < terakhir && !sibuk) ? onBerikutnya : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
          child: const Icon(Icons.chevron_right, semanticLabel: 'Halaman berikutnya'),
        ),
      ],
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [info, const SizedBox(height: AppSpacing.s3), tombol],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [info, tombol],
    );
  }
}

// =============================================================================
// STATE: KOSONG / ERROR & LOADING
// =============================================================================

class _StateTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String aksiLabel;
  final IconData aksiIkon;
  final VoidCallback onAksi;

  const _StateTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.aksiLabel,
    required this.aksiIkon,
    required this.onAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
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
                child: Icon(ikon, size: 30, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul,
                  textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s2),
              Text(pesan,
                  textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.s6),
              OutlinedButton.icon(
                onPressed: onAksi,
                icon: Icon(aksiIkon, size: 20),
                label: Text(aksiLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader: bentuknya meniru tabel (kepala + baris) dan berdenyut.
class _Kerangka extends StatefulWidget {
  const _Kerangka();

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka>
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

  Widget _batang(Color warna, {double? lebar, double tinggi = 14}) {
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
      label: 'Memuat data',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              children: [
                for (int i = 0; i < 6; i++) ...[
                  Row(
                    children: [
                      Expanded(flex: 4, child: _batang(warna)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 3, child: _batang(warna)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 2, child: _batang(warna)),
                      const SizedBox(width: AppSpacing.s4),
                      Expanded(flex: 4, child: _batang(warna)),
                    ],
                  ),
                  if (i < 5) const SizedBox(height: AppSpacing.s6),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}