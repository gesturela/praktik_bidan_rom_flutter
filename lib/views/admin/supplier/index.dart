import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/supplier_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/supplier_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman daftar supplier (Admin).
///
/// Mengikuti CRUD_DESIGN.md:
///  1. Header (judul + deskripsi + tombol "+ Tambah Supplier")
///  2. Empat kartu KPI (ikon pastel di kiri)
///  3. Bar pencarian (debounce)
///  4. Tabel full-width (layar >= md) / daftar kartu (layar mobile)
///  5. Footer paginasi
///
/// State yang ditangani: memuat (skeleton), kosong, tidak ada hasil pencarian,
/// error + tombol coba lagi, tarik-untuk-memuat-ulang (pull to refresh).
///
/// Kontrak yang dibutuhkan dari [SupplierViewModel] (turunan BaseViewModel):
///   List<SupplierModel> daftar
///   int halamanSekarang, halamanTerakhir, total
///   Future<bool> muat({int halaman = 1, String? cari})
///   Future<bool> hapus(id)
/// dan dari [SupplierModel]: id, namaSupplier, noHp (String?), alamat (String?).
class AdminSupplierIndex extends StatelessWidget {
  const AdminSupplierIndex({super.key});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini agar halaman berdiri sendiri; app_router.dart
    // cukup memanggil `const AdminSupplierIndex()`.
    return ChangeNotifierProvider<SupplierViewModel>(
      create: (_) => SupplierViewModel(),
      child: const _SupplierIndexIsi(),
    );
  }
}

// =============================================================================
// WARNA PASTEL KARTU KPI (sesuai CRUD_DESIGN.md bagian 3B)
// =============================================================================

class _Pastel {
  final Color latar;
  final Color ikon;
  const _Pastel(this.latar, this.ikon);
}

const _Pastel _pastelBiru = _Pastel(Color(0xFFE0F2FE), Color(0xFF0284C7));
const _Pastel _pastelHijau = _Pastel(Color(0xFFD1FAE5), Color(0xFF059669));
const _Pastel _pastelKuning = _Pastel(Color(0xFFFEF3C7), Color(0xFFD97706));
final _Pastel _pastelPink = _Pastel(AppColors.pink[100]!, AppColors.pink[600]!);

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _SupplierIndexIsi extends StatefulWidget {
  const _SupplierIndexIsi();

  @override
  State<_SupplierIndexIsi> createState() => _SupplierIndexIsiState();
}

class _SupplierIndexIsiState extends State<_SupplierIndexIsi> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _penundaCari;
  String _kataCari = '';

  @override
  void initState() {
    super.initState();
    // Dimuat setelah frame pertama agar notifyListeners tidak terpanggil
    // di tengah proses build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _penundaCari?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({int halaman = 1}) async {
    await context.read<SupplierViewModel>().muat(
          halaman: halaman,
          cari: _kataCari.isEmpty ? null : _kataCari,
        );
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik,
  /// supaya server tidak dipanggil di setiap huruf.
  void _saatMengetik(String teks) {
    _penundaCari?.cancel();
    setState(() {}); // memperbarui tombol "hapus teks"
    _penundaCari = Timer(const Duration(milliseconds: 400), () {
      _jalankanPencarian(teks);
    });
  }

  void _jalankanPencarian(String teks) {
    _penundaCari?.cancel();
    final String baru = teks.trim();
    if (baru == _kataCari) {
      return;
    }
    _kataCari = baru;
    _muat();
  }

  void _resetPencarian() {
    _kontrolCari.clear();
    _jalankanPencarian('');
    setState(() {});
  }

  Future<void> _hapus(SupplierModel supplier) async {
    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: supplier.namaSupplier,
    );
    if (!yakin || !mounted) {
      return;
    }

    final SupplierViewModel vm = context.read<SupplierViewModel>();
    final bool berhasil = await vm.hapus(supplier.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Supplier "${supplier.namaSupplier}" berhasil dihapus.');
      // Bila yang dihapus adalah satu-satunya data di halaman ini, mundur satu halaman.
      int halaman = vm.halamanSekarang;
      if (vm.daftar.length <= 1 && halaman > 1) {
        halaman = halaman - 1;
      }
      await _muat(halaman: halaman);
    } else {
      final bool dipakai = vm.error?.konflik ?? false;
      final String pesan = dipakai
          ? 'Supplier ini sudah dipakai pada data pembelian obat sehingga tidak dapat dihapus.'
          : (vm.pesanError ?? 'Supplier gagal dihapus. Silakan coba lagi.');
      Notifier.gagal(context, pesan);
      vm.bersihkanError();
    }
  }

  void _tambah() => context.go(AppRoutes.adminSupplierCreate);

  void _lihat(SupplierModel s) =>
      context.go(AppRoutes.toAdminSupplierShow(s.id.toString()));

  void _ubah(SupplierModel s) =>
      context.go(AppRoutes.toAdminSupplierEdit(s.id.toString()));

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final SupplierViewModel vm = context.watch<SupplierViewModel>();

    return RefreshIndicator(
      onRefresh: () => _muat(halaman: vm.halamanSekarang < 1 ? 1 : vm.halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(onTambah: _tambah),
              const SizedBox(height: AppSpacing.s6),
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarCari(
                kontrol: _kontrolCari,
                onChanged: _saatMengetik,
                onSubmitted: _jalankanPencarian,
                onBersihkan: _resetPencarian,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuData(
                vm: vm,
                kataCari: _kataCari,
                onTambah: _tambah,
                onResetCari: _resetPencarian,
                onCobaLagi: () => _muat(halaman: vm.halamanSekarang < 1 ? 1 : vm.halamanSekarang),
                onLihat: _lihat,
                onUbah: _ubah,
                onHapus: _hapus,
                onPindahHalaman: (h) => _muat(halaman: h),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onTambah;
  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget teks = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Daftar Supplier', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Kelola data pemasok obat yang menjadi rujukan pembelian obat.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Supplier'),
    );

    // Mobile: tombol turun ke bawah dan selebar layar (mudah dijangkau jempol).
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          teks,
          const SizedBox(height: AppSpacing.s4),
          tombol,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: teks),
        const SizedBox(width: AppSpacing.s4),
        tombol,
      ],
    );
  }
}

// =============================================================================
// 2. KARTU KPI
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final SupplierViewModel vm;
  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Total memakai angka dari server; tiga kartu lain dihitung dari data
    // pada halaman yang sedang tampil.
    int punyaHp = 0;
    int tanpaHp = 0;
    int punyaAlamat = 0;
    for (final s in vm.daftar) {
      if (_terisi(s.noHp)) {
        punyaHp++;
      } else {
        tanpaHp++;
      }
      if (_terisi(s.alamat)) {
        punyaAlamat++;
      }
    }

    final bool awal = vm.sedangMemuat && vm.daftar.isEmpty;
    String angka(int n) => awal ? '-' : '$n';

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total Supplier',
        nilai: awal ? '-' : '${vm.total}',
        ikon: Icons.local_shipping_outlined,
        warna: _pastelBiru,
      ),
      _KartuKpi(
        label: 'Punya No. HP',
        nilai: angka(punyaHp),
        ikon: Icons.phone_in_talk_outlined,
        warna: _pastelHijau,
      ),
      _KartuKpi(
        label: 'Belum Ada No. HP',
        nilai: angka(tanpaHp),
        ikon: Icons.phone_disabled_outlined,
        warna: _pastelKuning,
      ),
      _KartuKpi(
        label: 'Alamat Terisi',
        nilai: angka(punyaAlamat),
        ikon: Icons.location_on_outlined,
        warna: _pastelPink,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final int kolom = context.isDesktop ? 4 : 2;
            const double jarak = AppSpacing.s4;
            final double lebar = (box.maxWidth - jarak * (kolom - 1)) / kolom;

            return Wrap(
              spacing: jarak,
              runSpacing: jarak,
              children: [
                for (final k in kartu) SizedBox(width: lebar, child: k),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.s2),
        Text(
          'Total dihitung dari seluruh data; kartu lainnya dari data pada halaman ini.',
          style: tema.textTheme.bodySmall,
        ),
      ],
    );
  }
}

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
      label: '$label: $nilai',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: warna.latar,
                  borderRadius: AppRadius.xlAll,
                ),
                child: Icon(ikon, color: warna.ikon, size: 24),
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
                      style: tema.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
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
// 3. BAR PENCARIAN
// =============================================================================

class _BarCari extends StatelessWidget {
  final TextEditingController kontrol;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onBersihkan;

  const _BarCari({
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
        hintText: 'Cari nama supplier, no. HP, atau alamat...',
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
// 4. KARTU DATA (tabel / daftar + state + footer)
// =============================================================================

class _KartuData extends StatelessWidget {
  final SupplierViewModel vm;
  final String kataCari;
  final VoidCallback onTambah;
  final VoidCallback onResetCari;
  final VoidCallback onCobaLagi;
  final ValueChanged<SupplierModel> onLihat;
  final ValueChanged<SupplierModel> onUbah;
  final ValueChanged<SupplierModel> onHapus;
  final ValueChanged<int> onPindahHalaman;

  const _KartuData({
    required this.vm,
    required this.kataCari,
    required this.onTambah,
    required this.onResetCari,
    required this.onCobaLagi,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.onPindahHalaman,
  });

  @override
  Widget build(BuildContext context) {
    Widget isi;
    bool tampilFooter = false;

    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      isi = const _Skeleton();
    } else if (vm.adaError && vm.daftar.isEmpty) {
      isi = _StateKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: onCobaLagi,
      );
    } else if (vm.daftar.isEmpty) {
      if (kataCari.isNotEmpty) {
        isi = _StateKosong(
          ikon: Icons.search_off_outlined,
          judul: 'Supplier tidak ditemukan',
          pesan: 'Tidak ada supplier yang cocok dengan "$kataCari".',
          teksTombol: 'Hapus Pencarian',
          ikonTombol: Icons.close,
          onTombol: onResetCari,
        );
      } else {
        isi = _StateKosong(
          ikon: Icons.local_shipping_outlined,
          judul: 'Belum ada supplier',
          pesan: 'Tambahkan supplier pertama untuk mulai mencatat pembelian obat.',
          teksTombol: 'Tambah Supplier',
          ikonTombol: Icons.add,
          onTombol: onTambah,
        );
      }
    } else {
      tampilFooter = true;
      if (context.isMobile) {
        isi = _DaftarMobile(
          data: vm.daftar,
          onLihat: onLihat,
          onUbah: onUbah,
          onHapus: onHapus,
        );
      } else {
        isi = _TabelSupplier(
          data: vm.daftar,
          onLihat: onLihat,
          onUbah: onUbah,
          onHapus: onHapus,
        );
      }
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Garis kemajuan tipis saat data dimuat ulang (data lama tetap terlihat).
          SizedBox(
            height: 3,
            child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                ? const LinearProgressIndicator()
                : null,
          ),
          isi,
          if (tampilFooter) ...[
            const Divider(),
            _Paginasi(vm: vm, onPindah: onPindahHalaman),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Tabel (tablet & desktop) - kolom proporsional, selalu mengisi lebar penuh
// -----------------------------------------------------------------------------

const int _flexNama = 30;
const int _flexHp = 20;
const int _flexAlamat = 30;
const int _flexKontak = 20;
const double _lebarAksi = 152;

class _TabelSupplier extends StatelessWidget {
  final List<SupplierModel> data;
  final ValueChanged<SupplierModel> onLihat;
  final ValueChanged<SupplierModel> onUbah;
  final ValueChanged<SupplierModel> onHapus;

  const _TabelSupplier({
    required this.data,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final gayaHead = tema.dataTableTheme.headingTextStyle;

    Widget sel(String teks, int flex) {
      return Expanded(
        flex: flex,
        child: Text(teks, style: gayaHead),
      );
    }

    final List<Widget> baris = [];

    // Kepala tabel
    baris.add(
      Container(
        color: tema.colorScheme.surfaceContainerLow,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s3,
        ),
        child: Row(
          children: [
            sel('NAMA SUPPLIER', _flexNama),
            sel('NO. HP', _flexHp),
            sel('ALAMAT', _flexAlamat),
            sel('KONTAK', _flexKontak),
            SizedBox(
              width: _lebarAksi,
              child: Text('AKSI', style: gayaHead, textAlign: TextAlign.right),
            ),
          ],
        ),
      ),
    );

    // Isi tabel
    for (final s in data) {
      baris.add(const Divider());
      baris.add(
        InkWell(
          onTap: () => onLihat(s),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s4,
              vertical: AppSpacing.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: _flexNama,
                  child: Row(
                    children: [
                      _Avatar(nama: s.namaSupplier),
                      const SizedBox(width: AppSpacing.s3),
                      Expanded(
                        child: Text(
                          s.namaSupplier,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: _flexHp,
                  child: Text(
                    _isi(s.noHp),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  flex: _flexAlamat,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.s4),
                    child: Text(
                      _isi(s.alamat),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Expanded(
                  flex: _flexKontak,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _LencanaKontak(lengkap: _terisi(s.noHp)),
                  ),
                ),
                SizedBox(
                  width: _lebarAksi,
                  child: _TombolAksi(
                    supplier: s,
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
    }

    return Semantics(
      label: 'Tabel daftar supplier',
      container: true,
      child: Column(children: baris),
    );
  }
}

// -----------------------------------------------------------------------------
// Daftar kartu (mobile)
// -----------------------------------------------------------------------------

class _DaftarMobile extends StatelessWidget {
  final List<SupplierModel> data;
  final ValueChanged<SupplierModel> onLihat;
  final ValueChanged<SupplierModel> onUbah;
  final ValueChanged<SupplierModel> onHapus;

  const _DaftarMobile({
    required this.data,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<Widget> daftar = [];

    for (int i = 0; i < data.length; i++) {
      final s = data[i];
      if (i > 0) {
        daftar.add(const Divider());
      }
      daftar.add(
        InkWell(
          onTap: () => onLihat(s),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s3,
              AppSpacing.s2,
              AppSpacing.s3,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Avatar(nama: s.namaSupplier),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.namaSupplier,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        _isi(s.noHp),
                        style: tema.textTheme.bodyMedium,
                      ),
                      Text(
                        _isi(s.alamat),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      _LencanaKontak(lengkap: _terisi(s.noHp)),
                    ],
                  ),
                ),
                _MenuLainnya(supplier: s, onUbah: onUbah, onHapus: onHapus),
              ],
            ),
          ),
        ),
      );
    }

    return Column(children: daftar);
  }
}

// -----------------------------------------------------------------------------
// Tombol aksi baris tabel: Lihat, Ubah, Lainnya (hapus)
// -----------------------------------------------------------------------------

class _TombolAksi extends StatelessWidget {
  final SupplierModel supplier;
  final ValueChanged<SupplierModel> onLihat;
  final ValueChanged<SupplierModel> onUbah;
  final ValueChanged<SupplierModel> onHapus;

  const _TombolAksi({
    required this.supplier,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        IconButton(
          tooltip: 'Lihat detail ${supplier.namaSupplier}',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => onLihat(supplier),
        ),
        IconButton(
          tooltip: 'Ubah ${supplier.namaSupplier}',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => onUbah(supplier),
        ),
        _MenuLainnya(supplier: supplier, onUbah: onUbah, onHapus: onHapus),
      ],
    );
  }
}

/// Ikon titik tiga: menu opsi tambahan (Hapus).
class _MenuLainnya extends StatelessWidget {
  final SupplierModel supplier;
  final ValueChanged<SupplierModel> onUbah;
  final ValueChanged<SupplierModel> onHapus;

  const _MenuLainnya({
    required this.supplier,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Opsi lainnya',
      icon: const Icon(Icons.more_vert),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      onSelected: (pilihan) {
        if (pilihan == 'ubah') {
          onUbah(supplier);
        } else if (pilihan == 'hapus') {
          onHapus(supplier);
        }
      },
      itemBuilder: (context) {
        return [
          // "Ubah" hanya dimunculkan di menu pada layar mobile, karena di
          // tabel sudah ada ikon pensil tersendiri.
          if (context.isMobile)
            const PopupMenuItem<String>(
              value: 'ubah',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 20),
                  SizedBox(width: AppSpacing.s3),
                  Text('Ubah'),
                ],
              ),
            ),
          const PopupMenuItem<String>(
            value: 'hapus',
            child: Row(
              children: [
                Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
                SizedBox(width: AppSpacing.s3),
                Text('Hapus', style: TextStyle(color: AppColors.danger)),
              ],
            ),
          ),
        ];
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Potongan kecil: avatar & lencana
// -----------------------------------------------------------------------------

class _Avatar extends StatelessWidget {
  final String nama;
  const _Avatar({required this.nama});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;
    final String huruf = nama.trim().isEmpty ? '?' : nama.trim()[0].toUpperCase();

    return ExcludeSemantics(
      child: CircleAvatar(
        radius: 20,
        backgroundColor: skema.primaryContainer,
        foregroundColor: skema.onPrimaryContainer,
        child: Text(huruf, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// Lencana status kontak. Selain warna, dibedakan juga oleh ikon dan teks
/// (agar jelas bagi pengguna buta warna).
class _LencanaKontak extends StatelessWidget {
  final bool lengkap;
  const _LencanaKontak({required this.lengkap});

  @override
  Widget build(BuildContext context) {
    final Color latar = lengkap ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7);
    final Color teks = lengkap ? const Color(0xFF065F46) : const Color(0xFF92400E);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            lengkap ? Icons.check_circle_outline : Icons.error_outline,
            size: 14,
            color: teks,
          ),
          const SizedBox(width: AppSpacing.s1),
          Text(
            lengkap ? 'Ada No. HP' : 'Belum ada No. HP',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: teks,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// State: memuat (skeleton) & kosong / error
// -----------------------------------------------------------------------------

/// Kerangka tabel selama data pertama kali dimuat (lebar 100%, mengikuti bentuk tabel).
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang(double? lebar, {double tinggi = 12, int flex = 0}) {
      final Widget kotak = Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
      return flex > 0 ? Expanded(flex: flex, child: kotak) : kotak;
    }

    final List<Widget> baris = [];
    for (int i = 0; i < 6; i++) {
      if (i > 0) {
        baris.add(const Divider());
      }
      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.s3),
              batang(null, flex: 3),
              const SizedBox(width: AppSpacing.s6),
              batang(null, flex: 2),
              if (!context.isMobile) ...[
                const SizedBox(width: AppSpacing.s6),
                batang(null, flex: 3),
              ],
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Memuat data supplier',
      child: ExcludeSemantics(child: Column(children: baris)),
    );
  }
}

/// Tampilan di tengah kartu: kosong / tidak ada hasil / error.
class _StateKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _StateKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
    required this.ikonTombol,
    required this.onTombol,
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
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(ikon, size: 32, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                judul,
                style: tema.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.s4),
              OutlinedButton.icon(
                onPressed: onTombol,
                icon: Icon(ikonTombol, size: 18),
                label: Text(teksTombol),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 5. FOOTER PAGINASI
// =============================================================================

class _Paginasi extends StatelessWidget {
  final SupplierViewModel vm;
  final ValueChanged<int> onPindah;

  const _Paginasi({required this.vm, required this.onPindah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final int sekarang = vm.halamanSekarang < 1 ? 1 : vm.halamanSekarang;
    final int terakhir = vm.halamanTerakhir < 1 ? 1 : vm.halamanTerakhir;

    // Tombol dinonaktifkan di halaman batas dan saat data sedang dimuat.
    final bool bisaMundur = sekarang > 1 && !vm.sedangMemuat;
    final bool bisaMaju = sekarang < terakhir && !vm.sedangMemuat;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Halaman $sekarang dari $terakhir - Total ${vm.total} data',
              style: tema.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: bisaMundur ? () => onPindah(sekarang - 1) : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: bisaMaju ? () => onPindah(sekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// true jika teks tidak null dan tidak kosong.
bool _terisi(String? teks) {
  return teks != null && teks.trim().isNotEmpty;
}

/// Teks untuk ditampilkan; strip (-) jika kosong.
String _isi(String? teks) {
  if (!_terisi(teks)) {
    return '-';
  }
  return teks!.trim();
}