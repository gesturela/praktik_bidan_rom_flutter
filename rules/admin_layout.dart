import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_theme.dart';
import '../../routes/app_routes.dart';
import '../../view_models/auth/auth_view_model.dart';
import '../partials/notifier.dart';

/// Layout peran Admin. Dipakai oleh ShellRoute admin di app_router.dart.
///
/// File ini berdiri sendiri (tidak bergantung pada layout peran lain).
///  - Layar lebar  (>= Breakpoints.lg): sidebar tetap di kiri.
///  - Layar sempit (<  Breakpoints.lg): sidebar masuk ke Drawer (tombol menu).
class AdminLayout extends StatelessWidget {
  final Widget child; // isi halaman (dari ShellRoute)

  const AdminLayout({super.key, required this.child});

  // ---------------------------------------------------------------------------
  // DAFTAR MENU
  // ---------------------------------------------------------------------------
  static const List<_GrupMenu> _menu = [
    _GrupMenu(
      item: [
        _ItemMenu('Dashboard', Icons.dashboard_outlined, AppRoutes.adminDashboard),
      ],
    ),
    _GrupMenu(
      judul: 'Akun',
      item: [
        _ItemMenu('Peran', Icons.badge_outlined, AppRoutes.adminPeran),
        _ItemMenu('Pengguna', Icons.manage_accounts_outlined, AppRoutes.adminPengguna),
      ],
    ),
    _GrupMenu(
      judul: 'Master Data',
      item: [
        _ItemMenu('Layanan', Icons.medical_services_outlined, AppRoutes.adminLayanan),
        _ItemMenu('Jenis Imunisasi', Icons.vaccines_outlined, AppRoutes.adminJenisImunisasi),
        _ItemMenu('Metode KB', Icons.family_restroom_outlined, AppRoutes.adminMetodeKb),
        _ItemMenu('Obat', Icons.medication_outlined, AppRoutes.adminObat),
        _ItemMenu('Stok Obat', Icons.inventory_2_outlined, AppRoutes.adminObatStok),
        _ItemMenu('Supplier', Icons.local_shipping_outlined, AppRoutes.adminSupplier),
      ],
    ),
    _GrupMenu(
      judul: 'Data Pasien',
      item: [
        _ItemMenu('Pasien', Icons.people_outline, AppRoutes.adminPasien),
        _ItemMenu('Alergi Pasien', Icons.report_problem_outlined, AppRoutes.adminAlergi),
        _ItemMenu('Riwayat Pasien', Icons.history, AppRoutes.adminRiwayatPasien),
        _ItemMenu('Kehamilan', Icons.pregnant_woman_outlined, AppRoutes.adminKehamilan),
      ],
    ),
    _GrupMenu(
      judul: 'Pengawasan',
      item: [
        _ItemMenu('Kunjungan', Icons.event_note_outlined, AppRoutes.adminKunjungan),
        _ItemMenu('Pemeriksaan', Icons.monitor_heart_outlined, AppRoutes.adminPemeriksaan),
        _ItemMenu('Transaksi', Icons.receipt_long_outlined, AppRoutes.adminTransaksi),
        _ItemMenu('Pembelian Obat', Icons.shopping_cart_outlined, AppRoutes.adminPembelianObat),
        _ItemMenu('Penyesuaian Stok', Icons.tune_outlined, AppRoutes.adminPenyesuaianStok),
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

  const _GrupMenu({
    this.judul,
    required this.item,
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
                    child: const Icon(Icons.admin_panel_settings_outlined),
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
                        Text('Admin', style: tema.textTheme.bodySmall),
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