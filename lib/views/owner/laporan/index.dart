import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';

// =============================================================================
// MODEL TAMPILAN KATALOG LAPORAN
// =============================================================================
// Katalog = 6 grup laporan (bukan 34 menu datar), sesuai komentar di api.php:
//   GET /api/owner/laporan  -> LaporanKatalogViewModel (nanti)
//
// View ini TIDAK memanggil API sendiri. Data masuk lewat parameter [grup],
// sehingga saat LaporanKatalogViewModel sudah ada cukup:
//
//   Consumer<LaporanKatalogViewModel>(
//     builder: (_, vm, __) => OwnerLaporanIndex(
//       grup: vm.grup,                 // List<LaporanGrup>
//       sedangMemuat: vm.sedangMemuat,
//       pesanError: vm.pesanError,
//       onCobaLagi: vm.muat,
//     ),
//   )
//
// Bila [grup] null, dipakai [katalogLaporanBawaan] (daftar tetap yang sama
// dengan rute di AppRoutes) agar halaman tetap berfungsi tanpa API.
// =============================================================================

/// Pasangan warna pastel (latar + ikon) sesuai CRUD_DESIGN.md bagian 3.B.
class LaporanWarna {
  final Color latar;
  final Color ikon;
  const LaporanWarna(this.latar, this.ikon);

  static const sky = LaporanWarna(Color(0xFFE0F2FE), Color(0xFF0284C7));
  static const emerald = LaporanWarna(Color(0xFFD1FAE5), Color(0xFF059669));
  static const amber = LaporanWarna(Color(0xFFFEF3C7), Color(0xFFD97706));
  static const pink = LaporanWarna(Color(0xFFFCE7F3), Color(0xFFDB2777));
  static const violet = LaporanWarna(Color(0xFFEDE9FE), Color(0xFF7C3AED));
  static const teal = LaporanWarna(Color(0xFFCCFBF1), Color(0xFF0D9488));
}

/// Satu laporan (satu halaman tujuan).
class LaporanItem {
  final String judul;
  final String deskripsi;
  final IconData ikon;
  final String path;

  const LaporanItem({
    required this.judul,
    required this.deskripsi,
    required this.ikon,
    required this.path,
  });
}

/// Sekelompok laporan.
class LaporanGrup {
  final String judul;
  final String deskripsi;
  final IconData ikon;
  final LaporanWarna warna;
  final List<LaporanItem> item;

  const LaporanGrup({
    required this.judul,
    required this.deskripsi,
    required this.ikon,
    required this.warna,
    required this.item,
  });

  LaporanGrup denganItem(List<LaporanItem> itemBaru) {
    return LaporanGrup(
      judul: judul,
      deskripsi: deskripsi,
      ikon: ikon,
      warna: warna,
      item: itemBaru,
    );
  }
}

/// Katalog bawaan (cadangan bila view model belum mengirim data).
const List<LaporanGrup> katalogLaporanBawaan = [
  LaporanGrup(
    judul: 'Keuangan',
    deskripsi: 'Pendapatan, pengeluaran, dan laba rugi klinik.',
    ikon: Icons.payments_outlined,
    warna: LaporanWarna.emerald,
    item: [
      LaporanItem(judul: 'Pendapatan Harian', deskripsi: 'Total pemasukan per hari.', ikon: Icons.today_outlined, path: AppRoutes.ownerLaporanKeuanganPendapatanHarian),
      LaporanItem(judul: 'Pendapatan Bulanan', deskripsi: 'Total pemasukan per bulan.', ikon: Icons.calendar_month_outlined, path: AppRoutes.ownerLaporanKeuanganPendapatanBulanan),
      LaporanItem(judul: 'Pendapatan Tahunan', deskripsi: 'Total pemasukan per tahun.', ikon: Icons.event_note_outlined, path: AppRoutes.ownerLaporanKeuanganPendapatanTahunan),
      LaporanItem(judul: 'Per Layanan', deskripsi: 'Pendapatan dari tiap jenis layanan.', ikon: Icons.medical_services_outlined, path: AppRoutes.ownerLaporanKeuanganPerLayanan),
      LaporanItem(judul: 'Per Obat', deskripsi: 'Pendapatan dari penjualan obat.', ikon: Icons.medication_outlined, path: AppRoutes.ownerLaporanKeuanganPerObat),
      LaporanItem(judul: 'Per Metode Bayar', deskripsi: 'Tunai, transfer, dan QRIS.', ikon: Icons.account_balance_wallet_outlined, path: AppRoutes.ownerLaporanKeuanganPerMetodeBayar),
      LaporanItem(judul: 'Per Kasir', deskripsi: 'Pendapatan menurut petugas kasir.', ikon: Icons.point_of_sale_outlined, path: AppRoutes.ownerLaporanKeuanganPerKasir),
      LaporanItem(judul: 'Daftar Transaksi', deskripsi: 'Seluruh transaksi yang tercatat.', ikon: Icons.receipt_long_outlined, path: AppRoutes.ownerLaporanKeuanganTransaksi),
      LaporanItem(judul: 'Transaksi Batal', deskripsi: 'Transaksi yang dibatalkan.', ikon: Icons.cancel_outlined, path: AppRoutes.ownerLaporanKeuanganTransaksiBatal),
      LaporanItem(judul: 'Pengeluaran Pembelian', deskripsi: 'Biaya pembelian obat dari supplier.', ikon: Icons.shopping_cart_outlined, path: AppRoutes.ownerLaporanKeuanganPengeluaranPembelian),
      LaporanItem(judul: 'Laba Rugi', deskripsi: 'Selisih pendapatan dan pengeluaran.', ikon: Icons.trending_up_outlined, path: AppRoutes.ownerLaporanKeuanganLabaRugi),
    ],
  ),
  LaporanGrup(
    judul: 'Kunjungan',
    deskripsi: 'Jumlah, jam sibuk, dan waktu tunggu pasien.',
    ikon: Icons.format_list_numbered,
    warna: LaporanWarna.sky,
    item: [
      LaporanItem(judul: 'Kunjungan Harian', deskripsi: 'Jumlah kunjungan per hari.', ikon: Icons.today_outlined, path: AppRoutes.ownerLaporanKunjunganHarian),
      LaporanItem(judul: 'Kunjungan Bulanan', deskripsi: 'Jumlah kunjungan per bulan.', ikon: Icons.calendar_month_outlined, path: AppRoutes.ownerLaporanKunjunganBulanan),
      LaporanItem(judul: 'Per Layanan', deskripsi: 'Kunjungan menurut jenis layanan.', ikon: Icons.medical_services_outlined, path: AppRoutes.ownerLaporanKunjunganPerLayanan),
      LaporanItem(judul: 'Per Status', deskripsi: 'Menunggu, diperiksa, selesai, batal.', ikon: Icons.fact_check_outlined, path: AppRoutes.ownerLaporanKunjunganPerStatus),
      LaporanItem(judul: 'Jam Sibuk', deskripsi: 'Jam dengan kunjungan terbanyak.', ikon: Icons.schedule_outlined, path: AppRoutes.ownerLaporanKunjunganJamSibuk),
      LaporanItem(judul: 'Waktu Tunggu', deskripsi: 'Rata-rata lama pasien menunggu.', ikon: Icons.hourglass_bottom_outlined, path: AppRoutes.ownerLaporanKunjunganWaktuTunggu),
    ],
  ),
  LaporanGrup(
    judul: 'Pasien',
    deskripsi: 'Pasien baru, kunjungan ulang, dan demografi.',
    ikon: Icons.people_outline,
    warna: LaporanWarna.pink,
    item: [
      LaporanItem(judul: 'Pasien Baru', deskripsi: 'Pasien yang baru terdaftar.', ikon: Icons.person_add_alt_outlined, path: AppRoutes.ownerLaporanPasienBaru),
      LaporanItem(judul: 'Kunjungan Ulang', deskripsi: 'Pasien yang kembali berkunjung.', ikon: Icons.repeat_outlined, path: AppRoutes.ownerLaporanPasienKunjunganUlang),
      LaporanItem(judul: 'Demografi Pasien', deskripsi: 'Sebaran usia dan wilayah pasien.', ikon: Icons.pie_chart_outline, path: AppRoutes.ownerLaporanPasienDemografi),
    ],
  ),
  LaporanGrup(
    judul: 'Klinis',
    deskripsi: 'Imunisasi, KB, kehamilan, dan diagnosa.',
    ikon: Icons.monitor_heart_outlined,
    warna: LaporanWarna.amber,
    item: [
      LaporanItem(judul: 'Imunisasi', deskripsi: 'Pemberian imunisasi per jenis.', ikon: Icons.vaccines_outlined, path: AppRoutes.ownerLaporanKlinisImunisasi),
      LaporanItem(judul: 'Pelayanan KB', deskripsi: 'Pemakaian metode KB.', ikon: Icons.family_restroom_outlined, path: AppRoutes.ownerLaporanKlinisKb),
      LaporanItem(judul: 'Kehamilan', deskripsi: 'Kehamilan berjalan dan selesai.', ikon: Icons.pregnant_woman_outlined, path: AppRoutes.ownerLaporanKlinisKehamilan),
      LaporanItem(judul: 'Diagnosa Terbanyak', deskripsi: 'Diagnosa yang paling sering muncul.', ikon: Icons.biotech_outlined, path: AppRoutes.ownerLaporanKlinisDiagnosaTerbanyak),
      LaporanItem(judul: 'Jadwal Kontrol', deskripsi: 'Pasien yang dijadwalkan kontrol.', ikon: Icons.event_repeat_outlined, path: AppRoutes.ownerLaporanKlinisJadwalKontrol),
    ],
  ),
  LaporanGrup(
    judul: 'Kinerja',
    deskripsi: 'Capaian kerja bidan dan staf.',
    ikon: Icons.insights_outlined,
    warna: LaporanWarna.violet,
    item: [
      LaporanItem(judul: 'Kinerja Bidan', deskripsi: 'Jumlah pemeriksaan per bidan.', ikon: Icons.health_and_safety_outlined, path: AppRoutes.ownerLaporanKinerjaBidan),
      LaporanItem(judul: 'Kinerja Staf', deskripsi: 'Pendaftaran dan transaksi per staf.', ikon: Icons.badge_outlined, path: AppRoutes.ownerLaporanKinerjaStaf),
    ],
  ),
  LaporanGrup(
    judul: 'Obat & Stok',
    deskripsi: 'Stok, obat terlaris, pembelian, dan penyesuaian.',
    ikon: Icons.inventory_2_outlined,
    warna: LaporanWarna.teal,
    item: [
      LaporanItem(judul: 'Stok Obat', deskripsi: 'Stok terkini seluruh obat.', ikon: Icons.inventory_outlined, path: AppRoutes.ownerLaporanObatStok),
      LaporanItem(judul: 'Stok Menipis', deskripsi: 'Obat yang hampir habis.', ikon: Icons.warning_amber_outlined, path: AppRoutes.ownerLaporanObatStokMenipis),
      LaporanItem(judul: 'Obat Terlaris', deskripsi: 'Obat dengan penjualan tertinggi.', ikon: Icons.local_fire_department_outlined, path: AppRoutes.ownerLaporanObatTerlaris),
      LaporanItem(judul: 'Pembelian Obat', deskripsi: 'Riwayat pembelian dari supplier.', ikon: Icons.shopping_bag_outlined, path: AppRoutes.ownerLaporanObatPembelian),
      LaporanItem(judul: 'Per Supplier', deskripsi: 'Pembelian dikelompokkan per supplier.', ikon: Icons.local_shipping_outlined, path: AppRoutes.ownerLaporanObatPerSupplier),
      LaporanItem(judul: 'Penyesuaian Stok', deskripsi: 'Log koreksi stok (rusak, kedaluwarsa).', ikon: Icons.tune_outlined, path: AppRoutes.ownerLaporanObatPenyesuaianStok),
    ],
  ),
];

// =============================================================================
// HALAMAN
// =============================================================================

/// Katalog laporan pemilik. Route: AppRoutes.ownerLaporan.
class OwnerLaporanIndex extends StatefulWidget {
  /// Data katalog dari view model. Null -> [katalogLaporanBawaan].
  final List<LaporanGrup>? grup;

  /// true -> tampilkan skeleton (loading state).
  final bool sedangMemuat;

  /// Tidak null -> tampilkan error state.
  final String? pesanError;

  /// Dipanggil saat tombol "Coba Lagi" ditekan.
  final VoidCallback? onCobaLagi;

  const OwnerLaporanIndex({
    super.key,
    this.grup,
    this.sedangMemuat = false,
    this.pesanError,
    this.onCobaLagi,
  });

  @override
  State<OwnerLaporanIndex> createState() => _OwnerLaporanIndexState();
}

class _OwnerLaporanIndexState extends State<OwnerLaporanIndex> {
  final TextEditingController _kontrolPencarian = TextEditingController();
  String _kataKunci = '';
  String? _grupDipilih; // judul grup, null = semua

  @override
  void dispose() {
    _kontrolPencarian.dispose();
    super.dispose();
  }

  List<LaporanGrup> get _semua => widget.grup ?? katalogLaporanBawaan;

  /// Menerapkan filter grup (chip) + kata kunci (pencarian).
  List<LaporanGrup> _terfilter() {
    final String kunci = _kataKunci.trim().toLowerCase();
    final List<LaporanGrup> hasil = [];

    for (final g in _semua) {
      if (_grupDipilih != null && g.judul != _grupDipilih) {
        continue;
      }
      if (kunci.isEmpty) {
        hasil.add(g);
        continue;
      }
      // Judul grup cocok -> tampilkan semua isinya.
      if (g.judul.toLowerCase().contains(kunci)) {
        hasil.add(g);
        continue;
      }
      final List<LaporanItem> cocok = [];
      for (final i in g.item) {
        if (i.judul.toLowerCase().contains(kunci) ||
            i.deskripsi.toLowerCase().contains(kunci)) {
          cocok.add(i);
        }
      }
      if (cocok.isNotEmpty) {
        hasil.add(g.denganItem(cocok));
      }
    }
    return hasil;
  }

  int _hitung(List<LaporanGrup> daftar) {
    int total = 0;
    for (final g in daftar) {
      total = total + g.item.length;
    }
    return total;
  }

  void _setKataKunci(String nilai) {
    setState(() => _kataKunci = nilai);
  }

  void _bersihkanPencarian() {
    _kontrolPencarian.clear();
    setState(() {
      _kataKunci = '';
      _grupDipilih = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return SingleChildScrollView(
      child: AppContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double lebar = constraints.maxWidth;

            // ---- Error state
            if (widget.pesanError != null) {
              return _KeadaanKosong(
                ikon: Icons.error_outline,
                judul: 'Katalog laporan gagal dimuat',
                pesan: widget.pesanError!,
                teksTombol: 'Coba Lagi',
                onTombol: widget.onCobaLagi,
              );
            }

            final List<LaporanGrup> semua = _semua;
            final List<LaporanGrup> tampil = _terfilter();
            final bool memuat = widget.sedangMemuat;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- A. Header
                _Header(lebar: lebar),
                const SizedBox(height: AppSpacing.s6),

                // ---------- B. Kartu KPI
                _BarisKpi(
                  lebar: lebar,
                  memuat: memuat,
                  total: _hitung(semua),
                  jumlahGrup: semua.length,
                  grupTerbesar: _grupTerbesar(semua),
                  ditampilkan: _hitung(tampil),
                ),
                const SizedBox(height: AppSpacing.s6),

                // ---------- C. Pencarian + filter grup
                _BarPencarian(
                  kontrol: _kontrolPencarian,
                  kataKunci: _kataKunci,
                  onUbah: _setKataKunci,
                  onHapus: _bersihkanPencarian,
                ),
                const SizedBox(height: AppSpacing.s3),
                _BarisChipGrup(
                  grup: semua,
                  dipilih: _grupDipilih,
                  onPilih: (judul) => setState(() => _grupDipilih = judul),
                ),
                const SizedBox(height: AppSpacing.s6),

                // ---------- D. Isi katalog
                if (memuat)
                  _SkeletonKatalog(lebar: lebar)
                else if (tampil.isEmpty)
                  _KeadaanKosong(
                    ikon: Icons.search_off_outlined,
                    judul: 'Laporan tidak ditemukan',
                    pesan: 'Coba kata kunci lain atau tampilkan semua grup.',
                    teksTombol: 'Hapus Pencarian',
                    onTombol: _bersihkanPencarian,
                  )
                else
                  for (final g in tampil) ...[
                    _KartuGrup(grup: g, lebar: lebar),
                    const SizedBox(height: AppSpacing.s4),
                  ],

                // ---------- E. Footer
                if (!memuat && tampil.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s2),
                    child: Text(
                      'Menampilkan ${_hitung(tampil)} dari ${_hitung(semua)} laporan '
                      'dalam ${tampil.length} grup',
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _grupTerbesar(List<LaporanGrup> daftar) {
    if (daftar.isEmpty) {
      return '-';
    }
    LaporanGrup terbesar = daftar.first;
    for (final g in daftar) {
      if (g.item.length > terbesar.item.length) {
        terbesar = g;
      }
    }
    return terbesar.judul;
  }
}

// =============================================================================
// FUNGSI BANTU TATA LETAK
// =============================================================================

/// Jumlah kolom berdasarkan lebar area konten.
int _kolom(double lebar, {required int sempit, required int sedang, required int lebarPenuh, double batasSedang = 640, double batasLebar = 1000}) {
  if (lebar >= batasLebar) {
    return lebarPenuh;
  }
  if (lebar >= batasSedang) {
    return sedang;
  }
  return sempit;
}

/// Susun [anak] dalam grid dengan [kolom] kolom dan jarak [jarak].
Widget _grid({
  required double lebar,
  required int kolom,
  required double jarak,
  required List<Widget> anak,
}) {
  final double lebarSel = (lebar - jarak * (kolom - 1)) / kolom;
  return Wrap(
    spacing: jarak,
    runSpacing: jarak,
    children: [
      for (final a in anak) SizedBox(width: lebarSel, child: a),
    ],
  );
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final double lebar;
  const _Header({required this.lebar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Laporan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pilih laporan untuk memantau keuangan, kunjungan, pasien, layanan klinis, kinerja, dan stok obat.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget aksi = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: () => context.go(AppRoutes.ownerLaporanRingkasan),
          icon: const Icon(Icons.dashboard_outlined, size: 18),
          label: const Text('Ringkasan'),
        ),
        FilledButton.icon(
          onPressed: () => context.go(AppRoutes.ownerLaporanEkspor),
          icon: const Icon(Icons.file_download_outlined, size: 18),
          label: const Text('Ekspor Laporan'),
        ),
      ],
    );

    // Lebar: judul di kiri, tombol di kanan. Sempit: ditumpuk.
    if (lebar >= Breakpoints.md) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: teks),
          const SizedBox(width: AppSpacing.s4),
          aksi,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        teks,
        const SizedBox(height: AppSpacing.s4),
        aksi,
      ],
    );
  }
}

// =============================================================================
// KARTU KPI (ikon pastel di kiri, label + angka di kanan)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final double lebar;
  final bool memuat;
  final int total;
  final int jumlahGrup;
  final String grupTerbesar;
  final int ditampilkan;

  const _BarisKpi({
    required this.lebar,
    required this.memuat,
    required this.total,
    required this.jumlahGrup,
    required this.grupTerbesar,
    required this.ditampilkan,
  });

  @override
  Widget build(BuildContext context) {
    String nilai(String isi) => memuat ? '...' : isi;

    return _grid(
      lebar: lebar,
      kolom: _kolom(lebar, sempit: 1, sedang: 2, lebarPenuh: 4, batasSedang: 480, batasLebar: 900),
      jarak: AppSpacing.s4,
      anak: [
        _KartuKpi(
          label: 'Total Laporan',
          nilai: nilai('$total'),
          ikon: Icons.assessment_outlined,
          warna: LaporanWarna.sky,
        ),
        _KartuKpi(
          label: 'Grup Laporan',
          nilai: nilai('$jumlahGrup'),
          ikon: Icons.folder_open_outlined,
          warna: LaporanWarna.emerald,
        ),
        _KartuKpi(
          label: 'Grup Terlengkap',
          nilai: nilai(grupTerbesar),
          ikon: Icons.workspace_premium_outlined,
          warna: LaporanWarna.amber,
        ),
        _KartuKpi(
          label: 'Sedang Ditampilkan',
          nilai: nilai('$ditampilkan'),
          ikon: Icons.visibility_outlined,
          warna: LaporanWarna.pink,
        ),
      ],
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final LaporanWarna warna;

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
      label: '$label: $nilai',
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
                  color: warna.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(ikon, color: warna.ikon),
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
                    Text(
                      nilai,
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
// PENCARIAN & CHIP GRUP
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController kontrol;
  final String kataKunci;
  final ValueChanged<String> onUbah;
  final VoidCallback onHapus;

  const _BarPencarian({
    required this.kontrol,
    required this.kataKunci,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: kontrol,
      onChanged: onUbah,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari laporan, mis. pendapatan, stok, imunisasi...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: kataKunci.isEmpty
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

class _BarisChipGrup extends StatelessWidget {
  final List<LaporanGrup> grup;
  final String? dipilih;
  final ValueChanged<String?> onPilih;

  const _BarisChipGrup({
    required this.grup,
    required this.dipilih,
    required this.onPilih,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: dipilih == null,
            onSelected: (_) => onPilih(null),
          ),
          for (final g in grup) ...[
            const SizedBox(width: AppSpacing.s2),
            ChoiceChip(
              avatar: Icon(g.ikon, size: 16, color: g.warna.ikon),
              label: Text(g.judul),
              selected: dipilih == g.judul,
              onSelected: (_) => onPilih(g.judul),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU GRUP + BARIS LAPORAN
// =============================================================================

class _KartuGrup extends StatelessWidget {
  final LaporanGrup grup;
  final double lebar;

  const _KartuGrup({required this.grup, required this.lebar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Kepala grup
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: grup.warna.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(grup.ikon, color: grup.warna.ikon, size: 22),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(grup.judul, style: tema.textTheme.titleMedium),
                    ),
                    Text(grup.deskripsi, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s3,
                  vertical: AppSpacing.s1,
                ),
                decoration: BoxDecoration(
                  color: grup.warna.latar,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${grup.item.length} laporan',
                  style: tema.textTheme.labelMedium?.copyWith(
                    color: grup.warna.ikon,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          const Divider(),
          const SizedBox(height: AppSpacing.s4),

          // ---- Daftar laporan dalam grid
          LayoutBuilder(
            builder: (context, c) {
              return _grid(
                lebar: c.maxWidth,
                kolom: _kolom(c.maxWidth, sempit: 1, sedang: 2, lebarPenuh: 3, batasSedang: 560, batasLebar: 900),
                jarak: AppSpacing.s3,
                anak: [
                  for (final i in grup.item)
                    _BarisLaporan(item: i, warna: grup.warna),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BarisLaporan extends StatelessWidget {
  final LaporanItem item;
  final LaporanWarna warna;

  const _BarisLaporan({required this.item, required this.warna});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      button: true,
      label: '${item.judul}. ${item.deskripsi}',
      child: Material(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: AppRadius.lgAll,
        child: InkWell(
          borderRadius: AppRadius.lgAll,
          onTap: () => context.go(item.path),
          child: Container(
            // Tinggi minimal agar baris seragam & mudah disentuh (>= 48 dp).
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s3,
              vertical: AppSpacing.s3,
            ),
            decoration: BoxDecoration(
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: tema.colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(item.ikon, size: 22, color: warna.ikon),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.judul,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.deskripsi,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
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
    );
  }
}

// =============================================================================
// LOADING (SKELETON) & KEADAAN KOSONG / ERROR
// =============================================================================

/// Skeleton mengikuti bentuk kartu grup + grid agar tampilan tidak melompat.
class _SkeletonKatalog extends StatelessWidget {
  final double lebar;
  const _SkeletonKatalog({required this.lebar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warnaBlok = tema.colorScheme.surfaceContainerHighest;

    Widget blok(double tinggi, {double? lebarBlok}) {
      return Container(
        width: lebarBlok,
        height: tinggi,
        decoration: BoxDecoration(
          color: warnaBlok,
          borderRadius: AppRadius.lgAll,
        ),
      );
    }

    return Semantics(
      label: 'Memuat katalog laporan',
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (int g = 0; g < 2; g++) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.s4),
                decoration: BoxDecoration(
                  color: tema.colorScheme.surface,
                  borderRadius: AppRadius.xlAll,
                  border: Border.all(color: tema.colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        blok(40, lebarBlok: 40),
                        const SizedBox(width: AppSpacing.s3),
                        blok(20, lebarBlok: 160),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    LayoutBuilder(
                      builder: (context, c) {
                        return _grid(
                          lebar: c.maxWidth,
                          kolom: _kolom(c.maxWidth, sempit: 1, sedang: 2, lebarPenuh: 3, batasSedang: 560, batasLebar: 900),
                          jarak: AppSpacing.s3,
                          anak: [for (int i = 0; i < 3; i++) blok(72)],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dipakai untuk "tidak ada hasil" dan "error".
class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String? teksTombol;
  final VoidCallback? onTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.teksTombol,
    this.onTombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.s3),
          Text(
            judul,
            textAlign: TextAlign.center,
            style: tema.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s1),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
          if (teksTombol != null && onTombol != null) ...[
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton(onPressed: onTombol, child: Text(teksTombol!)),
          ],
        ],
      ),
    );
  }
}