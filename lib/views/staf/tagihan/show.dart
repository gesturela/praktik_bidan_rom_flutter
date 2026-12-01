import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/tagihan_view_model.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL
// =============================================================================
//
// StafTagihanViewModel (extends BaseViewModel) diasumsikan punya:
//
//   Map<String, dynamic>? tagihan          // satu tagihan yang dibuka
//   Future<bool> muatDetail(String id)     // GET /staf/tagihan/{kunjungan}
//                                          // (pakai jalankan() dari BaseViewModel)
//
// Tagihan = kunjungan yang menunggu pembayaran. Tidak ada model tagihan,
// jadi datanya JSON mentah (pola yang sama dengan staf/transaksi/create.dart).
// [id] pada route = id kunjungan. Kunci JSON yang dibaca (semua opsional
// kecuali id; yang kosong ditampilkan "-"):
//
//   id, no_antrian, nama_pasien, tanggal, status (status kunjungan),
//   total, transaksi_id (diisi bila sudah dibayar),
//   rincian: [ { jenis_item, nama_item, jumlah, harga_satuan, subtotal } ]
//
// Bila nama di VM / JSON Anda berbeda, ubah di bagian bertanda [SESUAIKAN]
// dan di _DataTagihan.dariMap.
// =============================================================================

/// Halaman detail tagihan (peran Staf). Route: AppRoutes.stafTagihanShow.
///
/// Read-only. Satu-satunya aksi utama: "Bayar Sekarang" -> form transaksi
/// dengan tagihan ini sudah terpilih.
class StafTagihanShow extends StatelessWidget {
  final String id;

  const StafTagihanShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StafTagihanViewModel>( // [SESUAIKAN]
      create: (_) => StafTagihanViewModel(),
      child: _HalamanDetail(id: id),
    );
  }
}

// =============================================================================
// HALAMAN
// =============================================================================

class _HalamanDetail extends StatefulWidget {
  final String id;

  const _HalamanDetail({required this.id});

  @override
  State<_HalamanDetail> createState() => _HalamanDetailState();
}

class _HalamanDetailState extends State<_HalamanDetail> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _HalamanDetail lama) {
    super.didUpdateWidget(lama);
    // Pindah ke tagihan lain pada halaman yang sama -> muat ulang.
    if (lama.id != widget.id) {
      _muat();
    }
  }

  Future<bool> _muat() {
    return context.read<StafTagihanViewModel>().muatDetail(widget.id); // [SESUAIKAN]
  }

  void _kembali() => context.go(AppRoutes.stafTagihan);

  void _bayar(_DataTagihan d) {
    context.go(AppRoutes.toStafTransaksiCreate(kunjunganId: d.id));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StafTagihanViewModel>();
    final Map<String, dynamic>? mentah = vm.tagihan; // [SESUAIKAN]
    final _DataTagihan? d = mentah == null ? null : _DataTagihan.dariMap(mentah);
    final bool desktop = context.isDesktop;

    Widget isi;
    if (d == null && vm.sedangMemuat) {
      isi = _Skeleton(desktop: desktop);
    } else if (d == null && vm.error?.tidakDitemukan == true) {
      isi = _KeadaanKosong(
        ikon: Icons.search_off_outlined,
        judul: 'Tagihan tidak ditemukan',
        pesan: 'Tagihan mungkin sudah dibayar, dibatalkan, atau alamatnya keliru.',
        label: 'Kembali ke daftar',
        ikonTombol: Icons.arrow_back,
        onTekan: _kembali,
      );
    } else if (d == null && vm.adaError) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTekan: _muat,
      );
    } else if (d == null) {
      isi = const SizedBox.shrink();
    } else {
      isi = _Konten(d: d, desktop: desktop);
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
                d: d,
                onKembali: _kembali,
                onBayar: d == null || d.sudahDibayar ? null : () => _bayar(d),
                onLihatTransaksi: d == null || !d.sudahDibayar
                    ? null
                    : () => context.go(
                          AppRoutes.toStafTransaksiShow(d.transaksiId!),
                        ),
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
// DATA TAMPILAN (JSON dibaca di satu tempat saja)
// =============================================================================

class _Item {
  final String jenis;
  final String nama;
  final int jumlah;
  final double harga;
  final double subtotal;

  const _Item({
    required this.jenis,
    required this.nama,
    required this.jumlah,
    required this.harga,
    required this.subtotal,
  });
}

class _DataTagihan {
  final String id;
  final String noAntrian;
  final String pasien;
  final String tanggal;
  final String status;
  final String? transaksiId;
  final List<_Item> rincian;
  final double total;

  const _DataTagihan({
    required this.id,
    required this.noAntrian,
    required this.pasien,
    required this.tanggal,
    required this.status,
    required this.transaksiId,
    required this.rincian,
    required this.total,
  });

  bool get sudahDibayar => transaksiId != null;

  factory _DataTagihan.dariMap(Map<String, dynamic> m) {
    final List<_Item> rincian = [];
    final dynamic mentah = m['rincian'];
    if (mentah is List) {
      for (final item in mentah) {
        if (item is Map) {
          final int jumlah = _keInt(item['jumlah'], 1);
          final double harga = _keDouble(item['harga_satuan']);
          double subtotal = _keDouble(item['subtotal']);
          if (subtotal == 0) {
            subtotal = jumlah * harga;
          }
          rincian.add(_Item(
            jenis: '${item['jenis_item'] ?? 'layanan'}',
            nama: '${item['nama_item'] ?? '-'}',
            jumlah: jumlah,
            harga: harga,
            subtotal: subtotal,
          ));
        }
      }
    }

    // Total: pakai dari server; bila kosong, jumlahkan rincian.
    double total = _keDouble(m['total']);
    if (total == 0) {
      for (final i in rincian) {
        total += i.subtotal;
      }
    }

    final dynamic trx = m['transaksi_id'];

    return _DataTagihan(
      id: '${m['id']}',
      noAntrian: '${m['no_antrian'] ?? '-'}',
      pasien: '${m['nama_pasien'] ?? 'Pasien'}',
      tanggal: '${m['tanggal'] ?? ''}',
      status: '${m['status'] ?? ''}',
      transaksiId: trx == null ? null : '$trx',
      rincian: rincian,
      total: total,
    );
  }
}

// =============================================================================
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final _DataTagihan? d;
  final VoidCallback onKembali;
  final VoidCallback? onBayar;
  final VoidCallback? onLihatTransaksi;

  const _Header({
    required this.d,
    required this.onKembali,
    required this.onBayar,
    required this.onLihatTransaksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar tagihan',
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
                child: Text('Detail Tagihan', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                d == null ? '-' : '${d!.pasien} · Antrian ${d!.noAntrian}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );

    // Satu aksi utama yang jelas; berubah sesuai kondisi tagihan.
    Widget? aksi;
    if (onBayar != null) {
      aksi = FilledButton.icon(
        onPressed: onBayar,
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Bayar Sekarang'),
      );
    } else if (onLihatTransaksi != null) {
      aksi = OutlinedButton.icon(
        onPressed: onLihatTransaksi,
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('Lihat Transaksi'),
      );
    }

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: judul),
          if (aksi != null) ...[const SizedBox(width: AppSpacing.s4), aksi],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        judul,
        if (aksi != null) ...[const SizedBox(height: AppSpacing.s3), aksi],
      ],
    );
  }
}

// =============================================================================
// KONTEN
// =============================================================================

class _Konten extends StatelessWidget {
  final _DataTagihan d;
  final bool desktop;

  const _Konten({required this.d, required this.desktop});

  @override
  Widget build(BuildContext context) {
    final Widget kiri = _KartuRincian(daftar: d.rincian, total: d.total);
    final Widget kanan = _KartuInfo(d: d);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.sudahDibayar) ...[
          const _BannerSudahDibayar(),
          const SizedBox(height: AppSpacing.s4),
        ],
        _BarisRingkasan(d: d),
        const SizedBox(height: AppSpacing.s6),
        if (desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: kiri),
              const SizedBox(width: AppSpacing.s6),
              Expanded(flex: 2, child: kanan),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [kanan, const SizedBox(height: AppSpacing.s4), kiri],
          ),
      ],
    );
  }
}

class _BannerSudahDibayar extends StatelessWidget {
  const _BannerSudahDibayar();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.10),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.success),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_outline, color: AppColors.success),
            SizedBox(width: AppSpacing.s3),
            Expanded(child: Text('Tagihan ini sudah dibayar.')),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU RINGKASAN (pola KPI: ikon pastel di kiri)
// -----------------------------------------------------------------------------

class _BarisRingkasan extends StatelessWidget {
  final _DataTagihan d;

  const _BarisRingkasan({required this.d});

  @override
  Widget build(BuildContext context) {
    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Tagihan',
        nilai: _rupiah(d.total),
        ikon: Icons.payments_outlined,
        warna: AppColors.pink[600]!,
      ),
      _KartuKpi(
        label: 'Status',
        nilai: d.sudahDibayar ? 'Sudah dibayar' : 'Belum dibayar',
        ikon: d.sudahDibayar
            ? Icons.check_circle_outline
            : Icons.hourglass_empty_outlined,
        warna: d.sudahDibayar ? const Color(0xFF059669) : const Color(0xFFD97706),
      ),
      _KartuKpi(
        label: 'Jumlah Item',
        nilai: '${d.rincian.length}',
        ikon: Icons.list_alt_outlined,
        warna: const Color(0xFF0284C7),
      ),
      _KartuKpi(
        label: 'No. Antrian',
        nilai: d.noAntrian,
        ikon: Icons.confirmation_number_outlined,
        warna: const Color(0xFF7C3AED),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 360 ? 2 : 1);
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
  final String label;
  final String nilai;
  final IconData ikon;
  final Color warna;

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
                  color: warna.withValues(alpha: 0.14),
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
                        style: tema.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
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

// -----------------------------------------------------------------------------
// KARTU INFORMASI KUNJUNGAN
// -----------------------------------------------------------------------------

class _KartuInfo extends StatelessWidget {
  final _DataTagihan d;

  const _KartuInfo({required this.d});

  @override
  Widget build(BuildContext context) {
    return _Seksi(
      judul: 'Informasi kunjungan',
      ikon: Icons.info_outline,
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisInfo(label: 'Pasien', nilai: Text(d.pasien)),
          const Divider(),
          _BarisInfo(label: 'No. antrian', nilai: Text(d.noAntrian)),
          const Divider(),
          _BarisInfo(
            label: 'Tanggal',
            nilai: Text(d.tanggal.isEmpty ? '-' : _tanggal(d.tanggal)),
          ),
          const Divider(),
          _BarisInfo(
            label: 'Status kunjungan',
            nilai: Text(d.status.isEmpty ? '-' : _huruf(d.status)),
          ),
          const Divider(),
          _BarisInfo(
            label: 'Kunjungan',
            nilai: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: () =>
                    context.go(AppRoutes.toStafKunjunganShow(d.id)),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text('Kunjungan #${d.id}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  final String label;
  final Widget nilai;

  const _BarisInfo({required this.label, required this.nilai});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: tema.textTheme.bodySmall),
          ),
          Expanded(child: nilai),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// KARTU RINCIAN ITEM
// -----------------------------------------------------------------------------

class _KartuRincian extends StatelessWidget {
  final List<_Item> daftar;
  final double total;

  const _KartuRincian({required this.daftar, required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (daftar.isEmpty) {
      isi = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s6),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 32,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s2),
            Text('Belum ada item yang ditagihkan.', style: tema.textTheme.bodySmall),
          ],
        ),
      );
    } else if (context.isDesktop) {
      isi = _TabelRincian(daftar: daftar);
    } else {
      isi = _DaftarRincian(daftar: daftar);
    }

    return _Seksi(
      judul: 'Rincian tagihan',
      ikon: Icons.receipt_long_outlined,
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          const Divider(),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s3),
            child: Row(
              children: [
                Expanded(child: Text('Total', style: tema.textTheme.titleSmall)),
                Text(_rupiah(total), style: tema.textTheme.titleLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabelRincian extends StatelessWidget {
  final List<_Item> daftar;

  const _TabelRincian({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final TextStyle? gayaHeader = tema.dataTableTheme.headingTextStyle;

    Widget sel(int flex, Widget anak) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s3),
            child: anak,
          ),
        );

    Widget header(String teks, {TextAlign rata = TextAlign.left}) =>
        Text(teks.toUpperCase(), style: gayaHeader, textAlign: rata);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: tema.colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s3,
            vertical: AppSpacing.s3,
          ),
          child: Row(
            children: [
              sel(4, header('Item')),
              sel(2, header('Jenis')),
              sel(1, header('Jml', rata: TextAlign.right)),
              sel(2, header('Harga', rata: TextAlign.right)),
              Expanded(flex: 2, child: header('Subtotal', rata: TextAlign.right)),
            ],
          ),
        ),
        for (int i = 0; i < daftar.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s3,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                sel(
                  4,
                  Text(
                    daftar[i].nama,
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                sel(
                  2,
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _BadgeJenis(jenis: daftar[i].jenis),
                  ),
                ),
                sel(1, Text('${daftar[i].jumlah}', textAlign: TextAlign.right)),
                sel(
                  2,
                  Text(_rupiah(daftar[i].harga), textAlign: TextAlign.right),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _rupiah(daftar[i].subtotal),
                    textAlign: TextAlign.right,
                    style: tema.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

class _DaftarRincian extends StatelessWidget {
  final List<_Item> daftar;

  const _DaftarRincian({required this.daftar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      children: [
        for (int i = 0; i < daftar.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        daftar[i].nama,
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      _BadgeJenis(jenis: daftar[i].jenis),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        '${daftar[i].jumlah} × ${_rupiah(daftar[i].harga)}',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Text(_rupiah(daftar[i].subtotal), style: tema.textTheme.titleSmall),
              ],
            ),
          ),
          if (i < daftar.length - 1) const Divider(),
        ],
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// BADGE JENIS ITEM (ikon + teks, tidak bergantung warna saja)
// -----------------------------------------------------------------------------

class _BadgeJenis extends StatelessWidget {
  final String jenis;

  const _BadgeJenis({required this.jenis});

  @override
  Widget build(BuildContext context) {
    IconData ikon = Icons.medical_services_outlined;
    String teks = 'Layanan';
    Color warna = AppColors.info;

    switch (jenis.toLowerCase()) {
      case 'obat':
        ikon = Icons.medication_outlined;
        teks = 'Obat';
        warna = AppColors.success;
        break;
      case 'imunisasi':
        ikon = Icons.vaccines_outlined;
        teks = 'Imunisasi';
        warna = AppColors.warning;
        break;
      case 'kb':
        ikon = Icons.family_restroom_outlined;
        teks = 'KB';
        warna = AppColors.pink[600]!;
        break;
    }

    return Semantics(
      label: 'Jenis item $teks',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s2,
            vertical: AppSpacing.s1,
          ),
          decoration: BoxDecoration(
            color: warna.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(ikon, size: 14, color: warna),
              const SizedBox(width: AppSpacing.s1),
              Text(
                teks,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: warna,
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
// KARTU SEKSI, KEADAAN KOSONG, SKELETON
// =============================================================================

class _Seksi extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget anak;

  const _Seksi({required this.judul, required this.ikon, required this.anak});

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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(ikon, size: 20, color: tema.colorScheme.primary),
              const SizedBox(width: AppSpacing.s2),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(judul, style: tema.textTheme.titleMedium),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s3),
          anak,
        ],
      ),
    );
  }
}

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String label;
  final IconData ikonTombol;
  final VoidCallback onTekan;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.label,
    required this.ikonTombol,
    required this.onTekan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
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
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  ikon,
                  size: 36,
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTekan,
                icon: Icon(ikonTombol),
                label: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Skeleton extends StatefulWidget {
  final bool desktop;

  const _Skeleton({required this.desktop});

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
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

  Widget _kotak(double tinggi) {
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
    final Widget ringkasan = Row(
      children: [
        for (int i = 0; i < (widget.desktop ? 4 : 2); i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.s4),
          Expanded(child: _kotak(80)),
        ],
      ],
    );

    final Widget kiri = _kotak(300);
    final Widget kanan = _kotak(300);

    return Semantics(
      label: 'Memuat detail tagihan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(
            children: [
              ringkasan,
              const SizedBox(height: AppSpacing.s6),
              if (widget.desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: kiri),
                    const SizedBox(width: AppSpacing.s6),
                    Expanded(flex: 2, child: kanan),
                  ],
                )
              else
                Column(
                  children: [kanan, const SizedBox(height: AppSpacing.s4), kiri],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

double _keDouble(dynamic nilai) {
  if (nilai is num) {
    return nilai.toDouble();
  }
  if (nilai is String) {
    return double.tryParse(nilai) ?? 0;
  }
  return 0;
}

int _keInt(dynamic nilai, int cadangan) {
  if (nilai is num) {
    return nilai.toInt();
  }
  if (nilai is String) {
    return int.tryParse(nilai) ?? cadangan;
  }
  return cadangan;
}

/// 1250000 -> "Rp 1.250.000"
String _rupiah(double angka) {
  final String digit = angka.round().abs().toString();
  final StringBuffer hasil = StringBuffer();

  for (int i = 0; i < digit.length; i++) {
    final int sisa = digit.length - i;
    hasil.write(digit[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }

  return '${angka < 0 ? '-' : ''}Rp $hasil';
}

/// "2026-12-02" -> "02 Des 2026". Gagal diparse -> teks asli.
String _tanggal(String nilai) {
  final DateTime? w = DateTime.tryParse(nilai);
  if (w == null) {
    return nilai;
  }

  const List<String> bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  final String hari = w.day.toString().padLeft(2, '0');

  return '$hari ${bulan[w.month - 1]} ${w.year}';
}

/// "selesai" -> "Selesai"
String _huruf(String teks) {
  if (teks.isEmpty) {
    return teks;
  }
  return teks[0].toUpperCase() + teks.substring(1);
}