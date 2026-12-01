import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_theme.dart';
import '../../routes/app_routes.dart';
import '../../view_models/auth/auth_view_model.dart';
import '../partials/notifier.dart';

/// Layout peran Owner (hanya membaca laporan). Laporan dikelompokkan jadi 6 grup
/// yang bisa dibuka/ditutup. Dipakai oleh ShellRoute owner di app_router.dart.
///
/// File ini berdiri sendiri (tidak bergantung pada layout peran lain).
///  - Layar lebar  (>= Breakpoints.lg): sidebar tetap di kiri.
///  - Layar sempit (<  Breakpoints.lg): sidebar masuk ke Drawer (tombol menu).
class OwnerLayout extends StatelessWidget {
  final Widget child; // isi halaman (dari ShellRoute)

  const OwnerLayout({super.key, required this.child});

  // ---------------------------------------------------------------------------
  // DAFTAR MENU
  // ---------------------------------------------------------------------------
  static const List<_GrupMenu> _menu = [
    _GrupMenu(
      item: [
        _ItemMenu('Dashboard', Icons.dashboard_outlined, AppRoutes.ownerDashboard),
        _ItemMenu('Katalog Laporan', Icons.library_books_outlined, AppRoutes.ownerLaporan),
        _ItemMenu('Ringkasan', Icons.summarize_outlined, AppRoutes.ownerLaporanRingkasan),
        _ItemMenu('Ekspor', Icons.download_outlined, AppRoutes.ownerLaporanEkspor),
      ],
    ),
    _GrupMenu(
      judul: 'Keuangan',
      bisaDilipat: true,
      item: [
        _ItemMenu('Pendapatan Harian', Icons.payments_outlined, AppRoutes.ownerLaporanKeuanganPendapatanHarian),
        _ItemMenu('Pendapatan Bulanan', Icons.payments_outlined, AppRoutes.ownerLaporanKeuanganPendapatanBulanan),
        _ItemMenu('Pendapatan Tahunan', Icons.payments_outlined, AppRoutes.ownerLaporanKeuanganPendapatanTahunan),
        _ItemMenu('Per Layanan', Icons.medical_services_outlined, AppRoutes.ownerLaporanKeuanganPerLayanan),
        _ItemMenu('Per Obat', Icons.medication_outlined, AppRoutes.ownerLaporanKeuanganPerObat),
        _ItemMenu('Per Metode Bayar', Icons.credit_card_outlined, AppRoutes.ownerLaporanKeuanganPerMetodeBayar),
        _ItemMenu('Per Kasir', Icons.point_of_sale_outlined, AppRoutes.ownerLaporanKeuanganPerKasir),
        _ItemMenu('Daftar Transaksi', Icons.receipt_long_outlined, AppRoutes.ownerLaporanKeuanganTransaksi),
        _ItemMenu('Transaksi Batal', Icons.cancel_outlined, AppRoutes.ownerLaporanKeuanganTransaksiBatal),
        _ItemMenu('Pengeluaran Pembelian', Icons.shopping_cart_outlined, AppRoutes.ownerLaporanKeuanganPengeluaranPembelian),
        _ItemMenu('Laba Rugi', Icons.balance_outlined, AppRoutes.ownerLaporanKeuanganLabaRugi),
      ],
    ),
    _GrupMenu(
      judul: 'Kunjungan',
      bisaDilipat: true,
      item: [
        _ItemMenu('Harian', Icons.today_outlined, AppRoutes.ownerLaporanKunjunganHarian),
        _ItemMenu('Bulanan', Icons.calendar_month_outlined, AppRoutes.ownerLaporanKunjunganBulanan),
        _ItemMenu('Per Layanan', Icons.medical_services_outlined, AppRoutes.ownerLaporanKunjunganPerLayanan),
        _ItemMenu('Per Status', Icons.flag_outlined, AppRoutes.ownerLaporanKunjunganPerStatus),
        _ItemMenu('Jam Sibuk', Icons.schedule_outlined, AppRoutes.ownerLaporanKunjunganJamSibuk),
        _ItemMenu('Waktu Tunggu', Icons.hourglass_empty_outlined, AppRoutes.ownerLaporanKunjunganWaktuTunggu),
      ],
    ),
    _GrupMenu(
      judul: 'Pasien',
      bisaDilipat: true,
      item: [
        _ItemMenu('Pasien Baru', Icons.person_add_alt_outlined, AppRoutes.ownerLaporanPasienBaru),
        _ItemMenu('Kunjungan Ulang', Icons.repeat_outlined, AppRoutes.ownerLaporanPasienKunjunganUlang),
        _ItemMenu('Demografi', Icons.groups_outlined, AppRoutes.ownerLaporanPasienDemografi),
      ],
    ),
    _GrupMenu(
      judul: 'Klinis',
      bisaDilipat: true,
      item: [
        _ItemMenu('Imunisasi', Icons.vaccines_outlined, AppRoutes.ownerLaporanKlinisImunisasi),
        _ItemMenu('KB', Icons.family_restroom_outlined, AppRoutes.ownerLaporanKlinisKb),
        _ItemMenu('Kehamilan', Icons.pregnant_woman_outlined, AppRoutes.ownerLaporanKlinisKehamilan),
        _ItemMenu('Diagnosa Terbanyak', Icons.biotech_outlined, AppRoutes.ownerLaporanKlinisDiagnosaTerbanyak),
        _ItemMenu('Jadwal Kontrol', Icons.event_repeat_outlined, AppRoutes.ownerLaporanKlinisJadwalKontrol),
      ],
    ),
    _GrupMenu(
      judul: 'Kinerja',
      bisaDilipat: true,
      item: [
        _ItemMenu('Kinerja Bidan', Icons.health_and_safety_outlined, AppRoutes.ownerLaporanKinerjaBidan),
        _ItemMenu('Kinerja Staf', Icons.support_agent_outlined, AppRoutes.ownerLaporanKinerjaStaf),
      ],
    ),
    _GrupMenu(
      judul: 'Obat & Stok',
      bisaDilipat: true,
      item: [
        _ItemMenu('Stok Obat', Icons.inventory_2_outlined, AppRoutes.ownerLaporanObatStok),
        _ItemMenu('Stok Menipis', Icons.warning_amber_outlined, AppRoutes.ownerLaporanObatStokMenipis),
        _ItemMenu('Obat Terlaris', Icons.trending_up_outlined, AppRoutes.ownerLaporanObatTerlaris),
        _ItemMenu('Pembelian Obat', Icons.shopping_cart_outlined, AppRoutes.ownerLaporanObatPembelian),
        _ItemMenu('Per Supplier', Icons.local_shipping_outlined, AppRoutes.ownerLaporanObatPerSupplier),
        _ItemMenu('Penyesuaian Stok', Icons.tune_outlined, AppRoutes.ownerLaporanObatPenyesuaianStok),
      ],
    ),
  ];

  // ---------------------------------------------------------------------------
  // FUNGSI BANTU
  // ---------------------------------------------------------------------------

  /// Menentukan menu mana yang sedang aktif.
  /// Sebuah menu cocok jika path-nya sama, atau path saat ini diawali path menu
  /// tersebut + '/'. Jika ada beberapa yang cocok, diambil yang paling panjang
  /// (contoh: /admin/obat/stok lebih spesifik daripada /admin/obat).
  _ItemMenu? _cariMenuAktif(String pathSekarang) {
    _ItemMenu? terbaik;

    for (final grup in _menu) {
      for (final item in grup.item) {
        final bool sama = pathSekarang == item.path;
        final bool anak = pathSekarang.startsWith('${item.path}/');

        if (sama || anak) {
          if (terbaik == null || item.path.length > terbaik.path.length) {
            terbaik = item;
          }
        }
      }
    }

    return terbaik;
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final String pathSekarang = GoRouterState.of(context).uri.path;
    final _ItemMenu? aktif = _cariMenuAktif(pathSekarang);
    final String judulHalaman = aktif == null ? 'Praktik Bidan Rom' : aktif.label;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool layarLebar = constraints.maxWidth >= Breakpoints.lg;

        // ---- Layar lebar: sidebar tetap di kiri
        if (layarLebar) {
          return Scaffold(
            appBar: AppBar(
              title: Text(judulHalaman, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            body: Row(
              children: [
                SizedBox(
                  width: 264,
                  child: _Sidebar(menu: _menu, aktif: aktif, dalamDrawer: false),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: child),
              ],
            ),
          );
        }

        // ---- Layar sempit: sidebar masuk Drawer
        return Scaffold(
          appBar: AppBar(
              title: Text(judulHalaman, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          drawer: Drawer(
            child: _Sidebar(menu: _menu, aktif: aktif, dalamDrawer: true),
          ),
          body: child,
        );
      },
    );
  }
}

// =============================================================================
// MODEL MENU
// =============================================================================

/// Satu baris menu.
class _ItemMenu {
  final String label;
  final IconData ikon;
  final String path;

  const _ItemMenu(this.label, this.ikon, this.path);
}

/// Sekelompok menu dengan judul (judul boleh kosong).
class _GrupMenu {
  final String? judul;
  final List<_ItemMenu> item;
  final bool bisaDilipat; // true -> bisa dibuka/ditutup

  const _GrupMenu({
    this.judul,
    required this.item,
    this.bisaDilipat = false,
  });
}

// =============================================================================
// SIDEBAR
// =============================================================================

class _Sidebar extends StatelessWidget {
  final List<_GrupMenu> menu;
  final _ItemMenu? aktif;
  final bool dalamDrawer;

  const _Sidebar({
    required this.menu,
    required this.aktif,
    required this.dalamDrawer,
  });

  /// Dipanggil saat menu ditekan.
  void _pindahHalaman(BuildContext context, String path) {
    if (dalamDrawer) {
      Navigator.pop(context); // tutup drawer dulu
    }
    context.go(path);
  }

  /// Dipanggil saat tombol Keluar ditekan.
  Future<void> _keluar(BuildContext context) async {
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Keluar?',
      pesan: 'Anda akan keluar dari akun ini.',
      teksYa: 'Keluar',
      warnaYa: AppColors.danger,
    );

    if (yakin == false) {
      return;
    }
    if (!context.mounted) {
      return;
    }

    // Setelah logout, router otomatis mengarahkan ke /login.
    await context.read<AuthViewModel>().logout();
  }

  /// Apakah grup ini berisi menu yang sedang aktif?
  bool _grupBerisiAktif(_GrupMenu grup) {
    if (aktif == null) {
      return false;
    }
    for (final item in grup.item) {
      if (item.path == aktif!.path) {
        return true;
      }
    }
    return false;
  }

  /// Satu baris menu.
  Widget _buatItem(BuildContext context, _ItemMenu item) {
    final bool sedangAktif = aktif != null && aktif!.path == item.path;
    final skema = Theme.of(context).colorScheme;

    // Penanda menu aktif TIDAK hanya warna (agar jelas bagi pengguna buta warna):
    //  1) garis vertikal di kiri, 2) latar berwarna, 3) teks lebih tebal.
    // Tinggi ListTile standar (>= 48 dp) agar mudah disentuh jari.
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: 2,
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(
              color: sedangAktif ? skema.primary : Colors.transparent,
              borderRadius: AppRadius.smAll,
            ),
          ),
          const SizedBox(width: AppSpacing.s1),
          Expanded(
            child: ListTile(
              selected: sedangAktif,
              selectedColor: skema.onPrimaryContainer,
              selectedTileColor: skema.primaryContainer,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
              leading: Icon(item.ikon, size: 22),
              title: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: sedangAktif ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              onTap: () => _pindahHalaman(context, item.path),
            ),
          ),
        ],
      ),
    );
  }

  /// Seluruh isi daftar menu (disusun dengan perulangan biasa).
  List<Widget> _buatDaftarMenu(BuildContext context) {
    final List<Widget> daftar = [];
    final tema = Theme.of(context);

    for (final grup in menu) {
      // Isi grup -> daftar baris menu
      final List<Widget> baris = [];
      for (final item in grup.item) {
        baris.add(_buatItem(context, item));
      }

      if (grup.judul == null) {
        // Tanpa judul: langsung tampilkan menunya
        daftar.addAll(baris);
      } else if (grup.bisaDilipat) {
        // Dengan judul, bisa dibuka/ditutup
        daftar.add(
          ExpansionTile(
            key: ValueKey(grup.judul),
            title: Text(
              grup.judul!,
              style: tema.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            initiallyExpanded: _grupBerisiAktif(grup),
            shape: const Border(),
            collapsedShape: const Border(),
            children: baris,
          ),
        );
      } else {
        // Dengan judul biasa (selalu terbuka)
        daftar.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s4,
              AppSpacing.s4,
              AppSpacing.s4,
              AppSpacing.s1,
            ),
            child: Text(
              grup.judul!.toUpperCase(),
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ),
        );
        daftar.addAll(baris);
      }
    }

    return daftar;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    // Semantics: pembaca layar mengenali area ini sebagai menu navigasi.
    return Semantics(
      container: true,
      label: 'Menu navigasi',
      child: Container(
      color: tema.colorScheme.surface,
      child: SafeArea(
        child: Column(
          children: [
            // ---- Kepala: nama aplikasi + peran
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: tema.colorScheme.primaryContainer,
                    foregroundColor: tema.colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.storefront_outlined),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Praktik Bidan Rom',
                          style: tema.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text('Owner', style: tema.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // ---- Daftar menu (bisa di-scroll)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
                children: _buatDaftarMenu(context),
              ),
            ),

            // ---- Kaki: tombol keluar
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s2),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: const Text(
                  'Keluar',
                  style: TextStyle(color: AppColors.danger),
                ),
                onTap: () => _keluar(context),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
