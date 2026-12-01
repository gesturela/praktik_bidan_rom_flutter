import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/dashboard_view_model.dart';
import '../../partials/charts.dart';

/// Halaman Dashboard Admin  ->  /admin/dashboard
///
/// Dipasang oleh app_router.dart sebagai `const AdminDashboardIndex()`.
/// Halaman ini membuat dan memuat [AdminDashboardViewModel] sendiri, jadi tidak
/// perlu didaftarkan di main.dart.
///
/// ---------------------------------------------------------------------------
/// RINGKASAN PENERAPAN PRINSIP UI/UX
/// ---------------------------------------------------------------------------
///  1. Visibilitas status sistem  : skeleton saat memuat, bilah progres saat
///                                  menyegarkan, waktu "Diperbarui", banner error.
///  2. Konsistensi & standar      : mengikuti CRUD_DESIGN.md -> header kiri/kanan,
///                                  kartu KPI berikon pastel di kiri, full width,
///                                  tema dari app_theme.dart (tanpa warna liar).
///  3. Hierarki visual (F-pattern): sapaan -> KPI -> pintasan -> grafik -> daftar.
///  4. Pengenalan > pengingatan   : tiap kartu bisa disentuh & langsung membuka
///                                  modul terkait; pintasan untuk aksi tersering.
///  5. Pemulihan dari error       : pesan jelas + tombol "Coba Lagi"; data lama
///                                  tetap tampil bila penyegaran gagal.
///  6. Aksesibilitas              : status TIDAK hanya warna (ikon + teks), kontras
///                                  teks lencana dijaga, target sentuh >= 44 dp,
///                                  label Semantics, menghormati "kurangi animasi".
///  7. Responsif (full width)     : jumlah kolom mengikuti lebar area konten
///                                  (bukan lebar layar), sehingga pas dengan sidebar.
///  8. Empty state                : setiap daftar punya tampilan kosong yang ramah.
class AdminDashboardIndex extends StatelessWidget {
  const AdminDashboardIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AdminDashboardViewModel>(
      create: (_) => AdminDashboardViewModel()..muat(),
      child: const _IsiDashboard(),
    );
  }
}

// =============================================================================
// KERANGKA HALAMAN (header + salah satu dari: skeleton / error / data)
// =============================================================================

class _IsiDashboard extends StatelessWidget {
  const _IsiDashboard();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminDashboardViewModel>();

    final bool belumAdaData = !vm.sudahMemuat;
    final bool sedangMenyegarkan = vm.sedangMemuat && vm.sudahMemuat;

    // Pilih isi utama sesuai keadaan.
    final Widget isi;
    if (belumAdaData && vm.adaError && !vm.sedangMemuat) {
      isi = _TampilanError(
        jaringan: vm.error?.masalahJaringan ?? false,
        pesan: vm.pesanError ?? 'Terjadi kesalahan.',
        saatUlang: () => vm.muat(),
      );
    } else if (belumAdaData) {
      isi = const _KerangkaDashboard();
    } else {
      isi = _DataDashboard(
        data: vm.data,
        pesanError: vm.adaError ? vm.pesanError : null,
        saatUlang: () => vm.muat(),
      );
    }

    // Tarik ke bawah untuk menyegarkan (layar sentuh).
    return RefreshIndicator(
      onRefresh: () => vm.muat(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Kepala(
                sedangMemuat: vm.sedangMemuat,
                diperbaruiPada: vm.diperbaruiPada,
                saatSegarkan: () => vm.muat(),
              ),
              // Bilah progres tipis: ruangnya selalu ada supaya layout tidak loncat.
              SizedBox(
                height: AppSpacing.s4,
                child: sedangMenyegarkan
                    ? Align(
                        alignment: Alignment.center,
                        child: Semantics(
                          label: 'Menyegarkan data',
                          liveRegion: true,
                          child: ClipRRect(
                            borderRadius: AppRadius.smAll,
                            child: const LinearProgressIndicator(minHeight: 3),
                          ),
                        ),
                      )
                    : null,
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
// HEADER (kiri: sapaan + deskripsi, kanan: tombol aksi)
// =============================================================================

class _Kepala extends StatelessWidget {
  final bool sedangMemuat;
  final DateTime? diperbaruiPada;
  final VoidCallback saatSegarkan;

  const _Kepala({
    required this.sedangMemuat,
    required this.diperbaruiPada,
    required this.saatSegarkan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final DateTime sekarang = DateTime.now();

    String deskripsi =
        '${_tanggalPanjang(sekarang)}. Ringkasan aktivitas Praktik Bidan Rom.';
    if (diperbaruiPada != null) {
      deskripsi = '$deskripsi Diperbarui pukul ${_jam(diperbaruiPada!)}.';
    }

    final Widget tombol = context.isMobile
        ? IconButton.outlined(
            tooltip: 'Perbarui data',
            onPressed: sedangMemuat ? null : saatSegarkan,
            icon: const Icon(Icons.refresh),
          )
        : OutlinedButton.icon(
            onPressed: sedangMemuat ? null : saatSegarkan,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Perbarui'),
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _sapaan(sekarang),
                  style: context.isMobile
                      ? tema.textTheme.headlineSmall
                      : tema.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(deskripsi, style: tema.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        tombol,
      ],
    );
  }
}

// =============================================================================
// ISI SAAT DATA TERSEDIA
// =============================================================================

class _DataDashboard extends StatelessWidget {
  final AdminDashboardData data;
  final String? pesanError; // ada bila penyegaran gagal tetapi data lama masih ada
  final VoidCallback saatUlang;

  const _DataDashboard({
    required this.data,
    required this.pesanError,
    required this.saatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final List<_DataKpi> kpi = _susunKpi(data);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pesanError != null) ...[
          _BannerError(pesan: pesanError!, saatUlang: saatUlang),
          const SizedBox(height: AppSpacing.s4),
        ],

        // ---- 1. Kartu KPI (standar CRUD_DESIGN: ikon pastel di kiri)
        _GridKartu(
          lebarMinimal: 170,
          kolomMaks: 4,
          anak: [for (final item in kpi) _KartuKpi(data: item)],
        ),
        const SizedBox(height: AppSpacing.s6),

        // ---- 2. Pintasan aksi tersering
        const _JudulBagian('Pintasan'),
        const SizedBox(height: AppSpacing.s3),
        const _Pintasan(),
        const SizedBox(height: AppSpacing.s6),

        // ---- 3. Grafik
        const _JudulBagian('Statistik'),
        const SizedBox(height: AppSpacing.s3),
        _GridKartu(
          lebarMinimal: 420,
          kolomMaks: 2,
          anak: [
            Semantics(
              container: true,
              label: _ringkasSeri(
                'Grafik kunjungan per hari',
                data.kunjunganHarian,
              ),
              child: LineChartCard(
                judul: 'Kunjungan 7 Hari Terakhir',
                labels: data.labelHari,
                nilai: data.kunjunganHarian,
                warna: AppColors.info,
              ),
            ),
            Semantics(
              container: true,
              label: _ringkasSeri(
                'Grafik pendapatan per hari',
                data.pendapatanHarian,
                uang: true,
              ),
              child: BarChartCard(
                judul: 'Pendapatan 7 Hari Terakhir',
                labels: data.labelHari,
                nilai: data.pendapatanHarian,
                warna: Theme.of(context).colorScheme.primary,
              ),
            ),
            PieChartCard(
              judul: 'Metode Pembayaran (Bulan Ini)',
              data: _keIrisan(data.metodeBayar),
            ),
            PieChartCard(
              judul: 'Status Kunjungan (Bulan Ini)',
              data: _keIrisan(data.statusKunjungan),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s6),

        // ---- 4. Daftar aktivitas
        const _JudulBagian('Perlu Perhatian'),
        const SizedBox(height: AppSpacing.s3),
        _GridKartu(
          lebarMinimal: 420,
          kolomMaks: 2,
          anak: [
            _DaftarKunjungan(daftar: data.kunjunganTerbaru),
            _DaftarStokMenipis(daftar: data.stokMenipis),
          ],
        ),
        const SizedBox(height: AppSpacing.s4),
      ],
    );
  }

  /// Menyusun 8 kartu KPI. Warna mengikuti arti (CRUD_DESIGN.md bagian 3B):
  /// biru = netral/total, hijau = positif, kuning = peringatan, pink = khusus.
  List<_DataKpi> _susunKpi(AdminDashboardData d) {
    return [
      _DataKpi(
        label: 'Total Pasien',
        nilai: _ribuan(d.totalPasien),
        ikon: Icons.people_outline,
        nada: _Nada.biru,
        tujuan: AppRoutes.adminPasien,
      ),
      _DataKpi(
        label: 'Pengguna Aktif',
        nilai: _ribuan(d.penggunaAktif),
        ikon: Icons.manage_accounts_outlined,
        nada: _Nada.hijau,
        tujuan: AppRoutes.adminPengguna,
      ),
      _DataKpi(
        label: 'Stok Obat Menipis',
        nilai: _ribuan(d.obatStokMenipis),
        ikon: Icons.inventory_2_outlined,
        nada: _Nada.kuning,
        tujuan: AppRoutes.adminObatStok,
      ),
      _DataKpi(
        label: 'Pendapatan Hari Ini',
        nilai: _rupiah(d.pendapatanHariIni),
        ikon: Icons.payments_outlined,
        nada: _Nada.pink,
        tujuan: AppRoutes.adminTransaksi,
      ),
      _DataKpi(
        label: 'Kunjungan Hari Ini',
        nilai: _ribuan(d.kunjunganHariIni),
        ikon: Icons.event_note_outlined,
        nada: _Nada.biru,
        tujuan: AppRoutes.adminKunjungan,
      ),
      _DataKpi(
        label: 'Antrian Aktif',
        nilai: _ribuan(d.antrianAktif),
        ikon: Icons.hourglass_empty,
        nada: _Nada.kuning,
        tujuan: AppRoutes.adminKunjungan,
      ),
      _DataKpi(
        label: 'Pasien Baru Bulan Ini',
        nilai: _ribuan(d.pasienBaruBulanIni),
        ikon: Icons.person_add_alt_outlined,
        nada: _Nada.hijau,
        tujuan: AppRoutes.adminPasien,
      ),
      _DataKpi(
        label: 'Kehamilan Aktif',
        nilai: _ribuan(d.kehamilanAktif),
        ikon: Icons.pregnant_woman_outlined,
        nada: _Nada.pink,
        tujuan: AppRoutes.adminKehamilan,
      ),
    ];
  }
}

// =============================================================================
// KARTU KPI  (ikon pastel di kiri, label kecil di atas, angka tebal di bawah)
// =============================================================================

/// Pasangan warna pastel untuk kartu KPI (terang & gelap).
class _Nada {
  final Color latarTerang;
  final Color ikonTerang;
  final Color latarGelap;
  final Color ikonGelap;

  const _Nada(this.latarTerang, this.ikonTerang, this.latarGelap, this.ikonGelap);

  static const biru = _Nada(
    Color(0xFFE0F2FE), Color(0xFF0284C7), Color(0x330EA5E9), Color(0xFF7DD3FC),
  );
  static const hijau = _Nada(
    Color(0xFFD1FAE5), Color(0xFF059669), Color(0x3310B981), Color(0xFF6EE7B7),
  );
  static const kuning = _Nada(
    Color(0xFFFEF3C7), Color(0xFFD97706), Color(0x33F59E0B), Color(0xFFFCD34D),
  );
  static const pink = _Nada(
    Color(0xFFFCE7F3), Color(0xFFDB2777), Color(0x33EC4899), Color(0xFFF9A8D4),
  );
}

class _DataKpi {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Nada nada;
  final String tujuan; // path tujuan saat kartu ditekan

  const _DataKpi({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.nada,
    required this.tujuan,
  });
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;

    return Semantics(
      button: true,
      label: '${data.label}: ${data.nilai}',
      hint: 'Ketuk untuk membuka halaman terkait',
      excludeSemantics: true,
      child: Material(
        color: tema.colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.xlAll,
          side: BorderSide(color: tema.colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: () => context.go(data.tujuan),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Center(
              child: Row(
                children: [
                  // Kotak ikon (rounded square, warna pastel)
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: gelap ? data.nada.latarGelap : data.nada.latarTerang,
                      borderRadius: AppRadius.lgAll,
                    ),
                    child: Icon(
                      data.ikon,
                      size: 22,
                      color: gelap ? data.nada.ikonGelap : data.nada.ikonTerang,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s3),

                  // Label (muted) di atas, angka (bold) di bawah
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        // scaleDown: angka rupiah panjang mengecil, bukan terpotong.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            data.nilai,
                            style: tema.textTheme.titleLarge?.copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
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
// PINTASAN (aksi tersering, 1 sentuhan)
// =============================================================================

class _Pintasan extends StatelessWidget {
  const _Pintasan();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s3,
      runSpacing: AppSpacing.s3,
      children: [
        _TombolPintasan(
          label: 'Registrasi Pasien',
          ikon: Icons.person_add_alt_outlined,
          tujuan: AppRoutes.adminPasienCreate,
        ),
        _TombolPintasan(
          label: 'Tambah Pengguna',
          ikon: Icons.manage_accounts_outlined,
          tujuan: AppRoutes.adminPenggunaCreate,
        ),
        _TombolPintasan(
          label: 'Tambah Obat',
          ikon: Icons.medication_outlined,
          tujuan: AppRoutes.adminObatCreate,
        ),
        _TombolPintasan(
          label: 'Tambah Layanan',
          ikon: Icons.medical_services_outlined,
          tujuan: AppRoutes.adminLayananCreate,
        ),
      ],
    );
  }
}

class _TombolPintasan extends StatelessWidget {
  final String label;
  final IconData ikon;
  final String tujuan;

  const _TombolPintasan({
    required this.label,
    required this.ikon,
    required this.tujuan,
  });

  @override
  Widget build(BuildContext context) {
    // Tinggi tombol 44 dp dari tema (target sentuh yang nyaman).
    return OutlinedButton.icon(
      onPressed: () => context.go(tujuan),
      icon: Icon(ikon, size: 18),
      label: Text(label),
    );
  }
}

// =============================================================================
// DAFTAR: KUNJUNGAN TERBARU
// =============================================================================

class _DaftarKunjungan extends StatelessWidget {
  final List<KunjunganRingkas> daftar;

  const _DaftarKunjungan({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> baris = [];

    for (final k in daftar.take(5)) {
      final _InfoStatus status = _infoStatus(k.status);

      String subjudul = 'Antrian ${k.noAntrian}';
      if (k.tanggal != null) {
        subjudul = '$subjudul  •  ${_tanggalPendek(k.tanggal!)}';
      }

      baris.add(
        _BarisDaftar(
          saatTekan: () => context.go(AppRoutes.toAdminKunjunganShow(k.id)),
          awal: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Text(
              '${k.noAntrian}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: tema.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          judul: k.namaPasien,
          subjudul: subjudul,
          akhir: _Lencana(
            teks: status.teks,
            ikon: status.ikon,
            warna: status.warna,
          ),
        ),
      );
    }

    return _KartuDaftar(
      judul: 'Kunjungan Terbaru',
      teksAksi: 'Lihat semua',
      saatAksi: () => context.go(AppRoutes.adminKunjungan),
      ikonKosong: Icons.event_busy_outlined,
      pesanKosong: 'Belum ada kunjungan yang tercatat.',
      baris: baris,
    );
  }
}

// =============================================================================
// DAFTAR: STOK OBAT MENIPIS
// =============================================================================

class _DaftarStokMenipis extends StatelessWidget {
  final List<StokMenipisItem> daftar;

  const _DaftarStokMenipis({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> baris = [];

    for (final o in daftar.take(5)) {
      final bool habis = o.stok <= 0;

      baris.add(
        _BarisDaftar(
          saatTekan: () => context.go(AppRoutes.toAdminObatShow(o.id)),
          awal: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Icon(
              Icons.medication_outlined,
              size: 20,
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          judul: o.namaObat,
          subjudul: habis ? 'Perlu segera diisi ulang' : 'Segera lakukan pembelian',
          // Habis/menipis dibedakan lewat IKON + TEKS, bukan hanya warna.
          akhir: _Lencana(
            teks: habis ? 'Habis' : 'Sisa ${_ribuan(o.stok)}',
            ikon: habis ? Icons.error_outline : Icons.warning_amber_rounded,
            warna: habis ? AppColors.danger : AppColors.warning,
          ),
        ),
      );
    }

    return _KartuDaftar(
      judul: 'Stok Obat Menipis',
      teksAksi: 'Kelola stok',
      saatAksi: () => context.go(AppRoutes.adminObatStok),
      ikonKosong: Icons.check_circle_outline,
      pesanKosong: 'Semua stok obat dalam kondisi aman.',
      baris: baris,
    );
  }
}

// =============================================================================
// KOMPONEN DAFTAR (dipakai dua daftar di atas)
// =============================================================================

class _KartuDaftar extends StatelessWidget {
  final String judul;
  final String teksAksi;
  final VoidCallback saatAksi;
  final IconData ikonKosong;
  final String pesanKosong;
  final List<Widget> baris;

  const _KartuDaftar({
    required this.judul,
    required this.teksAksi,
    required this.saatAksi,
    required this.ikonKosong,
    required this.pesanKosong,
    required this.baris,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Sisipkan garis pemisah antar baris.
    final List<Widget> isi = [];
    for (int i = 0; i < baris.length; i++) {
      if (i > 0) {
        isi.add(const Divider(height: 1));
      }
      isi.add(baris[i]);
    }

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Judul kartu + tautan "lihat semua"
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s2,
              AppSpacing.s2,
              AppSpacing.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      judul,
                      style: tema.textTheme.titleMedium,
                    ),
                  ),
                ),
                TextButton(onPressed: saatAksi, child: Text(teksAksi)),
              ],
            ),
          ),
          const Divider(height: 1),

          if (baris.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s8),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      ikonKosong,
                      size: 36,
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Text(
                      pesanKosong,
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...isi,
        ],
      ),
    );
  }
}

class _BarisDaftar extends StatelessWidget {
  final VoidCallback saatTekan;
  final Widget awal;
  final String judul;
  final String subjudul;
  final Widget akhir;

  const _BarisDaftar({
    required this.saatTekan,
    required this.awal,
    required this.judul,
    required this.subjudul,
    required this.akhir,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: saatTekan,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s2,
          ),
          child: Row(
            children: [
              awal,
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall,
                    ),
                    Text(
                      subjudul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s2),
              akhir,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// LENCANA STATUS (ikon + teks + warna; tidak bergantung pada warna saja)
// =============================================================================

class _InfoStatus {
  final String teks;
  final IconData ikon;
  final Color warna;

  const _InfoStatus(this.teks, this.ikon, this.warna);
}

_InfoStatus _infoStatus(String status) {
  switch (status) {
    case 'menunggu':
      return const _InfoStatus('Menunggu', Icons.hourglass_empty, AppColors.warning);
    case 'dipanggil':
      return const _InfoStatus('Dipanggil', Icons.campaign_outlined, AppColors.info);
    case 'diperiksa':
      return const _InfoStatus('Diperiksa', Icons.medical_services_outlined, AppColors.info);
    case 'selesai':
      return const _InfoStatus('Selesai', Icons.check_circle_outline, AppColors.success);
    case 'batal':
      return const _InfoStatus('Batal', Icons.cancel_outlined, AppColors.danger);
    default:
      return _InfoStatus(
        status.isEmpty ? '-' : status,
        Icons.help_outline,
        AppColors.slate,
      );
  }
}

class _Lencana extends StatelessWidget {
  final String teks;
  final IconData ikon;
  final Color warna;

  const _Lencana({required this.teks, required this.ikon, required this.warna});

  @override
  Widget build(BuildContext context) {
    final bool gelap = Theme.of(context).brightness == Brightness.dark;

    // Teks digelapkan (mode terang) / dicerahkan (mode gelap) agar kontras terbaca.
    final Color warnaTeks = gelap
        ? Color.lerp(warna, Colors.white, 0.45)!
        : Color.lerp(warna, Colors.black, 0.3)!;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: gelap ? 0.2 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warnaTeks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            teks,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warnaTeks,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KOMPONEN UMUM: judul bagian, grid responsif
// =============================================================================

class _JudulBagian extends StatelessWidget {
  final String teks;

  const _JudulBagian(this.teks);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(teks, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Grid responsif berdasarkan LEBAR AREA KONTEN (bukan lebar layar), jadi tetap
/// pas ketika sidebar tampil. Setiap baris dibuat sama tinggi, dan seluruh
/// lebar dipakai penuh (tanpa celah kosong di kanan; sesuai CRUD_DESIGN.md).
class _GridKartu extends StatelessWidget {
  final List<Widget> anak;
  final double lebarMinimal; // lebar terkecil satu kartu
  final int kolomMaks;
  final double jarak;

  const _GridKartu({
    required this.anak,
    required this.lebarMinimal,
    this.kolomMaks = 4,
    this.jarak = AppSpacing.s4,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int kolom = ((constraints.maxWidth + jarak) / (lebarMinimal + jarak)).floor();
        if (kolom < 1) {
          kolom = 1;
        }
        if (kolom > kolomMaks) {
          kolom = kolomMaks;
        }

        final List<Widget> semuaBaris = [];

        for (int mulai = 0; mulai < anak.length; mulai += kolom) {
          final List<Widget> sel = [];

          for (int k = 0; k < kolom; k++) {
            final int indeks = mulai + k;
            if (k > 0) {
              sel.add(SizedBox(width: jarak));
            }
            // Sel kosong di baris terakhir dipertahankan agar lebar kartu seragam.
            sel.add(
              Expanded(
                child: indeks < anak.length ? anak[indeks] : const SizedBox.shrink(),
              ),
            );
          }

          if (semuaBaris.isNotEmpty) {
            semuaBaris.add(SizedBox(height: jarak));
          }
          semuaBaris.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: sel,
              ),
            ),
          );
        }

        return Column(children: semuaBaris);
      },
    );
  }
}

// =============================================================================
// KEADAAN: MEMUAT (skeleton), ERROR
// =============================================================================

/// Kerangka yang meniru bentuk halaman asli (KPI + grafik + daftar), sehingga
/// tidak ada "loncatan" tata letak saat data tiba.
class _KerangkaDashboard extends StatefulWidget {
  const _KerangkaDashboard();

  @override
  State<_KerangkaDashboard> createState() => _KerangkaDashboardState();
}

class _KerangkaDashboardState extends State<_KerangkaDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _kotak(BuildContext context, double tinggi) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.xlAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget isi = Column(
      children: [
        _GridKartu(
          lebarMinimal: 170,
          kolomMaks: 4,
          anak: [for (int i = 0; i < 8; i++) _kotak(context, 76)],
        ),
        const SizedBox(height: AppSpacing.s6),
        _GridKartu(
          lebarMinimal: 420,
          kolomMaks: 2,
          anak: [for (int i = 0; i < 4; i++) _kotak(context, 290)],
        ),
        const SizedBox(height: AppSpacing.s6),
        _GridKartu(
          lebarMinimal: 420,
          kolomMaks: 2,
          anak: [for (int i = 0; i < 2; i++) _kotak(context, 280)],
        ),
      ],
    );

    // Hormati pengaturan "kurangi animasi" milik pengguna.
    final bool tanpaAnimasi = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Memuat data dashboard',
      liveRegion: true,
      child: tanpaAnimasi
          ? isi
          : FadeTransition(
              opacity: Tween<double>(begin: 0.45, end: 1).animate(
                CurvedAnimation(parent: _kontrol, curve: Curves.easeInOut),
              ),
              child: isi,
            ),
    );
  }
}

/// Error layar penuh (saat pemuatan pertama gagal).
class _TampilanError extends StatelessWidget {
  final bool jaringan;
  final String pesan;
  final VoidCallback saatUlang;

  const _TampilanError({
    required this.jaringan,
    required this.pesan,
    required this.saatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s8),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Column(
          children: [
            Icon(
              jaringan ? Icons.wifi_off_outlined : Icons.error_outline,
              size: 48,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              'Dashboard belum dapat ditampilkan',
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s2),
            Text(pesan, textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.s6),
            FilledButton.icon(
              onPressed: saatUlang,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Banner error ringan (saat penyegaran gagal tetapi data lama masih ada).
class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback saatUlang;

  const _BannerError({required this.pesan, required this.saatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool gelap = tema.brightness == Brightness.dark;
    final Color warnaTeks = gelap
        ? Color.lerp(AppColors.danger, Colors.white, 0.45)!
        : Color.lerp(AppColors.danger, Colors.black, 0.3)!;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: gelap ? 0.2 : 0.08),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 20, color: warnaTeks),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                '$pesan Data yang tampil mungkin belum terbaru.',
                style: tema.textTheme.bodyMedium?.copyWith(color: warnaTeks),
              ),
            ),
            TextButton(onPressed: saatUlang, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU (format angka, uang, tanggal; tanpa paket tambahan)
// =============================================================================

const List<String> _namaHari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// 1250000 -> "1.250.000"
String _ribuan(int angka) {
  final String teks = angka.abs().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < teks.length; i++) {
    if (i > 0 && (teks.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(teks[i]);
  }

  return angka < 0 ? '-$hasil' : hasil.toString();
}

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double nilai) {
  return 'Rp ${_ribuan(nilai.round())}';
}

/// "Selamat pagi / siang / sore / malam" sesuai jam.
String _sapaan(DateTime waktu) {
  final int jam = waktu.hour;
  if (jam < 11) {
    return 'Selamat pagi';
  } else if (jam < 15) {
    return 'Selamat siang';
  } else if (jam < 18) {
    return 'Selamat sore';
  }
  return 'Selamat malam';
}

/// "Sabtu, 21 November 2026"
String _tanggalPanjang(DateTime t) {
  return '${_namaHari[t.weekday - 1]}, ${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

/// "21 Nov 2026"
String _tanggalPendek(DateTime t) {
  final String bulan = _namaBulan[t.month - 1].substring(0, 3);
  return '${t.day} $bulan ${t.year}';
}

/// "14.05"
String _jam(DateTime t) {
  final String jam = t.hour.toString().padLeft(2, '0');
  final String menit = t.minute.toString().padLeft(2, '0');
  return '$jam.$menit';
}

/// Ringkasan teks sebuah grafik untuk pembaca layar.
String _ringkasSeri(String nama, List<double> nilai, {bool uang = false}) {
  double total = 0;
  for (final n in nilai) {
    total = total + n;
  }
  final String teksTotal = uang ? _rupiah(total) : _ribuan(total.round());
  return '$nama. Total $teksTotal dalam ${nilai.length} hari.';
}

/// Mengubah data proporsi dari view model menjadi irisan untuk PieChartCard.
List<PieItem> _keIrisan(List<ItemProporsi> daftar) {
  final List<PieItem> hasil = [];
  for (final item in daftar) {
    hasil.add(PieItem(item.label, item.nilai));
  }
  return hasil;
}