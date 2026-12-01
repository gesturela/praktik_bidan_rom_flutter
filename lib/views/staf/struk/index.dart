import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:super_clipboard/super_clipboard.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../services/staf/struk_service.dart';
import '../../../view_models/staf/struk_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN STRUK PEMBAYARAN (STAF)
// =============================================================================
//
// Route : AppRoutes.stafStruk  ->  /staf/struk?transaksi_id=
// Layout: dibungkus ShellRoute staf (AppBar & sidebar dari StafLayout),
//         sehingga halaman ini TIDAK membuat Scaffold sendiri.
//
// DATA DARI VIEW MODEL
// ---------------------------------------------------------------
//   StrukViewModel (lib/view_models/staf/struk_view_model.dart):
//     vm.struk?.transaksi  -> TransaksiModel
//     vm.struk?.detail     -> List<DetailTransaksiModel>
//     vm.struk?.kunjungan  -> KunjunganModel?   (no_antrian)
//     vm.struk?.pasien     -> PasienModel?      (nama)
//     vm.struk?.kasir      -> PenggunaModel?    (nama)
//   Satu-satunya tempat yang membaca properti model adalah
//   _StrukData.dariHasil di bagian bawah file ini.
//
// PRINSIP UI/UX YANG DITERAPKAN
// ---------------------------------------------------------------
//  1. Visibility of system status : skeleton saat memuat, state error + coba
//                                   lagi, state kosong, toast saat menyalin.
//  2. Konsistensi                 : header, kartu KPI berikon pastel di kiri,
//                                   kartu berborder xl, token AppTheme
//                                   (CRUD_DESIGN.md).
//  3. Full-width & responsif      : konten mengisi seluruh area kerja; grid
//                                   4 / 2 / 1 kolom; 2 kolom (info+item |
//                                   pratinjau) di layar lebar.
//  4. Hierarki visual             : judul -> KPI -> info -> tabel -> pratinjau.
//  5. Aksesibilitas               : status tidak hanya warna (ikon + teks),
//                                   kontras teks lencana 700, target sentuh
//                                   >= 44 dp, Semantics & tooltip.
//  6. Error prevention            : banner tegas bila transaksi dibatalkan.
//  7. Recognition over recall     : ikon + label untuk jenis item & metode.
// =============================================================================

class StafStrukIndex extends StatefulWidget {
  /// Dari query `transaksi_id` (lihat app_router.dart).
  final String? id;

  const StafStrukIndex({super.key, this.id});

  @override
  State<StafStrukIndex> createState() => _StafStrukIndexState();
}

class _StafStrukIndexState extends State<StafStrukIndex> {
  late final StrukViewModel _vm;

  /// Kunci untuk memotret kertas struk menjadi gambar (salin / cetak).
  final GlobalKey _kunciKertas = GlobalKey();
  bool _memproses = false;

  bool get _adaId => widget.id != null && widget.id!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _vm = StrukViewModel();
    _muat();
  }

  @override
  void didUpdateWidget(covariant StafStrukIndex lama) {
    super.didUpdateWidget(lama);
    if (lama.id != widget.id) {
      // Jangan memanggil notifyListeners saat fase build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _muat();
        }
      });
    }
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _muat() {
    if (_adaId) {
      _vm.muat(widget.id!.trim());
    }
  }

  /// Memotret kertas struk -> PNG (resolusi 3x agar tajam saat dicetak).
  Future<_GambarStruk?> _ambilGambar() async {
    final BuildContext? ctx = _kunciKertas.currentContext;
    if (ctx == null) {
      return null;
    }
    final RenderObject? ro = ctx.findRenderObject();
    if (ro is! RenderRepaintBoundary) {
      return null;
    }
    final ui.Image gambar = await ro.toImage(pixelRatio: 3);
    final ByteData? data = await gambar.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      return null;
    }
    return _GambarStruk(
      bytes: data.buffer.asUint8List(),
      lebar: gambar.width.toDouble(),
      tinggi: gambar.height.toDouble(),
    );
  }

  /// Menyalin gambar struk ke clipboard (bisa ditempel di WhatsApp, Word, dll).
  Future<void> _salinGambar() async {
    if (_memproses) {
      return;
    }
    setState(() => _memproses = true);
    try {
      final _GambarStruk? g = await _ambilGambar();
      if (g == null) {
        if (mounted) {
          Notifier.gagal(context, 'Struk belum siap disalin. Coba lagi.');
        }
        return;
      }
      final DataWriterItem item = DataWriterItem();
      item.add(Formats.png(g.bytes));
      // super_clipboard 0.8.x: ClipboardWriter (0.9.x memakai SystemClipboard).
      await ClipboardWriter.instance.write([item]);
      if (mounted) {
        Notifier.sukses(context, 'Gambar struk disalin. Tempel dengan Ctrl+V.');
      }
    } catch (e) {
      debugPrint('Gagal menyalin gambar struk: $e');
      if (mounted) {
        Notifier.gagal(context, 'Gagal menyalin gambar struk.');
      }
    } finally {
      if (mounted) {
        setState(() => _memproses = false);
      }
    }
  }

  /// Membuka dialog cetak (pilih printer / simpan PDF). Ukuran kertas
  /// struk thermal 80 mm; tinggi menyesuaikan isi.
  Future<void> _cetak(_StrukData data) async {
    if (_memproses) {
      return;
    }
    setState(() => _memproses = true);
    try {
      final _GambarStruk? g = await _ambilGambar();
      if (g == null) {
        if (mounted) {
          Notifier.gagal(context, 'Struk belum siap dicetak. Coba lagi.');
        }
        return;
      }

      const double mm = PdfPageFormat.mm;
      const double margin = 4 * mm;
      const double lebarKertas = 80 * mm;
      final double tinggiKertas =
          (lebarKertas - 2 * margin) * g.tinggi / g.lebar + 2 * margin;
      final PdfPageFormat format =
          PdfPageFormat(lebarKertas, tinggiKertas, marginAll: margin);

      final pw.MemoryImage gambar = pw.MemoryImage(g.bytes);
      final pw.Document dokumen = pw.Document();
      dokumen.addPage(
        pw.Page(
          pageFormat: format,
          build: (_) => pw.Image(gambar, fit: pw.BoxFit.fill),
        ),
      );

      await Printing.layoutPdf(
        name: 'Struk-${data.noTransaksi}',
        format: format,
        onLayout: (_) async => dokumen.save(),
      );
    } catch (e) {
      debugPrint('Gagal mencetak struk: $e');
      if (mounted) {
        Notifier.gagal(context, 'Gagal membuka dialog cetak.');
      }
    } finally {
      if (mounted) {
        setState(() => _memproses = false);
      }
    }
  }

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.stafTransaksi);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StrukViewModel>.value(
      value: _vm,
      child: SingleChildScrollView(
        child: AppContainer(
          child: Consumer<StrukViewModel>(
            builder: (context, vm, _) => _buatIsi(context, vm),
          ),
        ),
      ),
    );
  }

  Widget _buatIsi(BuildContext context, StrukViewModel vm) {
    final _StrukData? data = _adaId ? _StrukData.dariHasil(vm.struk) : null;

    Widget badan;
    if (!_adaId) {
      badan = _KeadaanKartu(
        ikon: Icons.receipt_long_outlined,
        judul: 'Belum ada transaksi dipilih',
        pesan: 'Pilih satu transaksi di daftar Transaksi, lalu tekan tombol cetak struk agar rinciannya tampil di sini.',
        labelTombol: 'Ke Daftar Transaksi',
        onTombol: () => context.go(AppRoutes.stafTransaksi),
      );
    } else if (vm.sedangMemuat && data == null) {
      badan = const _KerangkaMemuat();
    } else if (vm.adaError && data == null) {
      final e = vm.error;
      IconData ikon = Icons.error_outline;
      String judul = 'Struk gagal dimuat';
      if (e != null && e.masalahJaringan) {
        ikon = Icons.wifi_off_outlined;
        judul = 'Tidak ada koneksi';
      } else if (e != null && e.tidakDitemukan) {
        ikon = Icons.search_off_outlined;
        judul = 'Struk tidak ditemukan';
      }
      badan = _KeadaanKartu(
        ikon: ikon,
        warnaIkon: AppColors.danger,
        judul: judul,
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        labelTombol: 'Coba Lagi',
        onTombol: _muat,
      );
    } else if (data == null) {
      badan = _KeadaanKartu(
        ikon: Icons.search_off_outlined,
        judul: 'Data struk kosong',
        pesan: 'Transaksi ini belum memiliki rincian untuk ditampilkan.',
        labelTombol: 'Muat Ulang',
        onTombol: vm.muatUlang,
      );
    } else {
      badan = _IsiStruk(data: data, kunciKertas: _kunciKertas);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HeaderHalaman(
          bisaSalin: data != null,
          sibuk: _memproses,
          onKembali: _kembali,
          onSalin: () {
            if (data != null) {
              _salin(context, _teksStruk(data), 'Teks struk disalin ke papan klip.');
            }
          },
          onSalinGambar: _salinGambar,
          onCetak: () {
            if (data != null) {
              _cetak(data);
            }
          },
        ),
        const SizedBox(height: AppSpacing.s6),
        badan,
      ],
    );
  }
}

// =============================================================================
// WARNA PASTEL (sesuai CRUD_DESIGN.md bagian Kartu KPI)
// =============================================================================

class _Pastel {
  _Pastel._();

  static const skyLatar = Color(0xFFE0F2FE); // sky-100
  static const skyIkon = Color(0xFF0284C7); // sky-600
  static const skyTeks = Color(0xFF0369A1); // sky-700

  static const hijauLatar = Color(0xFFD1FAE5); // emerald-100
  static const hijauIkon = Color(0xFF059669); // emerald-600
  static const hijauTeks = Color(0xFF047857); // emerald-700

  static const kuningLatar = Color(0xFFFEF3C7); // amber-100
  static const kuningIkon = Color(0xFFD97706); // amber-600
  static const kuningTeks = Color(0xFFB45309); // amber-700

  static const merahLatar = Color(0xFFFEE2E2); // red-100
  static const merahIkon = Color(0xFFDC2626); // red-600
  static const merahTeks = Color(0xFFB91C1C); // red-700
}

// =============================================================================
// FUNGSI BANTU (format angka, tanggal, salin)
// =============================================================================

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final bool negatif = nilai < 0;
  final int sen = (nilai.abs() * 100).round();
  final int bulat = sen ~/ 100;
  final int sisa = sen % 100;

  final String digit = bulat.toString();
  final StringBuffer buf = StringBuffer();
  for (int i = 0; i < digit.length; i++) {
    final int sisaDigit = digit.length - i;
    buf.write(digit[i]);
    if (sisaDigit > 1 && sisaDigit % 3 == 1) {
      buf.write('.');
    }
  }

  String hasil = 'Rp ${buf.toString()}';
  if (sisa > 0) {
    hasil = '$hasil,${sisa.toString().padLeft(2, '0')}';
  }
  return negatif ? '-$hasil' : hasil;
}

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// "02 Des 2026, 14:30"
String _tanggalWaktu(DateTime? w) {
  if (w == null) {
    return '-';
  }
  final String tgl = w.day.toString().padLeft(2, '0');
  final String jam = w.hour.toString().padLeft(2, '0');
  final String mnt = w.minute.toString().padLeft(2, '0');
  return '$tgl ${_namaBulan[w.month - 1]} ${w.year}, $jam:$mnt';
}

Future<void> _salin(BuildContext context, String teks, String pesan) async {
  await Clipboard.setData(ClipboardData(text: teks));
  if (!context.mounted) {
    return;
  }
  Notifier.sukses(context, pesan);
}

/// Versi teks polos struk (untuk disalin / ditempel ke WhatsApp dll).
String _teksStruk(_StrukData d) {
  const String garis = '--------------------------------';
  final StringBuffer b = StringBuffer();
  b.writeln('PRAKTIK BIDAN ROM');
  b.writeln('STRUK PEMBAYARAN');
  b.writeln(garis);
  b.writeln('No. Transaksi : ${d.noTransaksi}');
  b.writeln('Tanggal       : ${_tanggalWaktu(d.waktuBayar)}');
  b.writeln('Pasien        : ${d.namaPasien}');
  b.writeln('Kasir         : ${d.namaKasir}');
  b.writeln(garis);
  for (final i in d.item) {
    b.writeln(i.nama);
    b.writeln('  ${i.jumlah} x ${_rupiah(i.harga)} = ${_rupiah(i.subtotal)}');
  }
  b.writeln(garis);
  b.writeln('TOTAL         : ${_rupiah(d.total)}');
  b.writeln('Metode bayar  : ${_labelMetode(d.metodeBayar)}');
  b.writeln('Status        : ${d.batal ? 'DIBATALKAN' : 'Lunas'}');
  b.writeln(garis);
  b.writeln('Terima kasih atas kunjungan Anda.');
  return b.toString();
}

String _labelMetode(String metode) {
  switch (metode) {
    case 'tunai':
      return 'Tunai';
    case 'transfer':
      return 'Transfer Bank';
    case 'qris':
      return 'QRIS';
    default:
      return metode.isEmpty ? '-' : metode;
  }
}

IconData _ikonMetode(String metode) {
  switch (metode) {
    case 'tunai':
      return Icons.payments_outlined;
    case 'transfer':
      return Icons.account_balance_outlined;
    case 'qris':
      return Icons.qr_code_2_outlined;
    default:
      return Icons.credit_card_outlined;
  }
}

// =============================================================================
// HEADER HALAMAN
// =============================================================================

class _HeaderHalaman extends StatelessWidget {
  final bool bisaSalin;
  final bool sibuk;
  final VoidCallback onKembali;
  final VoidCallback onSalin;
  final VoidCallback onSalinGambar;
  final VoidCallback onCetak;

  const _HeaderHalaman({
    required this.bisaSalin,
    required this.sibuk,
    required this.onKembali,
    required this.onSalin,
    required this.onSalinGambar,
    required this.onCetak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Struk Pembayaran', style: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Bukti pembayaran transaksi pasien. Periksa rincian sebelum diserahkan.',
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );

    final Widget aksi = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        OutlinedButton.icon(
          onPressed: onKembali,
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Kembali'),
        ),
        OutlinedButton.icon(
          onPressed: bisaSalin && !sibuk ? onSalin : null,
          icon: const Icon(Icons.text_snippet_outlined, size: 18),
          label: const Text('Salin Teks'),
        ),
        OutlinedButton.icon(
          onPressed: bisaSalin && !sibuk ? onSalinGambar : null,
          icon: const Icon(Icons.image_outlined, size: 18),
          label: const Text('Salin Gambar'),
        ),
        FilledButton.icon(
          onPressed: bisaSalin && !sibuk ? onCetak : null,
          icon: sibuk
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.print_outlined, size: 18),
          label: Text(sibuk ? 'Memproses…' : 'Cetak'),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, k) {
        if (k.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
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

// =============================================================================
// ISI STRUK (saat data tersedia)
// =============================================================================

class _IsiStruk extends StatelessWidget {
  final _StrukData data;
  final GlobalKey kunciKertas;

  const _IsiStruk({required this.data, required this.kunciKertas});

  @override
  Widget build(BuildContext context) {
    // ---- 4 kartu KPI: biru (total) - hijau (status) - kuning - pink (utama)
    final List<Widget> kpi = [
      _KartuKpi(
        ikon: Icons.receipt_long_outlined,
        latar: _Pastel.skyLatar,
        warnaIkon: _Pastel.skyIkon,
        label: 'Jumlah Item',
        nilai: '${data.item.length}',
      ),
      _KartuKpi(
        ikon: data.batal ? Icons.cancel_outlined : Icons.check_circle_outline,
        latar: data.batal ? _Pastel.merahLatar : _Pastel.hijauLatar,
        warnaIkon: data.batal ? _Pastel.merahIkon : _Pastel.hijauIkon,
        label: 'Status',
        nilai: data.batal ? 'Dibatalkan' : 'Lunas',
      ),
      _KartuKpi(
        ikon: _ikonMetode(data.metodeBayar),
        latar: _Pastel.kuningLatar,
        warnaIkon: _Pastel.kuningIkon,
        label: 'Metode Bayar',
        nilai: _labelMetode(data.metodeBayar),
      ),
      _KartuKpi(
        ikon: Icons.payments_outlined,
        latar: AppColors.pink[100]!,
        warnaIkon: AppColors.pink[600]!,
        label: 'Total Bayar',
        nilai: _rupiah(data.total),
      ),
    ];

    final Widget kartuInfo = _KartuInfoTransaksi(data: data);
    final Widget kartuItem = _KartuRincianItem(data: data);
    final Widget kartuPratinjau =
        _KartuPratinjau(data: data, kunciKertas: kunciKertas);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.batal) ...[
          const _BannerBatal(),
          const SizedBox(height: AppSpacing.s4),
        ],
        _GridKpi(anak: kpi),
        const SizedBox(height: AppSpacing.s4),
        LayoutBuilder(
          builder: (context, k) {
            // Layar lebar: kiri (info + item) | kanan (pratinjau struk).
            if (k.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        kartuInfo,
                        const SizedBox(height: AppSpacing.s4),
                        kartuItem,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(flex: 2, child: kartuPratinjau),
                ],
              );
            }
            // Layar sempit: ditumpuk ke bawah.
            return Column(
              children: [
                kartuInfo,
                const SizedBox(height: AppSpacing.s4),
                kartuItem,
                const SizedBox(height: AppSpacing.s4),
                kartuPratinjau,
              ],
            );
          },
        ),
      ],
    );
  }
}

// =============================================================================
// BANNER TRANSAKSI DIBATALKAN
// =============================================================================

class _BannerBatal extends StatelessWidget {
  const _BannerBatal();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.s4),
        decoration: BoxDecoration(
          color: _Pastel.merahLatar,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: const Color(0xFFFCA5A5)), // red-300
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded, color: _Pastel.merahTeks),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                'Transaksi ini sudah dibatalkan. Struk ini bukan bukti '
                'pembayaran yang sah.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: _Pastel.merahTeks,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// GRID & KARTU KPI (ikon pastel di kiri)
// =============================================================================

class _GridKpi extends StatelessWidget {
  final List<Widget> anak;

  const _GridKpi({required this.anak});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, k) {
        int kolom = 1;
        if (k.maxWidth >= 900) {
          kolom = 4;
        } else if (k.maxWidth >= 480) {
          kolom = 2;
        }
        final double lebar =
            ((k.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom).floorToDouble();

        return Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            for (final a in anak) SizedBox(width: lebar, child: a),
          ],
        );
      },
    );
  }
}

class _KartuKpi extends StatelessWidget {
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;
  final String label;
  final String nilai;

  const _KartuKpi({
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
    required this.label,
    required this.nilai,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai',
      excludeSemantics: true,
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
              decoration: BoxDecoration(color: latar, borderRadius: AppRadius.lgAll),
              child: Icon(ikon, color: warnaIkon, size: 24),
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
// KARTU PEMBUNGKUS (judul + isi)
// =============================================================================

class _Kartu extends StatelessWidget {
  final String judul;
  final Widget? aksi;
  final Widget child;
  final bool tanpaPadding;

  const _Kartu({
    required this.judul,
    required this.child,
    this.aksi,
    this.tanpaPadding = false,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(judul, style: tema.textTheme.titleMedium),
                  ),
                ),
                if (aksi != null) aksi!,
              ],
            ),
          ),
          const Divider(height: 1),
          if (tanpaPadding)
            child
          else
            Padding(padding: const EdgeInsets.all(AppSpacing.s4), child: child),
        ],
      ),
    );
  }
}

// =============================================================================
// LENCANA (BADGE)
// =============================================================================

class _Lencana extends StatelessWidget {
  final String label;
  final IconData ikon;
  final Color latar;
  final Color warna;

  const _Lencana({
    required this.label,
    required this.ikon,
    required this.latar,
    required this.warna,
  });

  /// Lencana untuk jenis item: layanan / obat / imunisasi / kb.
  factory _Lencana.jenis(String jenis) {
    switch (jenis) {
      case 'layanan':
        return const _Lencana(
          label: 'Layanan',
          ikon: Icons.medical_services_outlined,
          latar: _Pastel.skyLatar,
          warna: _Pastel.skyTeks,
        );
      case 'obat':
        return const _Lencana(
          label: 'Obat',
          ikon: Icons.medication_outlined,
          latar: _Pastel.hijauLatar,
          warna: _Pastel.hijauTeks,
        );
      case 'imunisasi':
        return const _Lencana(
          label: 'Imunisasi',
          ikon: Icons.vaccines_outlined,
          latar: _Pastel.kuningLatar,
          warna: _Pastel.kuningTeks,
        );
      case 'kb':
        return _Lencana(
          label: 'KB',
          ikon: Icons.family_restroom_outlined,
          latar: AppColors.pink[100]!,
          warna: AppColors.pink[700]!,
        );
      default:
        return _Lencana(
          label: jenis.isEmpty ? 'Lainnya' : jenis,
          ikon: Icons.label_outline,
          latar: AppColors.slate[100]!,
          warna: AppColors.slate[700]!,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 3),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.s1),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warna),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU INFORMASI TRANSAKSI
// =============================================================================

class _KartuInfoTransaksi extends StatelessWidget {
  final _StrukData data;

  const _KartuInfoTransaksi({required this.data});

  @override
  Widget build(BuildContext context) {
    final List<_Info> info = [
      _Info(
        label: 'No. Transaksi',
        nilai: data.noTransaksi,
        aksi: IconButton(
          tooltip: 'Salin nomor transaksi',
          icon: const Icon(Icons.copy_outlined, size: 18),
          onPressed: data.noTransaksi == '-'
              ? null
              : () => _salin(context, data.noTransaksi, 'Nomor transaksi disalin.'),
        ),
      ),
      _Info(label: 'Waktu Pembayaran', nilai: _tanggalWaktu(data.waktuBayar)),
      _Info(label: 'Nama Pasien', nilai: data.namaPasien),
      _Info(label: 'No. Antrian', nilai: data.noAntrian),
      _Info(label: 'Kasir', nilai: data.namaKasir),
      if (data.catatan != null && data.catatan!.trim().isNotEmpty)
        _Info(label: 'Catatan', nilai: data.catatan!, penuh: true),
    ];

    return _Kartu(
      judul: 'Informasi Transaksi',
      child: _GridInfo(info: info),
    );
  }
}

class _Info {
  final String label;
  final String nilai;
  final bool penuh;
  final Widget? aksi;

  const _Info({
    required this.label,
    required this.nilai,
    this.penuh = false,
    this.aksi,
  });
}

class _GridInfo extends StatelessWidget {
  final List<_Info> info;

  const _GridInfo({required this.info});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return LayoutBuilder(
      builder: (context, k) {
        final int kolom = k.maxWidth >= 420 ? 2 : 1;
        final double lebar =
            ((k.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom).floorToDouble();

        return Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: [
            for (final i in info)
              SizedBox(
                width: i.penuh ? k.maxWidth : lebar,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.label, style: tema.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            i.nilai,
                            style: tema.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (i.aksi != null) i.aksi!,
                      ],
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// KARTU RINCIAN ITEM (tabel di layar lebar, daftar di layar sempit)
// =============================================================================

class _KartuRincianItem extends StatelessWidget {
  final _StrukData data;

  const _KartuRincianItem({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (data.item.isEmpty) {
      isi = Padding(
        padding: const EdgeInsets.all(AppSpacing.s8),
        child: Center(
          child: Text(
            'Tidak ada rincian item pada transaksi ini.',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ),
      );
    } else {
      isi = LayoutBuilder(
        builder: (context, k) {
          if (k.maxWidth >= 560) {
            return _TabelItem(item: data.item);
          }
          return _DaftarItem(item: data.item);
        },
      );
    }

    return _Kartu(
      judul: 'Rincian Item',
      tanpaPadding: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          // ---- Footer: jumlah item (kiri) & total (kanan)
          Container(
            padding: const EdgeInsets.all(AppSpacing.s4),
            decoration: BoxDecoration(
              color: tema.colorScheme.surfaceContainerLow,
              border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Total ${data.item.length} item',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
                Text('Total  ', style: tema.textTheme.bodyMedium),
                Text(
                  _rupiah(data.total),
                  style: tema.textTheme.titleMedium
                      ?.copyWith(color: tema.colorScheme.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabelItem extends StatelessWidget {
  final List<_ItemStruk> item;

  const _TabelItem({required this.item});

  Widget _sel(Widget child, {Alignment rata = Alignment.centerLeft}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Align(alignment: rata, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color garis = tema.colorScheme.outlineVariant;
    final TextStyle gayaHeader = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: tema.colorScheme.onSurfaceVariant,
    );

    final List<TableRow> baris = [
      TableRow(
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerLow,
          border: Border(bottom: BorderSide(color: garis)),
        ),
        children: [
          _sel(Text('ITEM', style: gayaHeader)),
          _sel(Text('JENIS', style: gayaHeader)),
          _sel(Text('JML', style: gayaHeader), rata: Alignment.centerRight),
          _sel(Text('HARGA SATUAN', style: gayaHeader), rata: Alignment.centerRight),
          _sel(Text('SUBTOTAL', style: gayaHeader), rata: Alignment.centerRight),
        ],
      ),
    ];

    for (int i = 0; i < item.length; i++) {
      final _ItemStruk x = item[i];
      final bool terakhir = i == item.length - 1;

      baris.add(
        TableRow(
          decoration: BoxDecoration(
            border: terakhir ? null : Border(bottom: BorderSide(color: garis)),
          ),
          children: [
            _sel(Text(x.nama, style: tema.textTheme.bodyMedium)),
            _sel(_Lencana.jenis(x.jenis)),
            _sel(Text('${x.jumlah}', style: tema.textTheme.bodyMedium),
                rata: Alignment.centerRight),
            _sel(Text(_rupiah(x.harga), style: tema.textTheme.bodyMedium),
                rata: Alignment.centerRight),
            _sel(
              Text(
                _rupiah(x.subtotal),
                style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              rata: Alignment.centerRight,
            ),
          ],
        ),
      );
    }

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FlexColumnWidth(4),
        1: FlexColumnWidth(2.2),
        2: FixedColumnWidth(64),
        3: FlexColumnWidth(2.4),
        4: FlexColumnWidth(2.4),
      },
      children: baris,
    );
  }
}

class _DaftarItem extends StatelessWidget {
  final List<_ItemStruk> item;

  const _DaftarItem({required this.item});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      children: [
        for (int i = 0; i < item.length; i++)
          Container(
            padding: const EdgeInsets.all(AppSpacing.s4),
            decoration: BoxDecoration(
              border: i == item.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: tema.colorScheme.outlineVariant)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item[i].nama,
                        style: tema.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Wrap(
                        spacing: AppSpacing.s2,
                        runSpacing: AppSpacing.s1,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Lencana.jenis(item[i].jenis),
                          Text(
                            '${item[i].jumlah} × ${_rupiah(item[i].harga)}',
                            style: tema.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Text(
                  _rupiah(item[i].subtotal),
                  style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// PRATINJAU STRUK (kertas)
// =============================================================================

class _KartuPratinjau extends StatelessWidget {
  final _StrukData data;
  final GlobalKey kunciKertas;

  const _KartuPratinjau({required this.data, required this.kunciKertas});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return _Kartu(
      judul: 'Pratinjau Struk',
      tanpaPadding: true,
      child: Container(
        width: double.infinity,
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: _KertasStruk(data: data, kunciKertas: kunciKertas),
          ),
        ),
      ),
    );
  }
}

class _KertasStruk extends StatelessWidget {
  final _StrukData data;
  final GlobalKey kunciKertas;

  const _KertasStruk({required this.data, required this.kunciKertas});

  @override
  Widget build(BuildContext context) {
    // Kertas selalu putih bertinta gelap, meniru struk asli.
    final TextStyle gaya = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Courier New', 'Courier'],
      fontSize: 12.5,
      height: 1.5,
      color: AppColors.slate[900],
    );
    final TextStyle tebal = gaya.copyWith(fontWeight: FontWeight.w700);

    final List<Widget> isi = [
      // ---- Kop
      Icon(Icons.health_and_safety_outlined, color: AppColors.pink[600], size: 28),
      const SizedBox(height: AppSpacing.s1),
      Text('PRAKTIK BIDAN ROM', style: tebal.copyWith(fontSize: 14), textAlign: TextAlign.center),
      Text('Struk Pembayaran', style: gaya, textAlign: TextAlign.center),
      const _GarisPutus(),

      // ---- Identitas transaksi
      _BarisKv(gaya: gaya, label: 'No', nilai: data.noTransaksi),
      _BarisKv(gaya: gaya, label: 'Tgl', nilai: _tanggalWaktu(data.waktuBayar)),
      _BarisKv(gaya: gaya, label: 'Pasien', nilai: data.namaPasien),
      _BarisKv(gaya: gaya, label: 'Kasir', nilai: data.namaKasir),
      const _GarisPutus(),

      // ---- Item
      if (data.item.isEmpty)
        Text('(tanpa rincian item)', style: gaya)
      else
        for (final i in data.item)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.nama, style: gaya.copyWith(fontWeight: FontWeight.w600)),
                Row(
                  children: [
                    Expanded(child: Text('${i.jumlah} x ${_rupiah(i.harga)}', style: gaya)),
                    Text(_rupiah(i.subtotal), style: gaya),
                  ],
                ),
              ],
            ),
          ),
      const _GarisPutus(),

      // ---- Total
      Row(
        children: [
          Expanded(child: Text('TOTAL', style: tebal.copyWith(fontSize: 15))),
          Text(_rupiah(data.total), style: tebal.copyWith(fontSize: 15)),
        ],
      ),
      const SizedBox(height: AppSpacing.s1),
      _BarisKv(gaya: gaya, label: 'Bayar', nilai: _labelMetode(data.metodeBayar)),
      const _GarisPutus(),

      // ---- Penutup
      Text('Terima kasih', style: tebal, textAlign: TextAlign.center),
      Text('Semoga lekas sehat', style: gaya, textAlign: TextAlign.center),
    ];

    return Semantics(
      container: true,
      label: 'Pratinjau struk pembayaran ${data.noTransaksi}',
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.slate[200]!),
          boxShadow: AppShadows.md,
        ),
        // Hanya isi kertas yang dipotret (tanpa bayangan & sudut bulat).
        child: RepaintBoundary(
          key: kunciKertas,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(AppSpacing.s5),
            child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: isi,
            ),
            // Cap diagonal bila transaksi dibatalkan.
            if (data.batal)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Transform.rotate(
                      angle: -0.45,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s3,
                          vertical: AppSpacing.s1,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.danger.withValues(alpha: 0.8),
                            width: 3,
                          ),
                          borderRadius: AppRadius.lgAll,
                        ),
                        child: Text(
                          'DIBATALKAN',
                          style: TextStyle(
                            color: AppColors.danger.withValues(alpha: 0.8),
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
          ),
        ),
      ),
    );
  }
}

class _BarisKv extends StatelessWidget {
  final TextStyle gaya;
  final String label;
  final String nilai;

  const _BarisKv({required this.gaya, required this.label, required this.nilai});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 64, child: Text(label, style: gaya)),
        Text(': ', style: gaya),
        Expanded(child: Text(nilai, style: gaya)),
      ],
    );
  }
}

/// Garis putus-putus pemisah bagian struk.
class _GarisPutus extends StatelessWidget {
  const _GarisPutus();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
      child: LayoutBuilder(
        builder: (context, k) {
          const double panjang = 5;
          const double jeda = 3;
          final int jumlah = (k.maxWidth / (panjang + jeda)).floor();
          return ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 0; i < jumlah; i++)
                  SizedBox(
                    width: panjang,
                    height: 1,
                    child: ColoredBox(color: AppColors.slate[400]!),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Hasil potret kertas struk (PNG + ukuran piksel).
class _GambarStruk {
  final Uint8List bytes;
  final double lebar;
  final double tinggi;

  const _GambarStruk({
    required this.bytes,
    required this.lebar,
    required this.tinggi,
  });
}

// =============================================================================
// STATE KOSONG / ERROR
// =============================================================================

class _KeadaanKartu extends StatelessWidget {
  final IconData ikon;
  final Color? warnaIkon;
  final String judul;
  final String pesan;
  final String labelTombol;
  final VoidCallback onTombol;

  const _KeadaanKartu({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.labelTombol,
    required this.onTombol,
    this.warnaIkon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = warnaIkon ?? tema.colorScheme.onSurfaceVariant;

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 280),
        padding: const EdgeInsets.all(AppSpacing.s8),
        decoration: BoxDecoration(
          color: tema.colorScheme.surface,
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tema.colorScheme.outlineVariant),
          boxShadow: AppShadows.sm,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(ikon, size: 32, color: warna),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                pesan,
                textAlign: TextAlign.center,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            FilledButton(onPressed: onTombol, child: Text(labelTombol)),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON LOADER (bentuknya meniru tata letak asli, lebar 100%)
// =============================================================================

class _KerangkaMemuat extends StatefulWidget {
  const _KerangkaMemuat();

  @override
  State<_KerangkaMemuat> createState() => _KerangkaMemuatState();
}

class _KerangkaMemuatState extends State<_KerangkaMemuat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol;
  late final Animation<double> _opasitas;

  @override
  void initState() {
    super.initState();
    _kontrol = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _opasitas = Tween<double>(begin: 0.45, end: 1).animate(_kontrol);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat struk',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: _opasitas,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _GridKpi(
                anak: [
                  _Kotak(tinggi: 82),
                  _Kotak(tinggi: 82),
                  _Kotak(tinggi: 82),
                  _Kotak(tinggi: 82),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              LayoutBuilder(
                builder: (context, k) {
                  if (k.maxWidth >= 900) {
                    return const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            children: [
                              _Kotak(tinggi: 170),
                              SizedBox(height: AppSpacing.s4),
                              _Kotak(tinggi: 300),
                            ],
                          ),
                        ),
                        SizedBox(width: AppSpacing.s4),
                        Expanded(flex: 2, child: _Kotak(tinggi: 486)),
                      ],
                    );
                  }
                  return const Column(
                    children: [
                      _Kotak(tinggi: 170),
                      SizedBox(height: AppSpacing.s4),
                      _Kotak(tinggi: 300),
                      SizedBox(height: AppSpacing.s4),
                      _Kotak(tinggi: 420),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Kotak extends StatelessWidget {
  final double tinggi;

  const _Kotak({required this.tinggi});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.xlAll,
      ),
    );
  }
}

// =============================================================================
// DATA TAMPILAN (dari model yang sudah ada)
// =============================================================================
//
// Hanya dipakai di file ini. Properti model dibaca lewat _baca(): bila nama
// properti model berbeda dari dugaan (camelCase atau snake_case sesuai kolom
// tabel), cukup sesuaikan closure di dariHasil. Halaman tidak crash bila ada
// properti yang tidak terbaca; nilainya menjadi '-' / 0.

class _ItemStruk {
  final String jenis; // layanan | obat | imunisasi | kb
  final String nama;
  final int jumlah;
  final double harga;
  final double subtotal;

  const _ItemStruk({
    required this.jenis,
    required this.nama,
    required this.jumlah,
    required this.harga,
    required this.subtotal,
  });
}

class _StrukData {
  final String noTransaksi;
  final String status; // lunas | batal
  final String metodeBayar; // tunai | transfer | qris
  final double total;
  final DateTime? waktuBayar;
  final String? catatan;
  final String namaPasien;
  final String noAntrian;
  final String namaKasir;
  final List<_ItemStruk> item;

  const _StrukData({
    required this.noTransaksi,
    required this.status,
    required this.metodeBayar,
    required this.total,
    required this.waktuBayar,
    required this.catatan,
    required this.namaPasien,
    required this.noAntrian,
    required this.namaKasir,
    required this.item,
  });

  bool get batal => status == 'batal';

  static _StrukData? dariHasil(StrukResult? hasil) {
    if (hasil == null) {
      return null;
    }

    final dynamic t = hasil.transaksi;

    // ---- Item (DetailTransaksiModel)
    final List<_ItemStruk> item = [];
    for (final dynamic d in hasil.detail) {
      final int jumlah =
          _angka(_baca([() => d.jumlah])).round();
      final double harga =
          _angka(_baca([() => d.hargaSatuan, () => d.harga_satuan]));
      final dynamic sub = _baca([() => d.subtotal]);

      item.add(
        _ItemStruk(
          jenis: _enumTeks(_baca([() => d.jenisItem, () => d.jenis_item])),
          nama: _pertama([_baca([() => d.namaItem, () => d.nama_item])]),
          jumlah: jumlah,
          harga: harga,
          subtotal: sub == null ? harga * jumlah : _angka(sub),
        ),
      );
    }

    // ---- Transaksi (TransaksiModel)
    double total = _angka(_baca([() => t.total]));
    if (total == 0 && item.isNotEmpty) {
      for (final i in item) {
        total += i.subtotal;
      }
    }

    final String status = _enumTeks(_baca([() => t.status]));
    final String catatan =
        _pertama([_baca([() => t.catatan])]).replaceAll(RegExp(r'^-$'), '');

    final dynamic pasien = hasil.pasien;
    final dynamic kasir = hasil.kasir;
    final dynamic kunjungan = hasil.kunjungan;

    return _StrukData(
      noTransaksi:
          _pertama([_baca([() => t.noTransaksi, () => t.no_transaksi])]),
      status: status.isEmpty ? 'lunas' : status,
      metodeBayar:
          _enumTeks(_baca([() => t.metodeBayar, () => t.metode_bayar])),
      total: total,
      waktuBayar: _waktu(_baca([() => t.waktuBayar, () => t.waktu_bayar])),
      catatan: catatan.isEmpty ? null : catatan,
      namaPasien: pasien == null ? '-' : _pertama([_baca([() => pasien.nama])]),
      noAntrian: kunjungan == null
          ? '-'
          : _pertama([_baca([() => kunjungan.noAntrian, () => kunjungan.no_antrian])]),
      namaKasir: kasir == null ? '-' : _pertama([_baca([() => kasir.nama])]),
      item: item,
    );
  }

  // ---- Pembaca nilai -------------------------------------------------------

  /// Mencoba tiap closure; mengembalikan hasil non-null pertama.
  /// Closure yang melempar (properti tidak ada) dilewati.
  static dynamic _baca(List<dynamic Function()> cara) {
    for (final c in cara) {
      try {
        final dynamic nilai = c();
        if (nilai != null) {
          return nilai;
        }
      } catch (_) {
        // coba cara berikutnya
      }
    }
    return null;
  }

  static double _angka(dynamic v) {
    if (v is num) {
      return v.toDouble();
    }
    if (v is String) {
      return double.tryParse(v) ?? 0;
    }
    return 0;
  }

  /// Jam di database adalah waktu setempat. Laravel bisa mengirimnya
  /// berakhiran 'Z' (dianggap UTC); jangan dikonversi, tampilkan apa adanya.
  static DateTime? _waktu(dynamic v) {
    DateTime? d;
    if (v is DateTime) {
      d = v;
    } else if (v is String && v.isNotEmpty) {
      d = DateTime.tryParse(v);
    }
    if (d == null) {
      return null;
    }
    return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);
  }

  /// Nilai enum / String -> huruf kecil tanpa awalan ("JenisItem.obat" -> "obat").
  static String _enumTeks(dynamic v) {
    if (v == null) {
      return '';
    }
    final String s = v.toString().trim();
    final int titik = s.lastIndexOf('.');
    return (titik >= 0 ? s.substring(titik + 1) : s).toLowerCase();
  }

  /// Nilai pertama yang tidak kosong, atau '-'.
  static String _pertama(List<dynamic> kandidat) {
    for (final k in kandidat) {
      if (k == null) {
        continue;
      }
      final String s = k.toString().trim();
      if (s.isNotEmpty) {
        return s;
      }
    }
    return '-';
  }
}