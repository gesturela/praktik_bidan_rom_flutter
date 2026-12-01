import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pembelian_obat_view_model.dart';
import '../../../services/admin/pembelian_obat_service.dart';
import '../../partials/notifier.dart';

/// Halaman Admin > Pembelian Obat (SHOW / detail, read-only).
///
/// Mengikuti CRUD_DESIGN.md bagian 4B (Halaman Detail) dan konsisten dengan
/// index.dart: header -> 4 kartu KPI (ikon di kiri, pastel) -> 2 kartu informasi
/// (Faktur | Supplier) -> tabel rincian obat full-width -> baris total.
/// Admin hanya MELIHAT data, jadi tidak ada tombol ubah / hapus.
///
/// Prinsip UI/UX yang diterapkan:
///  - Visibilitas status sistem : skeleton saat memuat, progress tipis saat
///                                menyegarkan, banner bila penyegaran gagal.
///  - Pencegahan buntu          : setiap state (error, 404, kosong) punya jalan
///                                keluar (Coba Lagi / Kembali ke Daftar).
///  - Konsistensi               : komponen, warna, jarak, dan radius dari
///                                app_theme.dart; pola sama dengan index.dart.
///  - Efisiensi                 : no. faktur bisa disalin 1 ketuk, tarik untuk
///                                menyegarkan, teks informasi bisa diblok.
///  - Aksesibilitas             : target sentuh >= 48 dp, Semantics pada judul /
///                                KPI / total, makna tidak hanya lewat warna.
///  - Responsif                 : tabel di tablet & desktop, daftar kartu di
///                                mobile; kolom kartu menyesuaikan lebar.
///
/// ---------------------------------------------------------------------------
/// KONTRAK YANG DIHARAPKAN DARI PembelianObatViewModel (extends BaseViewModel)
/// ---------------------------------------------------------------------------
///   PembelianObatTampil?            detail;         // null sebelum data tiba
///   List<ObatDibeli> daftarDetail;   // baris detail_pembelian_obat
///   Future<void> muatDetail(int id);
///       -> memakai jalankan(...); detail dikosongkan hanya bila id berbeda dari
///          yang sedang tampil (saat segarkan, data lama dipertahankan).
///       -> GET /admin/pembelian-obat/{id}; respons memuat header + detail.
///
/// Model tabel (PembelianObatModel, DetailPembelianObatModel) tidak diubah; datanya
/// dibungkus PembelianObatTampil dan ObatDibeli (didefinisikan di service) yang
/// menambah kolom hasil join/hitungan dari API.
///
/// Field PembelianObatTampil yang dibaca di sini:
///   int id; String? noFaktur; DateTime tanggal; String? namaSupplier;
///   String? noHpSupplier; String? alamatSupplier;   // opsional di API, boleh null
///   String? namaPencatat; double? total; String? catatan;
///
/// Field ObatDibeli yang dibaca di sini:
///   int obatId; String? namaObat; int jumlah; double hargaBeli;
///   (subtotal = jumlah x hargaBeli dihitung di view, tidak perlu dari API)
///
/// Bila nama field model Anda berbeda, cukup sesuaikan di kelas _Konten,
/// _TabelObat, dan _DaftarObatKartu (tempat field dibaca).
class AdminPembelianObatShow extends StatelessWidget {
  /// Parameter ':id' dari router (selalu String).
  final String id;

  const AdminPembelianObatShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final int? idAngka = int.tryParse(id);

    return ChangeNotifierProvider<PembelianObatViewModel>(
      // key: bila id di alamat berubah, view model dibuat ulang (data tidak tercampur).
      key: ValueKey<String>(id),
      create: (_) {
        final vm = PembelianObatViewModel();
        if (idAngka != null) {
          vm.muatDetail(idAngka);
        }
        return vm;
      },
      child: _Isi(id: idAngka),
    );
  }
}

// =============================================================================
// FUNGSI BANTU (format tampilan)
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// 2026-11-21 -> "21 Nov 2026"
String _tanggal(DateTime t) => '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

/// 1500000 -> "1.500.000"
String _ribuan(num nilai) {
  final String angka = nilai.round().toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    final int sisa = angka.length - i;
    hasil.write(angka[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return hasil.toString();
}

/// 1500000 -> "Rp 1.500.000" (null -> "-")
String _rupiah(num? nilai) {
  if (nilai == null) {
    return '-';
  }
  return 'Rp ${_ribuan(nilai)}';
}

String _teks(String? nilai) {
  if (nilai == null || nilai.trim().isEmpty) {
    return '-';
  }
  return nilai;
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatelessWidget {
  final int? id; // null = id di alamat bukan angka

  const _Isi({required this.id});

  Future<void> _segarkan(BuildContext context) async {
    if (id == null) {
      return;
    }
    await context.read<PembelianObatViewModel>().muatDetail(id!);
  }

  void _kembali(BuildContext context) {
    context.go(AppRoutes.adminPembelianObat);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PembelianObatViewModel>();
    final PembelianObatTampil? d = vm.detail;

    // ---- Tentukan isi sesuai keadaan (loading / error / kosong / data)
    Widget isi;
    if (id == null) {
      isi = _KartuKeadaan(
        ikon: Icons.link_off,
        judul: 'Alamat halaman tidak valid',
        pesan: 'Nomor faktur pada alamat bukan angka. '
            'Kembali ke daftar lalu pilih faktur yang ingin dilihat.',
        saatKembali: () => _kembali(context),
      );
    } else if (vm.sedangMemuat && d == null) {
      isi = const _SkeletonDetail();
    } else if (d == null && vm.adaError) {
      final bool tidakAda = vm.error?.tidakDitemukan ?? false;
      isi = _KartuKeadaan(
        ikon: tidakAda ? Icons.search_off : Icons.cloud_off_outlined,
        judul: tidakAda ? 'Faktur tidak ditemukan' : 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        saatUlang: tidakAda ? null : () => _segarkan(context),
        saatKembali: () => _kembali(context),
      );
    } else if (d == null) {
      isi = _KartuKeadaan(
        ikon: Icons.search_off,
        judul: 'Faktur tidak ditemukan',
        pesan: 'Data pembelian ini mungkin sudah tidak tersedia.',
        saatKembali: () => _kembali(context),
      );
    } else {
      isi = _Konten(
        data: d,
        item: vm.daftarDetail,
        gagalMenyegarkan: vm.adaError ? vm.pesanError : null,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _segarkan(context),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full-width
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Indikator tipis saat menyegarkan data yang sudah tampil.
                SizedBox(
                  height: 3,
                  child: (vm.sedangMemuat && d != null)
                      ? const LinearProgressIndicator()
                      : null,
                ),
                const SizedBox(height: AppSpacing.s2),
                _Header(
                  subjudul: d == null
                      ? null
                      : 'Faktur ${_teks(d.noFaktur)} · ${_tanggal(d.tanggal)}',
                  saatKembali: () => _kembali(context),
                ),
                const SizedBox(height: AppSpacing.s6),
                isi,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// A. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final String? subjudul;
  final VoidCallback saatKembali;

  const _Header({required this.subjudul, required this.saatKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tombol kembali: target sentuh 48 dp, selalu ada (termasuk saat error).
        IconButton.outlined(
          tooltip: 'Kembali ke daftar pembelian',
          style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.arrow_back),
          onPressed: saatKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Semantics(
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Detail Pembelian Obat', style: tema.textTheme.headlineMedium),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  subjudul ?? 'Rincian faktur beserta daftar obat yang dibeli.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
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
// KONTEN (saat data sudah ada)
// =============================================================================

class _Konten extends StatelessWidget {
  final PembelianObatTampil data;
  final List<ObatDibeli> item;
  final String? gagalMenyegarkan; // pesan bila penyegaran terakhir gagal

  const _Konten({
    required this.data,
    required this.item,
    required this.gagalMenyegarkan,
  });

  @override
  Widget build(BuildContext context) {
    // ---- Hitung ringkasan dari baris detail (satu putaran)
    num totalUnit = 0;
    num jumlahNilai = 0;
    num hargaTertinggi = 0;
    for (final baris in item) {
      totalUnit += baris.jumlah;
      jumlahNilai += baris.jumlah * baris.hargaBeli;
      if (baris.hargaBeli > hargaTertinggi) {
        hargaTertinggi = baris.hargaBeli;
      }
    }

    // Total resmi dari API bila ada; jika tidak, pakai hitungan dari detail.
    final num totalAkhir = data.total ?? jumlahNilai;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (gagalMenyegarkan != null) ...[
          _BannerGagal(pesan: gagalMenyegarkan!),
          const SizedBox(height: AppSpacing.s4),
        ],
        _BarisKpi(
          data: [
            _KpiData(
              label: 'Jenis Obat',
              nilai: item.length.toString(),
              ikon: Icons.medication_outlined,
              latar: const Color(0xFFE0F2FE), // sky-100
              warnaIkon: const Color(0xFF0284C7), // sky-600
            ),
            _KpiData(
              label: 'Total Unit',
              nilai: _ribuan(totalUnit),
              ikon: Icons.inventory_2_outlined,
              latar: const Color(0xFFD1FAE5), // emerald-100
              warnaIkon: const Color(0xFF059669), // emerald-600
            ),
            _KpiData(
              label: 'Total Pembelian',
              nilai: _rupiah(totalAkhir),
              ikon: Icons.payments_outlined,
              latar: const Color(0xFFFEF3C7), // amber-100
              warnaIkon: const Color(0xFFD97706), // amber-600
            ),
            _KpiData(
              label: 'Harga Satuan Tertinggi',
              nilai: item.isEmpty ? '-' : _rupiah(hargaTertinggi),
              ikon: Icons.trending_up,
              latar: AppColors.pink[100]!,
              warnaIkon: AppColors.pink[600]!,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s6),
        _BarisInformasi(data: data),
        const SizedBox(height: AppSpacing.s6),
        _KartuRincian(item: item, total: totalAkhir),
      ],
    );
  }
}

// =============================================================================
// B. KARTU KPI (ikon di kiri, warna pastel) - sama dengan index.dart
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final List<_KpiData> data;

  const _BarisKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const double jarak = AppSpacing.s4;
        final int kolom = c.maxWidth >= Breakpoints.lg ? 4 : 2;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final d in data)
              SizedBox(width: lebar, child: _KartuKpi(data: d)),
          ],
        );
      },
    );
  }
}

class _KpiData {
  final String label;
  final String nilai;
  final IconData ikon;
  final Color latar;
  final Color warnaIkon;

  const _KpiData({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.latar,
    required this.warnaIkon,
  });
}

class _KartuKpi extends StatelessWidget {
  final _KpiData data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '${data.label}: ${data.nilai}',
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
                  color: data.latar,
                  borderRadius: AppRadius.lgAll,
                ),
                child: Icon(data.ikon, color: data.warnaIkon, size: 22),
              ),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        data.nilai,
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
      ),
    );
  }
}

// =============================================================================
// KARTU PEMBUNGKUS UMUM (judul + isi)
// =============================================================================

class _Kartu extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final Widget? trailing;
  final Widget child;

  const _Kartu({
    required this.judul,
    required this.ikon,
    required this.child,
    this.trailing,
  });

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
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s3,
            ),
            child: Row(
              children: [
                Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleMedium,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          const Divider(height: 1),
          child,
        ],
      ),
    );
  }
}

// =============================================================================
// C. KARTU INFORMASI (Faktur | Supplier)
// =============================================================================

class _BarisInformasi extends StatelessWidget {
  final PembelianObatTampil data;

  const _BarisInformasi({required this.data});

  @override
  Widget build(BuildContext context) {
    final Widget faktur = _Kartu(
      judul: 'Informasi Faktur',
      ikon: Icons.receipt_long_outlined,
      child: Column(
        children: [
          _BarisInfo(
            label: 'No. Faktur',
            nilai: _teks(data.noFaktur),
            ikon: Icons.tag,
            // Tombol salin hanya bila no. faktur ada.
            aksi: (data.noFaktur == null || data.noFaktur!.trim().isEmpty)
                ? null
                : IconButton(
                    tooltip: 'Salin no. faktur',
                    style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                    icon: const Icon(Icons.copy_outlined, size: 20),
                    onPressed: () => _salin(context, data.noFaktur!),
                  ),
          ),
          const Divider(height: 1),
          _BarisInfo(
            label: 'Tanggal Pembelian',
            nilai: _tanggal(data.tanggal),
            ikon: Icons.calendar_today_outlined,
          ),
          const Divider(height: 1),
          _BarisInfo(
            label: 'Dicatat Oleh',
            nilai: _teks(data.namaPencatat),
            ikon: Icons.person_outline,
          ),
          const Divider(height: 1),
          _BarisInfo(
            label: 'Catatan',
            nilai: _teks(data.catatan),
            ikon: Icons.notes_outlined,
          ),
        ],
      ),
    );

    final Widget supplier = _Kartu(
      judul: 'Supplier',
      ikon: Icons.local_shipping_outlined,
      child: Column(
        children: [
          _BarisInfo(
            label: 'Nama Supplier',
            nilai: _teks(data.namaSupplier),
            ikon: Icons.storefront_outlined,
          ),
          const Divider(height: 1),
          _BarisInfo(
            label: 'No. HP',
            nilai: _teks(data.noHpSupplier),
            ikon: Icons.phone_outlined,
          ),
          const Divider(height: 1),
          _BarisInfo(
            label: 'Alamat',
            nilai: _teks(data.alamatSupplier),
            ikon: Icons.location_on_outlined,
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // Lebar cukup -> dua kartu sejajar (masing-masing 50%), selain itu tumpuk.
        if (c.maxWidth >= 720) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: faktur),
                const SizedBox(width: AppSpacing.s4),
                Expanded(child: supplier),
              ],
            ),
          );
        }
        return Column(
          children: [
            faktur,
            const SizedBox(height: AppSpacing.s4),
            supplier,
          ],
        );
      },
    );
  }

  Future<void> _salin(BuildContext context, String teks) async {
    await Clipboard.setData(ClipboardData(text: teks));
    if (!context.mounted) {
      return;
    }
    Notifier.sukses(context, 'No. faktur disalin ke papan klip.');
  }
}

/// Satu baris informasi: ikon + label kecil di atas + nilai (bisa diblok/salin).
class _BarisInfo extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final Widget? aksi;

  const _BarisInfo({
    required this.label,
    required this.nilai,
    required this.ikon,
    this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool kosong = nilai == '-';

    return Semantics(
      container: true,
      label: '$label: ${kosong ? 'tidak ada' : nilai}',
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(ikon, size: 20, color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: tema.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    SelectableText(
                      nilai,
                      style: tema.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: kosong ? tema.colorScheme.onSurfaceVariant : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (aksi != null) aksi!,
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// D. KARTU RINCIAN OBAT (tabel / kartu mobile + total)
// =============================================================================

class _KartuRincian extends StatelessWidget {
  final List<ObatDibeli> item;
  final num total;

  const _KartuRincian({required this.item, required this.total});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    Widget isi;
    if (item.isEmpty) {
      isi = const _KosongRincian();
    } else if (context.isMobile) {
      isi = _DaftarObatKartu(data: item);
    } else {
      isi = _TabelObat(data: item);
    }

    return _Kartu(
      judul: 'Daftar Obat yang Dibeli',
      ikon: Icons.medication_outlined,
      trailing: Text('${item.length} jenis', style: tema.textTheme.bodySmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          isi,
          // Baris total: angka final selalu terlihat tanpa harus menghitung sendiri.
          const Divider(height: 1),
          Semantics(
            container: true,
            label: 'Total pembelian ${_rupiah(total)}',
            child: ExcludeSemantics(
              child: Container(
                color: tema.colorScheme.surfaceContainerLow,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s4,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Pembelian', style: tema.textTheme.titleSmall),
                    Text(
                      _rupiah(total),
                      style: tema.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tabel (tablet & desktop)
// ---------------------------------------------------------------------------

class _TabelObat extends StatelessWidget {
  final List<ObatDibeli> data;

  const _TabelObat({required this.data});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // minWidth = lebar kartu -> tabel selalu memenuhi 100% (tanpa celah kanan).
        final double minLebar = c.maxWidth < 560 ? 560 : c.maxWidth;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minLebar),
            child: DataTable(
              showCheckboxColumn: false,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 60,
              columns: const [
                DataColumn(label: Text('NO')),
                DataColumn(label: Text('NAMA OBAT')),
                DataColumn(label: Text('JUMLAH'), numeric: true),
                DataColumn(label: Text('HARGA BELI'), numeric: true),
                DataColumn(label: Text('SUBTOTAL'), numeric: true),
              ],
              rows: [
                for (int i = 0; i < data.length; i++)
                  DataRow(
                    cells: [
                      DataCell(Text('${i + 1}')),
                      DataCell(
                        Text(
                          _teks(data[i].namaObat),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      DataCell(Text(_ribuan(data[i].jumlah))),
                      DataCell(Text(_rupiah(data[i].hargaBeli))),
                      DataCell(
                        Text(
                          _rupiah(data[i].jumlah * data[i].hargaBeli),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu (mobile)
// ---------------------------------------------------------------------------

class _DaftarObatKartu extends StatelessWidget {
  final List<ObatDibeli> data;

  const _DaftarObatKartu({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final baris = data[i];
        final num subtotal = baris.jumlah * baris.hargaBeli;

        return Semantics(
          container: true,
          label: '${_teks(baris.namaObat)}, ${baris.jumlah} unit, '
              'harga ${_rupiah(baris.hargaBeli)}, subtotal ${_rupiah(subtotal)}',
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _teks(baris.namaObat),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_ribuan(baris.jumlah)} × ${_rupiah(baris.hargaBeli)}',
                          style: tema.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Text(_rupiah(subtotal), style: tema.textTheme.titleSmall),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Rincian kosong
// ---------------------------------------------------------------------------

class _KosongRincian extends StatelessWidget {
  const _KosongRincian();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined,
                size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text('Belum ada rincian obat', style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(
              'Faktur ini belum memiliki daftar obat yang dibeli.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// STATE: BANNER GAGAL SEGARKAN, KEADAAN ERROR, SKELETON
// =============================================================================

/// Muncul di atas data lama bila penyegaran gagal. Data tetap bisa dibaca;
/// ikon + teks (bukan hanya warna) menjelaskan masalahnya.
class _BannerGagal extends StatelessWidget {
  final String pesan;

  const _BannerGagal({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      container: true,
      label: 'Gagal menyegarkan data. $pesan',
      child: ExcludeSemantics(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.s3),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7), // amber-100
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: const Color(0xFFFCD34D)), // amber-300
          ),
          child: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
              const SizedBox(width: AppSpacing.s3),
              Expanded(
                child: Text(
                  'Gagal menyegarkan data. $pesan Tarik layar ke bawah untuk mencoba lagi.',
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: const Color(0xFF78350F)), // amber-900
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keadaan error / tidak ditemukan. Selalu menyediakan jalan keluar.
class _KartuKeadaan extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final VoidCallback? saatUlang; // null -> tombol "Coba Lagi" disembunyikan
  final VoidCallback saatKembali;

  const _KartuKeadaan({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.saatKembali,
    this.saatUlang,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(ikon, size: 48, color: tema.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.center,
              children: [
                if (saatUlang != null)
                  OutlinedButton.icon(
                    onPressed: saatUlang,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                FilledButton.icon(
                  onPressed: saatKembali,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke Daftar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton: bentuknya meniru halaman asli (KPI -> 2 kartu -> tabel), 100% lebar.
class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    Widget blok(double tinggi, {double? lebar}) => Container(
          height: tinggi,
          width: lebar,
          decoration: BoxDecoration(
            color: warna,
            borderRadius: AppRadius.smAll,
          ),
        );

    Widget kartu(Widget isi) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.s4),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: isi,
        );

    return Semantics(
      label: 'Memuat data',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, c) {
            const double jarak = AppSpacing.s4;
            final int kolom = c.maxWidth >= Breakpoints.lg ? 4 : 2;
            final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

            return Column(
              children: [
                Wrap(
                  spacing: jarak,
                  runSpacing: jarak,
                  children: [
                    for (int i = 0; i < 4; i++)
                      SizedBox(
                        width: lebar,
                        child: kartu(
                          Row(
                            children: [
                              blok(44, lebar: 44),
                              const SizedBox(width: AppSpacing.s3),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    blok(12, lebar: 70),
                                    const SizedBox(height: AppSpacing.s2),
                                    blok(20),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s6),
                kartu(
                  Column(
                    children: [
                      for (int i = 0; i < 4; i++) ...[
                        Row(
                          children: [
                            Expanded(flex: 2, child: blok(14)),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(flex: 5, child: blok(14)),
                          ],
                        ),
                        if (i < 3) const SizedBox(height: AppSpacing.s5),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s6),
                kartu(
                  Column(
                    children: [
                      for (int i = 0; i < 5; i++) ...[
                        Row(
                          children: [
                            Expanded(flex: 1, child: blok(16)),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(flex: 4, child: blok(16)),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(flex: 2, child: blok(16)),
                            const SizedBox(width: AppSpacing.s6),
                            Expanded(flex: 2, child: blok(16)),
                          ],
                        ),
                        if (i < 4) const SizedBox(height: AppSpacing.s5),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}