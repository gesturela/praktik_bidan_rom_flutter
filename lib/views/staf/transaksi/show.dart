import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/detail_transaksi_model.dart';
import '../../../models/transaksi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/staf/transaksi_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
//
// StafTransaksiViewModel (extends BaseViewModel) diasumsikan punya:
//
//   TransaksiModel? transaksi              // header transaksi yang dibuka
//   List<DetailTransaksiModel> rincian     // item pembayaran (detail_transaksi)
//   String? namaPasien                     // dari relasi kunjungan -> pasien
//   String? namaKasir                      // dari relasi dicatat_oleh -> pengguna
//
//   Future<bool> muatDetail(String id)     // GET /transaksi/{id}  (pakai jalankan())
//   Future<bool> batalkan(id)              // PATCH /transaksi/{id}/batal (pakai kirim())
//
// TransaksiModel   : id, noTransaksi, kunjunganId, dicatatOleh, metodeBayar,
//                    status, total, waktuBayar, catatan
// DetailTransaksiModel : jenisItem, namaItem, jumlah, hargaSatuan, subtotal
//
// (detail_transaksi tidak punya route sendiri; dibaca bersama header transaksi.)
// Bila nama di VM / model Anda berbeda, ubah di bagian bertanda [SESUAIKAN].
// =============================================================================

/// Halaman detail transaksi (peran Staf). Route: AppRoutes.stafTransaksiShow.
///
/// Read-only: transaksi tidak bisa diedit, hanya dibatalkan.
class StafTransaksiShow extends StatelessWidget {
  final String id;

  const StafTransaksiShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StafTransaksiViewModel>( // [SESUAIKAN]
      create: (_) => StafTransaksiViewModel(),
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
    // Pindah ke transaksi lain pada halaman yang sama -> muat ulang.
    if (lama.id != widget.id) {
      _muat();
    }
  }

  Future<bool> _muat() {
    return context.read<StafTransaksiViewModel>().muatDetail(widget.id);
  }

  void _kembali() => context.go(AppRoutes.stafTransaksi);

  Future<void> _salinNomor(TransaksiModel t) async {
    await Clipboard.setData(ClipboardData(text: t.noTransaksi.toString()));
    if (!mounted) {
      return;
    }
    Notifier.info(context, 'Nomor ${t.noTransaksi} disalin.');
  }

  Future<void> _batalkan(TransaksiModel t) async {
    final vm = context.read<StafTransaksiViewModel>();

    // Pencegahan kesalahan: aksi tidak dapat diurungkan.
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Batalkan transaksi?',
      pesan: 'Transaksi ${t.noTransaksi} akan dibatalkan dan tidak dapat '
          'dikembalikan menjadi lunas.',
      teksYa: 'Ya, batalkan',
      teksTidak: 'Kembali',
      warnaYa: AppColors.danger,
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.batalkan(t.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Transaksi ${t.noTransaksi} dibatalkan.');
      _muat();
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Transaksi gagal dibatalkan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StafTransaksiViewModel>();
    final TransaksiModel? t = vm.transaksi;
    final bool desktop = context.isDesktop;

    Widget isi;
    if (t == null && vm.sedangMemuat) {
      isi = _Skeleton(desktop: desktop);
    } else if (t == null && vm.error?.tidakDitemukan == true) {
      isi = _KeadaanKosong(
        ikon: Icons.search_off_outlined,
        judul: 'Transaksi tidak ditemukan',
        pesan: 'Data mungkin sudah tidak tersedia atau alamatnya keliru.',
        label: 'Kembali ke daftar',
        ikonTombol: Icons.arrow_back,
        onTekan: _kembali,
      );
    } else if (t == null && vm.adaError) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        label: 'Coba lagi',
        ikonTombol: Icons.refresh,
        onTekan: _muat,
      );
    } else if (t == null) {
      isi = const SizedBox.shrink();
    } else {
      isi = _Konten(
        vm: vm,
        t: t,
        desktop: desktop,
        onSalin: () => _salinNomor(t),
        onBatalkan: () => _batalkan(t),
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
                t: t,
                menyimpan: vm.sedangMenyimpan,
                onKembali: _kembali,
                onSalin: t == null ? null : () => _salinNomor(t),
                onStruk: t == null
                    ? null
                    : () => context.go(
                          AppRoutes.toStafStruk(transaksiId: t.id.toString()),
                        ),
                onBatalkan: t == null ? null : () => _batalkan(t),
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
// HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final TransaksiModel? t;
  final bool menyimpan;
  final VoidCallback onKembali;
  final VoidCallback? onSalin;
  final VoidCallback? onStruk;
  final VoidCallback? onBatalkan;

  const _Header({
    required this.t,
    required this.menyimpan,
    required this.onKembali,
    required this.onSalin,
    required this.onStruk,
    required this.onBatalkan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool lunas = t != null && t!.status.toString().toLowerCase() == 'lunas';

    final Widget judul = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar transaksi',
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
                child: Text('Detail Transaksi', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      t == null ? '-' : t!.noTransaksi.toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyMedium
                          ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  if (onSalin != null)
                    IconButton(
                      tooltip: 'Salin nomor transaksi',
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy_outlined),
                      onPressed: onSalin,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final List<Widget> aksi = [
      OutlinedButton.icon(
        onPressed: onStruk,
        icon: const Icon(Icons.receipt_outlined),
        label: const Text('Lihat Struk'),
      ),
      // Aksi berbahaya: terpisah, merah, dan hanya untuk transaksi lunas.
      if (lunas)
        OutlinedButton.icon(
          onPressed: menyimpan ? null : onBatalkan,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
          icon: menyimpan
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.block),
          label: Text(menyimpan ? 'Membatalkan...' : 'Batalkan Transaksi'),
        ),
    ];

    if (context.isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: judul),
          const SizedBox(width: AppSpacing.s4),
          for (int i = 0; i < aksi.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.s3),
            aksi[i],
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        judul,
        const SizedBox(height: AppSpacing.s3),
        for (int i = 0; i < aksi.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.s2),
          aksi[i],
        ],
      ],
    );
  }
}

// =============================================================================
// KONTEN
// =============================================================================

class _Konten extends StatelessWidget {
  final StafTransaksiViewModel vm;
  final TransaksiModel t;
  final bool desktop;
  final VoidCallback onSalin;
  final VoidCallback onBatalkan;

  const _Konten({
    required this.vm,
    required this.t,
    required this.desktop,
    required this.onSalin,
    required this.onBatalkan,
  });

  @override
  Widget build(BuildContext context) {
    final bool batal = t.status.toString().toLowerCase() == 'batal';

    final Widget kiri = _KartuRincian(daftar: vm.rincian, total: _keDouble(t.total));
    final Widget kanan = _KartuInfo(vm: vm, t: t);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (batal) ...[
          const _BannerBatal(),
          const SizedBox(height: AppSpacing.s4),
        ],
        _BarisRingkasan(t: t),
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

// -----------------------------------------------------------------------------
// BANNER TRANSAKSI BATAL
// -----------------------------------------------------------------------------

class _BannerBatal extends StatelessWidget {
  const _BannerBatal();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.10),
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.danger),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.danger),
            SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                'Transaksi ini sudah dibatalkan dan tidak dapat diubah lagi.',
              ),
            ),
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
  final TransaksiModel t;

  const _BarisRingkasan({required this.t});

  @override
  Widget build(BuildContext context) {
    final bool batal = t.status.toString().toLowerCase() == 'batal';
    final String metode = t.metodeBayar.toString().toLowerCase();

    IconData ikonMetode = Icons.payments_outlined;
    String namaMetode = 'Tunai';
    if (metode == 'transfer') {
      ikonMetode = Icons.account_balance_outlined;
      namaMetode = 'Transfer';
    } else if (metode == 'qris') {
      ikonMetode = Icons.qr_code_2;
      namaMetode = 'QRIS';
    }

    final List<Widget> kartu = [
      _KartuKpi(
        label: 'Total Pembayaran',
        nilai: _rupiah(_keDouble(t.total)),
        ikon: Icons.payments_outlined,
        warna: AppColors.pink[600]!,
      ),
      _KartuKpi(
        label: 'Status',
        nilai: batal ? 'Batal' : 'Lunas',
        ikon: batal ? Icons.cancel_outlined : Icons.check_circle_outline,
        warna: batal ? AppColors.danger : const Color(0xFF059669),
      ),
      _KartuKpi(
        label: 'Metode Bayar',
        nilai: namaMetode,
        ikon: ikonMetode,
        warna: const Color(0xFF0284C7),
      ),
      _KartuKpi(
        label: 'Waktu Bayar',
        nilai: _waktu(t.waktuBayar),
        ikon: Icons.schedule_outlined,
        warna: const Color(0xFFD97706),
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
// KARTU INFORMASI TRANSAKSI
// -----------------------------------------------------------------------------

class _KartuInfo extends StatelessWidget {
  final StafTransaksiViewModel vm;
  final TransaksiModel t;

  const _KartuInfo({required this.vm, required this.t});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String? catatan = t.catatan;
    final String? pasien = vm.namaPasien;
    final String? kasir = vm.namaKasir;

    return _Seksi(
      judul: 'Informasi transaksi',
      ikon: Icons.info_outline,
      anak: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BarisInfo(label: 'No. transaksi', nilai: Text(t.noTransaksi.toString())),
          const Divider(),
          _BarisInfo(
            label: 'Pasien',
            nilai: Text(pasien == null || pasien.isEmpty ? '-' : pasien),
          ),
          const Divider(),
          _BarisInfo(
            label: 'Kunjungan',
            nilai: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 36),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: () => context.go(
                  AppRoutes.toStafKunjunganShow(t.kunjunganId.toString()),
                ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text('Kunjungan #${t.kunjunganId}'),
              ),
            ),
          ),
          const Divider(),
          _BarisInfo(
            label: 'Kasir',
            nilai: Text(
              kasir == null || kasir.isEmpty ? 'Petugas #${t.dicatatOleh}' : kasir,
            ),
          ),
          const Divider(),
          _BarisInfo(
            label: 'Catatan',
            nilai: Text(
              catatan == null || catatan.isEmpty ? '-' : catatan,
              style: (catatan == null || catatan.isEmpty)
                  ? TextStyle(color: tema.colorScheme.onSurfaceVariant)
                  : null,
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
  final List<DetailTransaksiModel> daftar;
  final double total;

  const _KartuRincian({required this.daftar, required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool desktop = context.isDesktop;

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
            Text('Rincian item tidak tersedia.', style: tema.textTheme.bodySmall),
          ],
        ),
      );
    } else if (desktop) {
      isi = _TabelRincian(daftar: daftar);
    } else {
      isi = _DaftarRincian(daftar: daftar);
    }

    return _Seksi(
      judul: 'Rincian pembayaran',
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
                Expanded(
                  child: Text('Total', style: tema.textTheme.titleSmall),
                ),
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
  final List<DetailTransaksiModel> daftar;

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
                    daftar[i].namaItem.toString(),
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                sel(
                  2,
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _BadgeJenis(jenis: daftar[i].jenisItem.toString()),
                  ),
                ),
                sel(
                  1,
                  Text('${daftar[i].jumlah}', textAlign: TextAlign.right),
                ),
                sel(
                  2,
                  Text(
                    _rupiah(_keDouble(daftar[i].hargaSatuan)),
                    textAlign: TextAlign.right,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _rupiah(_keDouble(daftar[i].subtotal)),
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
  final List<DetailTransaksiModel> daftar;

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
                        daftar[i].namaItem.toString(),
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      _BadgeJenis(jenis: daftar[i].jenisItem.toString()),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        '${daftar[i].jumlah} × ${_rupiah(_keDouble(daftar[i].hargaSatuan))}',
                        style: tema.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Text(
                  _rupiah(_keDouble(daftar[i].subtotal)),
                  style: tema.textTheme.titleSmall,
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

// -----------------------------------------------------------------------------
// BADGE JENIS ITEM (ikon + teks)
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
      label: 'Memuat detail transaksi',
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

/// DateTime / String ISO -> "02 Des 2026, 14:30". Kosong -> "-".
String _waktu(dynamic nilai) {
  DateTime? w;
  if (nilai is DateTime) {
    w = nilai;
  } else if (nilai is String) {
    w = DateTime.tryParse(nilai);
  }
  if (w == null) {
    return '-';
  }

  const List<String> bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  String dua(int n) => n.toString().padLeft(2, '0');

  return '${dua(w.day)} ${bulan[w.month - 1]} ${w.year}, ${dua(w.hour)}:${dua(w.minute)}';
}