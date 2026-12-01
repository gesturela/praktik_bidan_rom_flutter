import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/transaksi_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/transaksi_view_model.dart';

/// Halaman daftar Transaksi (peran Admin, HANYA BACA).
///
/// Route : AppRoutes.adminTransaksi  (/admin/transaksi)
/// VM    : TransaksiViewModel (view_models/admin/transaksi_view_model.dart)
///
/// KONTRAK VIEW MODEL yang dipakai halaman ini (lihat catatan di bawah file):
///   List<TransaksiModel> daftar
///   int  halamanSekarang, halamanTerakhir, total
///   int  jumlahLunas, jumlahBatal
///   num  totalPendapatan
///   Future<void> muat({int halaman, String cari, String? status, String? metodeBayar})
///   + dari BaseViewModel: sedangMemuat, adaError, pesanError
///
/// Prinsip UI/UX yang diterapkan:
///  - Konsisten   : mengikuti CRUD_DESIGN.md (header, 4 kartu KPI berikon,
///                  pencarian + filter, tabel full-width, footer paginasi).
///  - Visibilitas status sistem : skeleton saat memuat, indikator tipis saat
///                  pindah halaman, state error + "Coba Lagi", state kosong.
///  - Tidak bergantung warna saja : setiap badge = warna + ikon + teks.
///  - Area sentuh >= 48 dp, tooltip + Semantics untuk pembaca layar.
///  - Responsif   : >= 768 px tabel; < 768 px daftar kartu. Selalu full width.
///  - Pencarian ditunda (debounce) agar tidak membebani server.
class AdminTransaksiIndex extends StatelessWidget {
  const AdminTransaksiIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini karena router tidak menyediakannya.
    return ChangeNotifierProvider<TransaksiViewModel>(
      create: (_) => TransaksiViewModel()..muat(),
      child: const _IsiHalaman(),
    );
  }
}

// =============================================================================
// WARNA PASTEL (sesuai CRUD_DESIGN.md)
// =============================================================================

class _Pastel {
  final Color latar;
  final Color ikon;
  final Color teks; // teks gelap di atas latar pastel (kontras >= 4.5:1)
  const _Pastel(this.latar, this.ikon, this.teks);
}

const _Pastel _biru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7), Color(0xFF075985));
const _Pastel _hijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669), Color(0xFF065F46));
const _Pastel _kuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706), Color(0xFF92400E));
const _Pastel _merah = _Pastel(Color(0xFFFEE2E2), Color(0xFFDC2626), Color(0xFF991B1B));
const _Pastel _ungu = _Pastel(Color(0xFFEDE9FE), Color(0xFF7C3AED), Color(0xFF5B21B6));
const _Pastel _abu = _Pastel(Color(0xFFF1F5F9), Color(0xFF64748B), Color(0xFF334155));

// =============================================================================
// FUNGSI BANTU FORMAT
// =============================================================================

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
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _dua(int n) => n.toString().padLeft(2, '0');

/// "21 Nov 2026"
String _tanggal(DateTime waktu) {
  final DateTime w = waktu.toLocal();
  return '${w.day} ${_namaBulan[w.month - 1]} ${w.year}';
}

/// "14:30"
String _jam(DateTime waktu) {
  final DateTime w = waktu.toLocal();
  return '${_dua(w.hour)}:${_dua(w.minute)}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  const _IsiHalaman();

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  static const String _semua = 'semua';

  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _jeda;

  String _kataCari = '';
  String _status = _semua;
  String _metode = _semua;

  bool get _adaFilter =>
      _kataCari.isNotEmpty || _status != _semua || _metode != _semua;

  @override
  void dispose() {
    _jeda?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) {
    return context.read<TransaksiViewModel>().muat(
          halaman: halaman,
          cari: _kataCari,
          status: _status == _semua ? null : _status,
          metodeBayar: _metode == _semua ? null : _metode,
        );
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik.
  void _saatCariBerubah(String teks) {
    _jeda?.cancel();
    setState(() => _kataCari = teks.trim());
    _jeda = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _muat();
      }
    });
  }

  void _hapusCari() {
    _kontrolCari.clear();
    _saatCariBerubah('');
  }

  void _resetFilter() {
    _jeda?.cancel();
    _kontrolCari.clear();
    setState(() {
      _kataCari = '';
      _status = _semua;
      _metode = _semua;
    });
    _muat();
  }

  void _bukaDetail(TransaksiModel t) {
    context.go(AppRoutes.toAdminTransaksiShow(t.id.toString()));
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final TransaksiViewModel vm = context.watch<TransaksiViewModel>();

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buatHeader(vm),
              const SizedBox(height: AppSpacing.s6),
              _buatKartuRingkasan(vm),
              const SizedBox(height: AppSpacing.s6),
              _buatBarFilter(),
              const SizedBox(height: AppSpacing.s4),
              _buatKartuData(vm),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Zona 1: header --------------------------------------------------------
  // Modul ini read-only untuk Admin, jadi tidak ada tombol "+ Tambah".
  // Posisi kanan atas diisi tombol "Muat Ulang" agar tata letak tetap konsisten.
  Widget _buatHeader(TransaksiViewModel vm) {
    final tema = Theme.of(context);

    final Widget tombol = context.isMobile
        ? IconButton.outlined(
            tooltip: 'Muat ulang data',
            onPressed: vm.sedangMemuat ? null : () => _muat(halaman: vm.halamanSekarang),
            icon: const Icon(Icons.refresh),
          )
        : OutlinedButton.icon(
            onPressed: vm.sedangMemuat ? null : () => _muat(halaman: vm.halamanSekarang),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Muat Ulang'),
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
                child: Text('Data Transaksi', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Pantau seluruh pembayaran yang dicatat kasir (hanya lihat).',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        tombol,
      ],
    );
  }

  // ---- Zona 2: kartu KPI -----------------------------------------------------
  Widget _buatKartuRingkasan(TransaksiViewModel vm) {
    final bool belumAda = vm.sedangMemuat && vm.daftar.isEmpty;
    String teks(String nilai) => belumAda ? '-' : nilai;

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total Transaksi',
        nilai: teks('${vm.total}'),
        ikon: Icons.receipt_long_outlined,
        warna: _biru,
      ),
      _KartuKpi(
        label: 'Transaksi Lunas',
        nilai: teks('${vm.jumlahLunas}'),
        ikon: Icons.check_circle_outline,
        warna: _hijau,
      ),
      _KartuKpi(
        label: 'Transaksi Batal',
        nilai: teks('${vm.jumlahBatal}'),
        ikon: Icons.cancel_outlined,
        warna: _kuning,
      ),
      _KartuKpi(
        label: 'Total Pendapatan',
        nilai: teks(_rupiah(vm.totalPendapatan)),
        ikon: Icons.payments_outlined,
        warna: _Pastel(
          AppColors.pink[100]!,
          AppColors.pink[600]!,
          AppColors.pink[900]!,
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        const double jarak = AppSpacing.s4;
        final int kolom = c.maxWidth >= 960 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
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

  // ---- Zona 3: pencarian + filter ---------------------------------------------
  Widget _buatBarFilter() {
    final Widget cari = TextField(
      controller: _kontrolCari,
      onChanged: _saatCariBerubah,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari no. transaksi atau catatan...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _kataCari.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: _hapusCari,
              ),
      ),
    );

    final Widget status = _Pilihan(
      label: 'Status',
      nilai: _status,
      pilihan: const {
        _semua: 'Semua status',
        'lunas': 'Lunas',
        'batal': 'Batal',
      },
      saatUbah: (v) {
        setState(() => _status = v);
        _muat();
      },
    );

    final Widget metode = _Pilihan(
      label: 'Metode bayar',
      nilai: _metode,
      pilihan: const {
        _semua: 'Semua metode',
        'tunai': 'Tunai',
        'transfer': 'Transfer',
        'qris': 'QRIS',
      },
      saatUbah: (v) {
        setState(() => _metode = v);
        _muat();
      },
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 768) {
          return Row(
            children: [
              Expanded(child: cari),
              const SizedBox(width: AppSpacing.s3),
              SizedBox(width: 200, child: status),
              const SizedBox(width: AppSpacing.s3),
              SizedBox(width: 200, child: metode),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cari,
            const SizedBox(height: AppSpacing.s3),
            Row(
              children: [
                Expanded(child: status),
                const SizedBox(width: AppSpacing.s3),
                Expanded(child: metode),
              ],
            ),
          ],
        );
      },
    );
  }

  // ---- Zona 4 + 5: tabel/daftar + footer ---------------------------------------
  Widget _buatKartuData(TransaksiViewModel vm) {
    final tema = Theme.of(context);
    final bool tabel = !context.isMobile;
    final bool kosong = vm.daftar.isEmpty;

    Widget isi;
    if (vm.sedangMemuat && kosong) {
      isi = _Skeleton(tabel: tabel);
    } else if (vm.adaError && kosong) {
      isi = _KeadaanKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        tombol: FilledButton.icon(
          onPressed: () => _muat(halaman: vm.halamanSekarang),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Coba Lagi'),
        ),
      );
    } else if (kosong) {
      isi = _KeadaanKosong(
        ikon: _adaFilter ? Icons.search_off_outlined : Icons.receipt_long_outlined,
        judul: _adaFilter ? 'Tidak ada hasil' : 'Belum ada transaksi',
        pesan: _adaFilter
            ? 'Tidak ada transaksi yang cocok dengan pencarian atau filter Anda.'
            : 'Transaksi akan muncul di sini setelah kasir mencatat pembayaran.',
        tombol: _adaFilter
            ? OutlinedButton.icon(
                onPressed: _resetFilter,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: const Text('Reset Filter'),
              )
            : null,
      );
    } else {
      isi = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tabel) const _HeaderTabel(),
          for (int i = 0; i < vm.daftar.length; i++) ...[
            if (i > 0 || tabel) const Divider(height: 1),
            tabel
                ? _BarisTabel(data: vm.daftar[i], saatTekan: _bukaDetail)
                : _BarisKartu(data: vm.daftar[i], saatTekan: _bukaDetail),
          ],
        ],
      );
    }

    return Container(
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
          // Indikator tipis saat memuat ulang / pindah halaman (data lama tetap tampil).
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && !kosong)
                ? const LinearProgressIndicator()
                : null,
          ),
          // Error saat data lama masih ada: tampil sebagai banner.
          if (vm.adaError && !kosong)
            _BannerError(
              pesan: vm.pesanError ?? 'Terjadi kesalahan.',
              saatCobaLagi: () => _muat(halaman: vm.halamanSekarang),
            ),
          isi,
          if (!kosong) ...[
            const Divider(height: 1),
            _Footer(
              vm: vm,
              saatPindah: (halaman) => _muat(halaman: halaman),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU KPI
// =============================================================================

class _KartuKpi extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;
  final _Pastel warna;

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
                    Text(label, style: tema.textTheme.bodySmall),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nilai,
                        style: tema.textTheme.headlineSmall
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
// DROPDOWN FILTER
// =============================================================================

class _Pilihan extends StatelessWidget {
  final String label;
  final String nilai;
  final Map<String, String> pilihan; // kunci -> teks tampilan
  final ValueChanged<String> saatUbah;

  const _Pilihan({
    required this.label,
    required this.nilai,
    required this.pilihan,
    required this.saatUbah,
  });

  @override
  Widget build(BuildContext context) {
    final List<DropdownMenuItem<String>> item = [];
    pilihan.forEach((kunci, teks) {
      item.add(DropdownMenuItem<String>(value: kunci, child: Text(teks)));
    });

    return DropdownButtonFormField<String>(
      value: nilai,
      isExpanded: true,
      items: item,
      decoration: InputDecoration(labelText: label),
      onChanged: (v) {
        if (v != null) {
          saatUbah(v);
        }
      },
    );
  }
}

// =============================================================================
// BADGE (warna + ikon + teks, bukan warna saja)
// =============================================================================

class _Badge extends StatelessWidget {
  final String teks;
  final IconData ikon;
  final _Pastel warna;

  const _Badge({required this.teks, required this.ikon, required this.warna});

  /// Badge status pembayaran.
  factory _Badge.status(String status) {
    if (status == 'lunas') {
      return const _Badge(teks: 'Lunas', ikon: Icons.check_circle, warna: _hijau);
    }
    if (status == 'batal') {
      return const _Badge(teks: 'Batal', ikon: Icons.cancel, warna: _merah);
    }
    return _Badge(teks: status, ikon: Icons.help_outline, warna: _abu);
  }

  /// Badge metode pembayaran.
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

// =============================================================================
// TABEL (layar >= 768 px)
// =============================================================================

// Lebar relatif kolom (flex). Kolom aksi lebar tetap, rata kanan.
const int _fNomor = 3;
const int _fWaktu = 2;
const int _fMetode = 2;
const int _fTotal = 2;
const int _fStatus = 2;
const double _lebarAksi = 56;

class _HeaderTabel extends StatelessWidget {
  const _HeaderTabel();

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
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      child: Row(
        children: [
          _sel(context, 'No. Transaksi', _fNomor),
          _sel(context, 'Waktu Bayar', _fWaktu),
          _sel(context, 'Metode', _fMetode),
          _sel(context, 'Total', _fTotal, rata: TextAlign.right),
          const SizedBox(width: AppSpacing.s4),
          _sel(context, 'Status', _fStatus),
          const SizedBox(width: _lebarAksi, child: Text('')),
        ],
      ),
    );
  }
}

class _BarisTabel extends StatelessWidget {
  final TransaksiModel data;
  final void Function(TransaksiModel) saatTekan;

  const _BarisTabel({required this.data, required this.saatTekan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String? catatan = data.catatan;

    return InkWell(
      onTap: () => saatTekan(data),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            // Kolom 1: identitas utama (+ catatan sebagai info tambahan)
            Expanded(
              flex: _fNomor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.noTransaksi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall,
                  ),
                  if (catatan != null && catatan.isNotEmpty)
                    Text(
                      catatan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            // Kolom 2: tanggal + jam
            Expanded(
              flex: _fWaktu,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_tanggal(data.waktuBayar), style: tema.textTheme.bodyMedium),
                  Text(_jam(data.waktuBayar), style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            // Kolom 3: metode (badge)
            Expanded(
              flex: _fMetode,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Badge.metode(data.metodeBayar),
              ),
            ),
            // Kolom 4: total (rata kanan agar angka sejajar)
            Expanded(
              flex: _fTotal,
              child: Text(
                _rupiah(data.total),
                textAlign: TextAlign.right,
                style: tema.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: AppSpacing.s4),
            // Kolom 5: status (badge)
            Expanded(
              flex: _fStatus,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Badge.status(data.status),
              ),
            ),
            // Kolom 6: aksi (terkunci di kanan). Admin hanya boleh melihat.
            SizedBox(
              width: _lebarAksi,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Lihat detail ${data.noTransaksi}',
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: () => saatTekan(data),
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
// DAFTAR KARTU (layar < 768 px)
// =============================================================================

class _BarisKartu extends StatelessWidget {
  final TransaksiModel data;
  final void Function(TransaksiModel) saatTekan;

  const _BarisKartu({required this.data, required this.saatTekan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      button: true,
      label: 'Transaksi ${data.noTransaksi}, ${_rupiah(data.total)}, '
          'status ${data.status}. Ketuk untuk melihat detail.',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => saatTekan(data),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        data.noTransaksi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    _Badge.status(data.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  '${_tanggal(data.waktuBayar)} - ${_jam(data.waktuBayar)}',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.s3),
                Row(
                  children: [
                    _Badge.metode(data.metodeBayar),
                    const Spacer(),
                    Text(_rupiah(data.total), style: tema.textTheme.titleMedium),
                    const SizedBox(width: AppSpacing.s1),
                    Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
                  ],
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
// FOOTER PAGINASI
// =============================================================================

class _Footer extends StatelessWidget {
  final TransaksiViewModel vm;
  final void Function(int halaman) saatPindah;

  const _Footer({required this.vm, required this.saatPindah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool bisaMundur = vm.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju =
        vm.halamanSekarang < vm.halamanTerakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman ${vm.halamanSekarang} dari ${vm.halamanTerakhir} - Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          // Tombol disabled (redup) di halaman batas.
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur ? () => saatPindah(vm.halamanSekarang - 1) : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju ? () => saatPindah(vm.halamanSekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: KOSONG / ERROR / BANNER / SKELETON
// =============================================================================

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

class _BannerError extends StatelessWidget {
  final String pesan;
  final VoidCallback saatCobaLagi;

  const _BannerError({required this.pesan, required this.saatCobaLagi});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _merah.latar,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              pesan,
              style: TextStyle(color: _merah.teks, fontSize: 13),
            ),
          ),
          TextButton(onPressed: saatCobaLagi, child: const Text('Coba Lagi')),
        ],
      ),
    );
  }
}

/// Skeleton: bentuknya mengikuti tabel / daftar kartu agar tidak ada
/// lonjakan tata letak saat data tiba.
class _Skeleton extends StatefulWidget {
  final bool tabel;
  const _Skeleton({required this.tabel});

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

  @override
  Widget build(BuildContext context) {
    final List<Widget> baris = [];

    for (int i = 0; i < 6; i++) {
      if (widget.tabel) {
        baris.add(
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s4,
            ),
            child: Row(
              children: [
                Expanded(flex: _fNomor, child: _kotak(context, lebar: 140)),
                Expanded(flex: _fWaktu, child: _kotak(context, lebar: 90)),
                Expanded(flex: _fMetode, child: _kotak(context, lebar: 70, tinggi: 22)),
                Expanded(flex: _fTotal, child: Align(alignment: Alignment.centerRight, child: _kotak(context, lebar: 90))),
                const SizedBox(width: AppSpacing.s4),
                Expanded(flex: _fStatus, child: _kotak(context, lebar: 60, tinggi: 22)),
                const SizedBox(width: _lebarAksi),
              ],
            ),
          ),
        );
      } else {
        baris.add(
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _kotak(context, lebar: 150),
                const SizedBox(height: AppSpacing.s2),
                _kotak(context, lebar: 100, tinggi: 12),
                const SizedBox(height: AppSpacing.s3),
                _kotak(context, tinggi: 22),
              ],
            ),
          ),
        );
      }
      if (i < 5) {
        baris.add(const Divider(height: 1));
      }
    }

    return Semantics(
      label: 'Memuat data transaksi',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(children: baris),
        ),
      ),
    );
  }
}

// =============================================================================
// CATATAN UNTUK TransaksiViewModel (admin) & TransaksiModel
// =============================================================================
//
// class TransaksiViewModel extends BaseViewModel {
//   final _service = TransaksiService();            // services/admin/transaksi_service.dart
//   List<TransaksiModel> daftar = [];
//   int halamanSekarang = 1, halamanTerakhir = 1, total = 0;
//   int jumlahLunas = 0, jumlahBatal = 0;
//   num totalPendapatan = 0;                        // hanya yang berstatus 'lunas'
//
//   Future<void> muat({
//     int halaman = 1,
//     String cari = '',
//     String? status,          // 'lunas' | 'batal' | null (semua)
//     String? metodeBayar,     // 'tunai' | 'transfer' | 'qris' | null (semua)
//   }) async {
//     await jalankan(() async {
//       final hasil = await _service.ambilSemua(query: {
//         'page': halaman,
//         if (cari.isNotEmpty) 'search': cari,
//         if (status != null) 'status': status,
//         if (metodeBayar != null) 'metode_bayar': metodeBayar,
//       });
//       daftar = hasil.data;
//       halamanSekarang = hasil.halamanSekarang;
//       halamanTerakhir = hasil.halamanTerakhir;
//       total = hasil.total;
//       // hitung / ambil ringkasan (lihat catatan di balasan)
//     });
//   }
// }
//
// Field TransaksiModel yang dibaca halaman ini (cocok dengan tabel `transaksi`):
//   int id; String noTransaksi; String metodeBayar; String status;
//   num total; DateTime waktuBayar; String? catatan;