import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/detail_transaksi_model.dart';
import '../../../models/transaksi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/transaksi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman detail Transaksi (peran Admin, HANYA BACA).
///
/// Route : AppRoutes.adminTransaksiShow  (/admin/transaksi/:id)
/// VM    : TransaksiViewModel (view_models/admin/transaksi_view_model.dart)
///
/// KONTRAK VIEW MODEL yang dipakai halaman ini (lihat catatan di bawah file):
///   TransaksiModel?             detail        // header transaksi
///   List<DetailTransaksiModel>  itemDetail    // baris detail_transaksi
///   Future<void> muatDetail(String id)
///   + dari BaseViewModel: sedangMemuat, adaError, pesanError, error
///
/// Prinsip UI/UX yang diterapkan:
///  - Konsisten : kartu, badge, warna pastel, dan format sama dengan index.dart.
///  - Hierarki visual : ringkasan (nomor, status, total) paling menonjol,
///                      lalu informasi pendukung, lalu rincian item.
///  - Visibilitas status sistem : skeleton, banner "dibatalkan", error + coba lagi,
///                      tombol Salin memberi umpan balik toast.
///  - Kontrol & kebebasan pengguna : tombol Kembali selalu ada.
///  - Tidak bergantung warna saja : badge = warna + ikon + teks.
///  - Responsif : info 2 kolom di layar lebar, 1 kolom di layar sempit;
///                rincian item berupa tabel (>= 768 px) atau daftar (< 768 px).
class AdminTransaksiShow extends StatelessWidget {
  final String id;

  const AdminTransaksiShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini karena router tidak menyediakannya.
    return ChangeNotifierProvider<TransaksiViewModel>(
      create: (_) => TransaksiViewModel()..muatDetail(id),
      child: _IsiHalaman(id: id),
    );
  }
}

// =============================================================================
// WARNA PASTEL & FORMAT (sama dengan index.dart agar konsisten)
// =============================================================================

class _Pastel {
  final Color latar;
  final Color ikon;
  final Color teks;
  const _Pastel(this.latar, this.ikon, this.teks);
}

const _Pastel _biru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7), Color(0xFF075985));
const _Pastel _hijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669), Color(0xFF065F46));
const _Pastel _kuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706), Color(0xFF92400E));
const _Pastel _merah = _Pastel(Color(0xFFFEE2E2), Color(0xFFDC2626), Color(0xFF991B1B));
const _Pastel _ungu = _Pastel(Color(0xFFEDE9FE), Color(0xFF7C3AED), Color(0xFF5B21B6));
const _Pastel _abu = _Pastel(Color(0xFFF1F5F9), Color(0xFF64748B), Color(0xFF334155));

final _Pastel _pink = _Pastel(
  AppColors.pink[100]!,
  AppColors.pink[600]!,
  AppColors.pink[900]!,
);

/// 1500000 -> "Rp 1.500.000"
String _rupiah(num nilai) {
  final String angka = nilai.round().abs().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    if (i > 0 && (angka.length - i) % 3 == 0) {
      hasil.write('.');
    }
    hasil.write(angka[i]);
  }
  final String tanda = nilai < 0 ? '-' : '';
  return '${tanda}Rp $hasil';
}

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');

/// "21 November 2026, 14:30"
String _waktuLengkap(DateTime waktu) {
  final DateTime w = waktu.toLocal();
  return '${w.day} ${_namaBulan[w.month - 1]} ${w.year}, ${_dua(w.hour)}:${_dua(w.minute)}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class _IsiHalaman extends StatelessWidget {
  final String id;

  const _IsiHalaman({required this.id});

  void _kembali(BuildContext context) {
    context.go(AppRoutes.adminTransaksi);
  }

  @override
  Widget build(BuildContext context) {
    final TransaksiViewModel vm = context.watch<TransaksiViewModel>();
    final TransaksiModel? data = vm.detail;

    Widget isi;
    if (vm.sedangMemuat && data == null) {
      isi = const _Skeleton();
    } else if (data == null) {
      final bool hilang = vm.error?.tidakDitemukan ?? false;
      isi = _KeadaanKosong(
        ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Transaksi tidak ditemukan' : 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Transaksi ini tidak tersedia.',
        tombol: hilang
            ? OutlinedButton.icon(
                onPressed: () => _kembali(context),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Kembali ke Daftar'),
              )
            : FilledButton.icon(
                onPressed: () => vm.muatDetail(id),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Coba Lagi'),
              ),
      );
    } else {
      isi = _Detail(data: data, item: vm.itemDetail);
    }

    return RefreshIndicator(
      onRefresh: () => vm.muatDetail(id),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BarAtas(
                saatKembali: () => _kembali(context),
                saatMuatUlang: vm.sedangMemuat ? null : () => vm.muatDetail(id),
              ),
              const SizedBox(height: AppSpacing.s6),
              // Indikator tipis saat memuat ulang (data lama tetap tampil).
              if (vm.sedangMemuat && data != null) ...[
                const LinearProgressIndicator(minHeight: 3),
                const SizedBox(height: AppSpacing.s3),
              ],
              isi,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// BAR ATAS (judul + kembali + muat ulang)
// =============================================================================

class _BarAtas extends StatelessWidget {
  final VoidCallback saatKembali;
  final VoidCallback? saatMuatUlang;

  const _BarAtas({required this.saatKembali, required this.saatMuatUlang});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar transaksi',
          onPressed: saatKembali,
          icon: const Icon(Icons.arrow_back),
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
              Text(
                'Rincian pembayaran beserta item yang dibayar (hanya lihat).',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        context.isMobile
            ? IconButton.outlined(
                tooltip: 'Muat ulang data',
                onPressed: saatMuatUlang,
                icon: const Icon(Icons.refresh),
              )
            : OutlinedButton.icon(
                onPressed: saatMuatUlang,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Muat Ulang'),
              ),
      ],
    );
  }
}

// =============================================================================
// ISI DETAIL
// =============================================================================

class _Detail extends StatelessWidget {
  final TransaksiModel data;
  final List<DetailTransaksiModel> item;

  const _Detail({required this.data, required this.item});

  @override
  Widget build(BuildContext context) {
    final bool batal = data.status == 'batal';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pemberitahuan penting ditaruh paling atas (bukan hanya warna).
        if (batal) ...[
          const _BannerBatal(),
          const SizedBox(height: AppSpacing.s4),
        ],
        _KartuRingkasan(data: data),
        const SizedBox(height: AppSpacing.s4),
        _GridInfo(data: data),
        const SizedBox(height: AppSpacing.s4),
        _KartuRincian(item: item, total: data.total),
      ],
    );
  }
}

// ---- Banner transaksi batal ----------------------------------------------------

class _BannerBatal extends StatelessWidget {
  const _BannerBatal();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: _merah.latar,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: _merah.ikon.withValues(alpha: 0.4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cancel, color: _merah.ikon),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                'Transaksi ini telah dibatalkan, sehingga tidak dihitung sebagai pendapatan.',
                style: TextStyle(color: _merah.teks, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Kartu ringkasan (header detail) -------------------------------------------

class _KartuRingkasan extends StatelessWidget {
  final TransaksiModel data;

  const _KartuRingkasan({required this.data});

  Future<void> _salin(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: data.noTransaksi));
    if (context.mounted) {
      Notifier.sukses(context, 'Nomor transaksi disalin.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;

    final Widget identitas = Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: _pink.latar,
            borderRadius: AppRadius.xlAll,
          ),
          child: Icon(Icons.receipt_long_outlined, color: _pink.ikon, size: 28),
        ),
        const SizedBox(width: AppSpacing.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      data.noTransaksi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Salin nomor transaksi',
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    onPressed: () => _salin(context),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.s2,
                runSpacing: AppSpacing.s1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Badge.status(data.status),
                  _Badge.metode(data.metodeBayar),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final Widget total = Column(
      crossAxisAlignment: sempit ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text('Total Pembayaran', style: tema.textTheme.bodySmall),
        const SizedBox(height: 2),
        Text(
          _rupiah(data.total),
          style: tema.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            decoration: data.status == 'batal' ? TextDecoration.lineThrough : null,
          ),
        ),
      ],
    );

    return _Bingkai(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s5),
        child: sempit
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identitas,
                  const SizedBox(height: AppSpacing.s4),
                  const Divider(),
                  const SizedBox(height: AppSpacing.s4),
                  total,
                ],
              )
            : Row(
                children: [
                  Expanded(child: identitas),
                  const SizedBox(width: AppSpacing.s6),
                  total,
                ],
              ),
      ),
    );
  }
}

// ---- Grid informasi (2 kolom di layar lebar) --------------------------------------

class _GridInfo extends StatelessWidget {
  final TransaksiModel data;

  const _GridInfo({required this.data});

  @override
  Widget build(BuildContext context) {
    final String? catatan = data.catatan;

    final Widget pembayaran = _KartuInfo(
      judul: 'Informasi Pembayaran',
      ikon: Icons.payments_outlined,
      baris: [
        _BarisInfo('Metode bayar', _Badge.metode(data.metodeBayar)),
        _BarisInfo('Waktu bayar', Text(_waktuLengkap(data.waktuBayar))),
        _BarisInfo('Dicatat oleh', Text('Kasir #${data.dicatatOleh}')),
        _BarisInfo(
          'Catatan',
          Text(
            (catatan == null || catatan.isEmpty) ? '-' : catatan,
          ),
        ),
      ],
    );

    final Widget kunjungan = _KartuInfo(
      judul: 'Informasi Kunjungan',
      ikon: Icons.event_note_outlined,
      baris: [
        _BarisInfo('ID kunjungan', Text('#${data.kunjunganId}')),
        _BarisInfo(
          'Detail kunjungan',
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => context.go(
                AppRoutes.toAdminKunjunganShow(data.kunjunganId.toString()),
              ),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Lihat Kunjungan'),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 900) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: pembayaran),
                const SizedBox(width: AppSpacing.s4),
                Expanded(child: kunjungan),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            pembayaran,
            const SizedBox(height: AppSpacing.s4),
            kunjungan,
          ],
        );
      },
    );
  }
}

class _BarisInfo {
  final String label;
  final Widget nilai;
  const _BarisInfo(this.label, this.nilai);
}

class _KartuInfo extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final List<_BarisInfo> baris;

  const _KartuInfo({required this.judul, required this.ikon, required this.baris});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<Widget> isi = [];
    for (int i = 0; i < baris.length; i++) {
      if (i > 0) {
        isi.add(const Divider());
      }
      isi.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 2,
                child: Text(baris[i].label, style: tema.textTheme.bodySmall),
              ),
              Expanded(
                flex: 3,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DefaultTextStyle(
                    style: tema.textTheme.bodyMedium!
                        .copyWith(fontWeight: FontWeight.w500),
                    child: baris[i].nilai,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _Bingkai(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _JudulKartu(judul: judul, ikon: ikon),
            const SizedBox(height: AppSpacing.s2),
            ...isi,
          ],
        ),
      ),
    );
  }
}

// ---- Kartu rincian item ------------------------------------------------------------

// Lebar relatif kolom tabel rincian.
const int _fItem = 4;
const int _fJenis = 2;
const int _fJumlah = 1;
const int _fHarga = 2;
const int _fSubtotal = 2;

class _KartuRincian extends StatelessWidget {
  final List<DetailTransaksiModel> item;
  final num total;

  const _KartuRincian({required this.item, required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool tabel = !context.isMobile;

    Widget isi;
    if (item.isEmpty) {
      isi = const _KeadaanKosong(
        ikon: Icons.inventory_2_outlined,
        judul: 'Tidak ada rincian item',
        pesan: 'Transaksi ini belum memiliki item pembayaran.',
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tabel) const _HeaderRincian(),
          for (int i = 0; i < item.length; i++) ...[
            if (i > 0 || tabel) const Divider(),
            tabel ? _BarisRincianTabel(data: item[i]) : _BarisRincianKartu(data: item[i]),
          ],
          const Divider(),
          // Baris total: angka rata kanan sejajar kolom subtotal.
          Container(
            color: tema.colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s5,
              vertical: AppSpacing.s4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Total (${item.length} item)', style: tema.textTheme.titleSmall),
                ),
                Text(_rupiah(total), style: tema.textTheme.titleMedium),
              ],
            ),
          ),
        ],
      );
    }

    return _Bingkai(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s5,
              AppSpacing.s5,
              AppSpacing.s5,
              AppSpacing.s3,
            ),
            child: const _JudulKartu(judul: 'Rincian Item', ikon: Icons.list_alt_outlined),
          ),
          isi,
        ],
      ),
    );
  }
}

class _HeaderRincian extends StatelessWidget {
  const _HeaderRincian();

  Widget _sel(BuildContext context, String teks, int flex, {TextAlign rata = TextAlign.left}) {
    final gaya = Theme.of(context).dataTableTheme.headingTextStyle;
    return Expanded(
      flex: flex,
      child: Text(teks.toUpperCase(), textAlign: rata, style: gaya),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s5,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          _sel(context, 'Nama Item', _fItem),
          _sel(context, 'Jenis', _fJenis),
          _sel(context, 'Jumlah', _fJumlah, rata: TextAlign.right),
          _sel(context, 'Harga Satuan', _fHarga, rata: TextAlign.right),
          _sel(context, 'Subtotal', _fSubtotal, rata: TextAlign.right),
        ],
      ),
    );
  }
}

class _BarisRincianTabel extends StatelessWidget {
  final DetailTransaksiModel data;

  const _BarisRincianTabel({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s5,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          Expanded(
            flex: _fItem,
            child: Text(data.namaItem, style: tema.textTheme.titleSmall),
          ),
          Expanded(
            flex: _fJenis,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _Badge.jenis(data.jenisItem),
            ),
          ),
          Expanded(
            flex: _fJumlah,
            child: Text('${data.jumlah}', textAlign: TextAlign.right),
          ),
          Expanded(
            flex: _fHarga,
            child: Text(_rupiah(data.hargaSatuan), textAlign: TextAlign.right),
          ),
          Expanded(
            flex: _fSubtotal,
            child: Text(
              _rupiah(data.subtotal),
              textAlign: TextAlign.right,
              style: tema.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarisRincianKartu extends StatelessWidget {
  final DetailTransaksiModel data;

  const _BarisRincianKartu({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.namaItem}, ${data.jumlah} kali ${_rupiah(data.hargaSatuan)}, '
          'subtotal ${_rupiah(data.subtotal)}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(data.namaItem, style: tema.textTheme.titleSmall)),
                  const SizedBox(width: AppSpacing.s2),
                  _Badge.jenis(data.jenisItem),
                ],
              ),
              const SizedBox(height: AppSpacing.s2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${data.jumlah} x ${_rupiah(data.hargaSatuan)}',
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
                  Text(_rupiah(data.subtotal), style: tema.textTheme.titleSmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KOMPONEN UMUM
// =============================================================================

/// Bingkai kartu putih: rounded-xl + border + shadow-sm.
class _Bingkai extends StatelessWidget {
  final Widget child;

  const _Bingkai({required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _JudulKartu extends StatelessWidget {
  final String judul;
  final IconData ikon;

  const _JudulKartu({required this.judul, required this.ikon});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      children: [
        Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s2),
        Semantics(
          header: true,
          child: Text(judul, style: tema.textTheme.titleMedium),
        ),
      ],
    );
  }
}

/// Badge: warna + ikon + teks (tidak hanya warna).
class _Badge extends StatelessWidget {
  final String teks;
  final IconData ikon;
  final _Pastel warna;

  const _Badge({required this.teks, required this.ikon, required this.warna});

  factory _Badge.status(String status) {
    if (status == 'lunas') {
      return const _Badge(teks: 'Lunas', ikon: Icons.check_circle, warna: _hijau);
    }
    if (status == 'batal') {
      return const _Badge(teks: 'Batal', ikon: Icons.cancel, warna: _merah);
    }
    return _Badge(teks: status, ikon: Icons.help_outline, warna: _abu);
  }

  factory _Badge.metode(String metode) {
    if (metode == 'tunai') {
      return const _Badge(teks: 'Tunai', ikon: Icons.payments_outlined, warna: _kuning);
    }
    if (metode == 'transfer') {
      return const _Badge(teks: 'Transfer', ikon: Icons.account_balance_outlined, warna: _biru);
    }
    if (metode == 'qris') {
      return const _Badge(teks: 'QRIS', ikon: Icons.qr_code_2, warna: _ungu);
    }
    return _Badge(teks: metode, ikon: Icons.help_outline, warna: _abu);
  }

  factory _Badge.jenis(String jenis) {
    if (jenis == 'layanan') {
      return const _Badge(teks: 'Layanan', ikon: Icons.medical_services_outlined, warna: _biru);
    }
    if (jenis == 'obat') {
      return const _Badge(teks: 'Obat', ikon: Icons.medication_outlined, warna: _hijau);
    }
    if (jenis == 'imunisasi') {
      return const _Badge(teks: 'Imunisasi', ikon: Icons.vaccines_outlined, warna: _ungu);
    }
    if (jenis == 'kb') {
      return _Badge(teks: 'KB', ikon: Icons.family_restroom_outlined, warna: _pink);
    }
    return _Badge(teks: jenis, ikon: Icons.help_outline, warna: _abu);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 4),
      decoration: BoxDecoration(
        color: warna.latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna.ikon),
          const SizedBox(width: AppSpacing.s1),
          Text(
            teks,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warna.teks,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget? tombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.tombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Padding(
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
                    color: tema.colorScheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 32, color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.s1),
                Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
                if (tombol != null) ...[
                  const SizedBox(height: AppSpacing.s4),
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

/// Skeleton: bentuknya mengikuti halaman asli (ringkasan, info, rincian).
class _Skeleton extends StatefulWidget {
  const _Skeleton();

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

  Widget _kotak(BuildContext context, {double? lebar, double tinggi = 14}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
      ),
    );
  }

  Widget _kartu(BuildContext context, double tinggi) {
    return _Bingkai(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s5),
        child: SizedBox(
          height: tinggi,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _kotak(context, lebar: 160, tinggi: 18),
              const SizedBox(height: AppSpacing.s4),
              _kotak(context),
              const SizedBox(height: AppSpacing.s3),
              _kotak(context),
              const SizedBox(height: AppSpacing.s3),
              _kotak(context, lebar: 200),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat detail transaksi',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kartu(context, 72),
              const SizedBox(height: AppSpacing.s4),
              _kartu(context, 140),
              const SizedBox(height: AppSpacing.s4),
              _kartu(context, 180),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// CATATAN UNTUK TransaksiViewModel (admin), TransaksiModel, DetailTransaksiModel
// =============================================================================
//
// Tambahkan ke TransaksiViewModel yang sama dengan index.dart:
//
//   TransaksiModel? detail;
//   List<DetailTransaksiModel> itemDetail = [];
//
//   Future<void> muatDetail(String id) async {
//     await jalankan(() async {
//       // GET /admin/transaksi/{id} -> {"data": {..., "detail": [ ... ]}}
//       final hasil = await _service.ambilSatu(id);
//       detail = hasil.transaksi;
//       itemDetail = hasil.item;
//     });
//   }
//
// Field yang dibaca halaman ini (cocok dengan tabel `transaksi` & `detail_transaksi`):
//   TransaksiModel:        int id; String noTransaksi; int kunjunganId; int dicatatOleh;
//                          String metodeBayar; String status; num total;
//                          DateTime waktuBayar; String? catatan;
//   DetailTransaksiModel:  String jenisItem; String namaItem; int jumlah;
//                          num hargaSatuan; num subtotal;