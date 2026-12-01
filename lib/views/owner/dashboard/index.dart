import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../services/owner/dashboard_service.dart';
import '../../../view_models/owner/dashboard_view_model.dart';
import '../../partials/charts.dart';

// =============================================================================
// DASHBOARD OWNER
// =============================================================================
//
// Prinsip UI/UX yang diterapkan:
//  - Hierarki visual (pola F): judul -> KPI -> grafik -> daftar ringkas.
//  - Konsistensi: header, kartu KPI (ikon pastel di kiri), warna & radius
//    mengikuti CRUD_DESIGN.md dan app_theme.dart; konten FULL WIDTH.
//  - Visibilitas status sistem: skeleton saat memuat, bar progres saat
//    menyegarkan, pesan error + tombol "Coba Lagi", empty state per panel.
//  - Kontrol pengguna: pilihan periode 7/30 hari, tarik-untuk-segarkan,
//    tombol muat ulang, tautan "Lihat semua" ke laporan.
//  - Aksesibilitas: status TIDAK hanya warna (selalu ikon + teks), kontras
//    teks aman di mode terang/gelap, target sentuh >= 44 dp, Semantics untuk
//    pembaca layar, animasi dimatikan bila "kurangi animasi" aktif.
//  - Responsif: 1 / 2 / 4 kolom KPI, grafik & panel 1 atau 2 kolom.
//
// Data berasal dari OwnerDashboardViewModel (lihat view_models/owner).

const double _batasDuaKolom = 720;

class OwnerDashboardIndex extends StatelessWidget {
  const OwnerDashboardIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini dan langsung memuat data.
    return ChangeNotifierProvider<OwnerDashboardViewModel>(
      create: (_) => OwnerDashboardViewModel()..muat(),
      child: const _IsiDashboard(),
    );
  }
}

// =============================================================================
// KERANGKA HALAMAN + PEMILIHAN STATE
// =============================================================================

class _IsiDashboard extends StatelessWidget {
  const _IsiDashboard();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<OwnerDashboardViewModel>();
    final OwnerDashboardData? data = vm.data;

    final Widget isi;
    if (data == null && vm.adaError && !vm.sedangMemuat) {
      isi = _KeadaanError(pesan: vm.pesanError ?? 'Terjadi kesalahan.', onCoba: vm.muat);
    } else if (data == null) {
      isi = const _Kerangka();
    } else {
      isi = _Konten(vm: vm, data: data);
    }

    return RefreshIndicator(
      onRefresh: vm.muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(child: isi),
      ),
    );
  }
}

// =============================================================================
// KONTEN UTAMA
// =============================================================================

class _Konten extends StatelessWidget {
  final OwnerDashboardViewModel vm;
  final OwnerDashboardData data;

  const _Konten({required this.vm, required this.data});

  @override
  Widget build(BuildContext context) {
    final int hari = vm.periode;

    final List<Widget> kartuKpi = [
      _KpiCard(
        label: 'Pendapatan Hari Ini',
        nilai: _rupiah(data.pendapatanHariIni),
        ikon: Icons.payments_outlined,
        nada: _Nada.info,
        perubahan: data.perubahanPendapatan,
      ),
      _KpiCard(
        label: 'Kunjungan Hari Ini',
        nilai: _angka(data.kunjunganHariIni),
        ikon: Icons.groups_outlined,
        nada: _Nada.sukses,
        keterangan: '${_angka(data.kunjunganSelesai)} selesai dilayani',
      ),
      _KpiCard(
        label: 'Obat Stok Menipis',
        nilai: _angka(data.jumlahObatMenipis),
        ikon: Icons.inventory_2_outlined,
        nada: data.jumlahObatMenipis > 0 ? _Nada.peringatan : _Nada.sukses,
        keterangan:
            data.jumlahObatMenipis > 0 ? 'Perlu segera direstok' : 'Semua stok aman',
      ),
      _KpiCard(
        label: 'Pasien Baru Bulan Ini',
        nilai: _angka(data.pasienBaruBulanIni),
        ikon: Icons.person_add_alt_1_outlined,
        nada: _Nada.khusus,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(),
        const SizedBox(height: AppSpacing.s4),
        _BilahPeriode(vm: vm),

        // Bar progres tipis (tinggi tetap agar layout tidak melompat).
        SizedBox(
          height: 3,
          child: vm.sedangMemuat ? const LinearProgressIndicator() : null,
        ),
        const SizedBox(height: AppSpacing.s3),

        if (vm.adaError) ...[
          _BannerError(pesan: vm.pesanError ?? '', onCoba: vm.muat),
          const SizedBox(height: AppSpacing.s4),
        ],

        // ---- Zona 1: KPI
        _GridKpi(anak: kartuKpi),
        const SizedBox(height: AppSpacing.s6),

        // ---- Zona 2: grafik (2 kolom, masing-masing 50%)
        _Baris2(
          kiri: Semantics(
            container: true,
            label: 'Grafik pendapatan $hari hari terakhir. '
                '${_ringkasTren(data.trenLabel, data.trenPendapatan, rupiah: true)}',
            child: ExcludeSemantics(
              child: LineChartCard(
                judul: 'Pendapatan $hari Hari Terakhir',
                labels: data.trenLabel,
                nilai: data.trenPendapatan,
              ),
            ),
          ),
          kanan: Semantics(
            container: true,
            label: 'Grafik kunjungan $hari hari terakhir. '
                '${_ringkasTren(data.kunjunganLabel, data.kunjunganNilai)}',
            child: ExcludeSemantics(
              child: BarChartCard(
                judul: 'Kunjungan $hari Hari Terakhir',
                labels: data.kunjunganLabel,
                nilai: data.kunjunganNilai,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
        _Baris2(
          kiri: Semantics(
            container: true,
            label: 'Grafik kunjungan per layanan. ${_ringkasKategori(data.kunjunganPerLayanan)}',
            child: ExcludeSemantics(
              child: PieChartCard(
                judul: 'Kunjungan per Layanan',
                data: _keIrisan(data.kunjunganPerLayanan),
              ),
            ),
          ),
          kanan: Semantics(
            container: true,
            label: 'Grafik metode bayar. ${_ringkasKategori(data.metodeBayar)}',
            child: ExcludeSemantics(
              child: PieChartCard(
                judul: 'Metode Pembayaran',
                data: _keIrisan(data.metodeBayar),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s6),

        // ---- Zona 3: daftar ringkas
        _Baris2(
          samaTinggi: true,
          kiri: _Panel(
            judul: 'Transaksi Terbaru',
            deskripsi: 'Pembayaran terakhir yang dicatat kasir',
            aksiPath: AppRoutes.ownerLaporanKeuanganTransaksi,
            isi: _DaftarTransaksi(daftar: data.transaksiTerbaru),
          ),
          kanan: _Panel(
            judul: 'Stok Obat Menipis',
            deskripsi: 'Obat yang perlu segera dibeli',
            aksiPath: AppRoutes.ownerLaporanObatStokMenipis,
            isi: _DaftarObat(daftar: data.obatMenipis),
          ),
        ),
        const SizedBox(height: AppSpacing.s4),
      ],
    );
  }
}

// =============================================================================
// HEADER & BILAH PERIODE
// =============================================================================

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Dashboard Owner', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Ringkasan pendapatan, kunjungan, pasien, dan stok obat. '
          '${_tanggalPanjang(DateTime.now())}',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget aksi = FilledButton.icon(
      onPressed: () => context.go(AppRoutes.ownerLaporan),
      icon: const Icon(Icons.assessment_outlined),
      label: const Text('Lihat Laporan'),
    );

    // Kiri: judul + deskripsi. Kanan: tombol aksi utama (CRUD_DESIGN.md).
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= Breakpoints.md) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: judul),
              const SizedBox(width: AppSpacing.s4),
              aksi,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [judul, const SizedBox(height: AppSpacing.s3), aksi],
        );
      },
    );
  }
}

class _BilahPeriode extends StatelessWidget {
  final OwnerDashboardViewModel vm;

  const _BilahPeriode({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final DateTime? waktu = vm.diperbaruiPada;

    return Wrap(
      spacing: AppSpacing.s3,
      runSpacing: AppSpacing.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(0, 44)),
          ),
          segments: const [
            ButtonSegment<int>(value: 7, label: Text('7 hari')),
            ButtonSegment<int>(value: 30, label: Text('30 hari')),
          ],
          selected: {vm.periode},
          // Dinonaktifkan selama memuat agar tidak terjadi permintaan ganda.
          onSelectionChanged:
              vm.sedangMemuat ? null : (pilihan) => vm.gantiPeriode(pilihan.first),
        ),
        IconButton(
          tooltip: 'Muat ulang data',
          onPressed: vm.sedangMemuat ? null : vm.muat,
          icon: const Icon(Icons.refresh),
        ),
        if (waktu != null)
          Text(
            'Diperbarui pukul ${_jam(waktu)}',
            style: tema.textTheme.bodySmall,
          ),
      ],
    );
  }
}

// =============================================================================
// KARTU KPI (ikon pastel di kiri, label di atas, angka tebal di bawah)
// =============================================================================

class _GridKpi extends StatelessWidget {
  final List<Widget> anak;

  const _GridKpi({required this.anak});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth < 480 ? 1 : (c.maxWidth < 900 ? 2 : 4);
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final item in anak) SizedBox(width: lebar, child: item),
          ],
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Nada nada;
  final double? perubahan; // persen vs kemarin (opsional)
  final String? keterangan; // baris kecil tambahan (opsional)

  const _KpiCard({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.nada,
    this.perubahan,
    this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    String? teksTambahan = keterangan;
    if (perubahan != null) {
      teksTambahan = _teksPerubahan(perubahan!);
    }

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label: $nilai${teksTambahan == null ? '' : '. $teksTambahan'}',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _warnaLatar(nada),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: _warnaIkon(context, nada), size: 24),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: tema.textTheme.bodySmall, maxLines: 2),
                  const SizedBox(height: AppSpacing.s1),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(nilai, style: tema.textTheme.headlineSmall),
                  ),
                  if (perubahan != null) ...[
                    const SizedBox(height: AppSpacing.s1),
                    _Perubahan(persen: perubahan!),
                  ] else if (keterangan != null) ...[
                    const SizedBox(height: AppSpacing.s1),
                    Text(keterangan!, style: tema.textTheme.bodySmall, maxLines: 2),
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

/// Indikator naik / turun: ikon + tanda + teks (tidak hanya warna).
class _Perubahan extends StatelessWidget {
  final double persen;

  const _Perubahan({required this.persen});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final IconData ikon;
    final Color warna;
    if (persen > 0) {
      ikon = Icons.arrow_upward;
      warna = _warnaTeks(context, _Nada.sukses);
    } else if (persen < 0) {
      ikon = Icons.arrow_downward;
      warna = _warnaTeks(context, _Nada.bahaya);
    } else {
      ikon = Icons.remove;
      warna = tema.colorScheme.onSurfaceVariant;
    }

    return Row(
      children: [
        Icon(ikon, size: 14, color: warna),
        const SizedBox(width: AppSpacing.s1),
        Flexible(
          child: Text(
            _teksPerubahan(persen),
            maxLines: 2,
            style: tema.textTheme.bodySmall
                ?.copyWith(color: warna, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// PANEL DAFTAR (Transaksi Terbaru, Stok Menipis)
// =============================================================================

class _Panel extends StatelessWidget {
  final String judul;
  final String deskripsi;
  final String aksiPath;
  final Widget isi;

  const _Panel({
    required this.judul,
    required this.deskripsi,
    required this.aksiPath,
    required this.isi,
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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        judul,
                        style: tema.textTheme.titleMedium,
                      ),
                    ),
                    Text(deskripsi, style: tema.textTheme.bodySmall),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.go(aksiPath),
                child: const Text('Lihat semua'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s2),
          const Divider(),
          isi,
        ],
      ),
    );
  }
}

class _KosongPanel extends StatelessWidget {
  final IconData ikon;
  final String pesan;

  const _KosongPanel({required this.ikon, required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 36, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s2),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _DaftarTransaksi extends StatelessWidget {
  final List<OwnerTransaksiTerbaru> daftar;

  const _DaftarTransaksi({required this.daftar});

  @override
  Widget build(BuildContext context) {
    if (daftar.isEmpty) {
      return const _KosongPanel(
        ikon: Icons.receipt_long_outlined,
        pesan: 'Belum ada transaksi.',
      );
    }

    final tema = Theme.of(context);
    final List<Widget> baris = [];

    for (int i = 0; i < daftar.length; i++) {
      final t = daftar[i];
      final bool batal = t.status == 'batal';
      final String waktu = t.waktuBayar == null ? '' : ' - ${_jam(t.waktuBayar!)}';

      if (i > 0) {
        baris.add(const Divider());
      }

      baris.add(
        Semantics(
          container: true,
          excludeSemantics: true,
          label: '${t.namaPasien}, ${t.noTransaksi}, ${_rupiah(t.total)}, '
              '${_namaMetode(t.metodeBayar)}, ${batal ? 'dibatalkan' : 'lunas'}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.namaPasien.isEmpty ? '-' : t.namaPasien,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text(
                        '${t.noTransaksi} - ${_namaMetode(t.metodeBayar)}$waktu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _rupiah(t.total),
                      style: tema.textTheme.titleSmall?.copyWith(
                        decoration: batal ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    _Badge(
                      label: batal ? 'Batal' : 'Lunas',
                      ikon: batal ? Icons.cancel_outlined : Icons.check_circle_outline,
                      nada: batal ? _Nada.bahaya : _Nada.sukses,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: baris);
  }
}

class _DaftarObat extends StatelessWidget {
  final List<OwnerObatMenipis> daftar;

  const _DaftarObat({required this.daftar});

  @override
  Widget build(BuildContext context) {
    if (daftar.isEmpty) {
      return const _KosongPanel(
        ikon: Icons.check_circle_outline,
        pesan: 'Semua stok obat aman.',
      );
    }

    final tema = Theme.of(context);
    final List<Widget> baris = [];

    for (int i = 0; i < daftar.length; i++) {
      final o = daftar[i];
      final bool habis = o.stok <= 0;
      final String satuan = o.satuan.isEmpty ? '' : ' ${o.satuan}';

      if (i > 0) {
        baris.add(const Divider());
      }

      baris.add(
        Semantics(
          container: true,
          excludeSemantics: true,
          label: '${o.namaObat}, sisa ${o.stok}$satuan, ${habis ? 'habis' : 'menipis'}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.namaObat,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text(
                        'Sisa ${_angka(o.stok)}$satuan',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                _Badge(
                  label: habis ? 'Habis' : 'Menipis',
                  ikon: habis ? Icons.error_outline : Icons.warning_amber_rounded,
                  nada: habis ? _Nada.bahaya : _Nada.peringatan,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: baris);
  }
}

/// Lencana status: ikon + teks + latar (tidak mengandalkan warna saja).
class _Badge extends StatelessWidget {
  final String label;
  final IconData ikon;
  final _Nada nada;

  const _Badge({required this.label, required this.ikon, required this.nada});

  @override
  Widget build(BuildContext context) {
    final Color teks = _warnaTeks(context, nada);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 2),
      decoration: BoxDecoration(
        color: _warnaLatar(nada),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: teks),
          const SizedBox(width: AppSpacing.s1),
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
// STATE ERROR
// =============================================================================

/// Error layar penuh (data belum pernah berhasil dimuat).
class _KeadaanError extends StatelessWidget {
  final String pesan;
  final Future<void> Function() onCoba;

  const _KeadaanError({required this.pesan, required this.onCoba});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.s12,
        horizontal: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: tema.colorScheme.error),
            const SizedBox(height: AppSpacing.s3),
            Text(
              'Dashboard gagal dimuat',
              style: tema.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s4),
            FilledButton.icon(
              onPressed: onCoba,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Error ringan: data lama tetap ditampilkan di bawahnya.
class _BannerError extends StatelessWidget {
  final String pesan;
  final Future<void> Function() onCoba;

  const _BannerError({required this.pesan, required this.onCoba});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color teks = _warnaTeks(context, _Nada.bahaya);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: _warnaLatar(_Nada.bahaya),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: teks.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: teks),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                'Gagal memperbarui data, yang tampil adalah data terakhir. $pesan',
                style: tema.textTheme.bodyMedium,
              ),
            ),
            TextButton(onPressed: onCoba, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADING (bentuknya meniru isi halaman)
// =============================================================================

class _Kerangka extends StatefulWidget {
  const _Kerangka();

  @override
  State<_Kerangka> createState() => _KerangkaState();
}

class _KerangkaState extends State<_Kerangka> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hormati pengaturan "kurangi animasi" milik pengguna.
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

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Memuat dashboard',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Blok(tinggi: 32, lebar: 240),
              const SizedBox(height: AppSpacing.s2),
              const _Blok(tinggi: 16, lebar: 360),
              const SizedBox(height: AppSpacing.s6),
              _GridKpi(
                anak: [
                  for (int i = 0; i < 4; i++) const _KerangkaKpi(),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),
              const _Baris2(kiri: _KerangkaKartu(), kanan: _KerangkaKartu()),
              const SizedBox(height: AppSpacing.s4),
              const _Baris2(kiri: _KerangkaKartu(), kanan: _KerangkaKartu()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Blok extends StatelessWidget {
  final double tinggi;
  final double? lebar;

  const _Blok({required this.tinggi, this.lebar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }
}

class _KerangkaKpi extends StatelessWidget {
  const _KerangkaKpi();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: const Row(
        children: [
          _Blok(tinggi: 48, lebar: 48),
          SizedBox(width: AppSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Blok(tinggi: 12, lebar: 90),
                SizedBox(height: AppSpacing.s2),
                _Blok(tinggi: 24, lebar: 120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KerangkaKartu extends StatelessWidget {
  const _KerangkaKartu();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Blok(tinggi: 18, lebar: 180),
          SizedBox(height: AppSpacing.s4),
          _Blok(tinggi: 240),
        ],
      ),
    );
  }
}

// =============================================================================
// TATA LETAK 2 KOLOM (50% / 50% di layar lebar, bertumpuk di layar sempit)
// =============================================================================

class _Baris2 extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;
  final bool samaTinggi;

  const _Baris2({
    required this.kiri,
    required this.kanan,
    this.samaTinggi = false,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < _batasDuaKolom) {
          return Column(
            children: [
              SizedBox(width: double.infinity, child: kiri),
              const SizedBox(height: AppSpacing.s4),
              SizedBox(width: double.infinity, child: kanan),
            ],
          );
        }

        final Widget baris = Row(
          crossAxisAlignment:
              samaTinggi ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
          children: [
            Expanded(child: kiri),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kanan),
          ],
        );

        return samaTinggi ? IntrinsicHeight(child: baris) : baris;
      },
    );
  }
}

// =============================================================================
// WARNA STATUS (kontras aman terang & gelap)
// =============================================================================

enum _Nada { info, sukses, peringatan, khusus, bahaya }

/// Latar pastel (transparan sehingga serasi di mode terang & gelap).
Color _warnaLatar(_Nada nada) {
  final Color dasar = switch (nada) {
    _Nada.info => const Color(0xFF0EA5E9),
    _Nada.sukses => const Color(0xFF10B981),
    _Nada.peringatan => const Color(0xFFF59E0B),
    _Nada.khusus => AppColors.pink[500]!,
    _Nada.bahaya => AppColors.danger,
  };
  return dasar.withValues(alpha: 0.14);
}

/// Warna ikon (kontras >= 3:1 untuk elemen non-teks).
Color _warnaIkon(BuildContext context, _Nada nada) {
  final bool gelap = Theme.of(context).brightness == Brightness.dark;
  return switch (nada) {
    _Nada.info => gelap ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
    _Nada.sukses => gelap ? const Color(0xFF6EE7B7) : const Color(0xFF059669),
    _Nada.peringatan => gelap ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
    _Nada.khusus => gelap ? AppColors.pink[300]! : AppColors.pink[600]!,
    _Nada.bahaya => gelap ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
  };
}

/// Warna teks kecil (kontras >= 4,5:1).
Color _warnaTeks(BuildContext context, _Nada nada) {
  final bool gelap = Theme.of(context).brightness == Brightness.dark;
  return switch (nada) {
    _Nada.info => gelap ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
    _Nada.sukses => gelap ? const Color(0xFF86EFAC) : const Color(0xFF15803D),
    _Nada.peringatan => gelap ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
    _Nada.khusus => gelap ? AppColors.pink[300]! : AppColors.pink[700]!,
    _Nada.bahaya => gelap ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
  };
}

// =============================================================================
// FUNGSI BANTU: FORMAT & RINGKASAN
// =============================================================================

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double nilai) {
  final String tanda = nilai < 0 ? '-' : '';
  return '${tanda}Rp ${_titik(nilai.abs().round())}';
}

String _angka(int nilai) => _titik(nilai);

String _titik(int nilai) {
  final String s = nilai.toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(s[i]);
  }
  return hasil.toString();
}

String _teksPerubahan(double persen) {
  final String angka = persen.abs().toStringAsFixed(1).replaceAll('.', ',');
  if (persen > 0) {
    return 'Naik $angka% dari kemarin';
  } else if (persen < 0) {
    return 'Turun $angka% dari kemarin';
  }
  return 'Sama seperti kemarin';
}

String _dua(int n) => n.toString().padLeft(2, '0');

String _jam(DateTime w) => '${_dua(w.hour)}.${_dua(w.minute)}';

String _tanggalPanjang(DateTime t) {
  const hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  return '${hari[t.weekday - 1]}, ${t.day} ${bulan[t.month - 1]} ${t.year}';
}

String _namaMetode(String metode) {
  if (metode == 'qris') {
    return 'QRIS';
  }
  if (metode.isEmpty) {
    return '-';
  }
  return metode[0].toUpperCase() + metode.substring(1);
}

String _potong(String teks, int maks) {
  if (teks.length <= maks) {
    return teks;
  }
  return '${teks.substring(0, maks - 1)}...';
}

/// Pie: ambil 5 terbesar, sisanya digabung "Lainnya" (palet warna ada 6).
List<PieItem> _keIrisan(List<OwnerKategori> sumber) {
  final List<OwnerKategori> urut = List<OwnerKategori>.from(sumber)
    ..sort((a, b) => b.nilai.compareTo(a.nilai));

  final List<PieItem> hasil = [];
  double lainnya = 0;

  for (int i = 0; i < urut.length; i++) {
    if (i < 5) {
      // Label dipendekkan agar legenda tidak melebihi lebar kartu.
      hasil.add(PieItem(_potong(urut[i].label, 18), urut[i].nilai));
    } else {
      lainnya += urut[i].nilai;
    }
  }
  if (lainnya > 0) {
    hasil.add(PieItem('Lainnya', lainnya));
  }
  return hasil;
}

/// Ringkasan teks grafik tren untuk pembaca layar.
String _ringkasTren(List<String> label, List<double> nilai, {bool rupiah = false}) {
  if (nilai.isEmpty) {
    return 'Belum ada data.';
  }

  double total = 0;
  int idxMaks = 0;
  for (int i = 0; i < nilai.length; i++) {
    total += nilai[i];
    if (nilai[i] > nilai[idxMaks]) {
      idxMaks = i;
    }
  }

  String f(double v) => rupiah ? _rupiah(v) : _angka(v.round());
  final String tanggalMaks = idxMaks < label.length ? label[idxMaks] : '';
  return 'Total ${f(total)}. Tertinggi ${f(nilai[idxMaks])} pada $tanggalMaks.';
}

String _ringkasKategori(List<OwnerKategori> data) {
  if (data.isEmpty) {
    return 'Belum ada data.';
  }
  return data.map((k) => '${k.label} ${_angka(k.nilai.round())}').join(', ');
}