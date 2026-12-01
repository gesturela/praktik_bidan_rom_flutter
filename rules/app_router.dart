import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../view_models/auth/auth_view_model.dart';
import '../view_models/owner/laporan/keuangan/laba_rugi_view_model.dart';
import '../view_models/owner/laporan/laporan_ringkasan_view_model.dart';
import '../views/layouts/admin_layout.dart';
import '../views/layouts/bidan_layout.dart';
import '../views/layouts/staf_layout.dart';
import '../views/layouts/owner_layout.dart';
import '../views/auth/login_view.dart';
import '../views/admin/alergi/create.dart';
import '../views/admin/alergi/edit.dart';
import '../views/admin/alergi/index.dart';
import '../views/admin/alergi/show.dart';
import '../views/admin/dashboard/index.dart';
import '../views/admin/jenis_imunisasi/create.dart';
import '../views/admin/jenis_imunisasi/edit.dart';
import '../views/admin/jenis_imunisasi/index.dart';
import '../views/admin/jenis_imunisasi/show.dart';
import '../views/admin/kehamilan/create.dart';
import '../views/admin/kehamilan/edit.dart';
import '../views/admin/kehamilan/index.dart';
import '../views/admin/kehamilan/show.dart';
import '../views/admin/kunjungan/index.dart';
import '../views/admin/kunjungan/show.dart';
import '../views/admin/layanan/create.dart';
import '../views/admin/layanan/edit.dart';
import '../views/admin/layanan/index.dart';
import '../views/admin/layanan/show.dart';
import '../views/admin/metode_kb/create.dart';
import '../views/admin/metode_kb/edit.dart';
import '../views/admin/metode_kb/index.dart';
import '../views/admin/metode_kb/show.dart';
import '../views/admin/obat/create.dart';
import '../views/admin/obat/edit.dart';
import '../views/admin/obat/index.dart';
import '../views/admin/obat/show.dart';
import '../views/admin/obat/stok/index.dart';
import '../views/admin/pasien/create.dart';
import '../views/admin/pasien/edit.dart';
import '../views/admin/pasien/index.dart';
import '../views/admin/pasien/show.dart';
import '../views/admin/pembelian_obat/index.dart';
import '../views/admin/pembelian_obat/show.dart';
import '../views/admin/pemeriksaan/index.dart';
import '../views/admin/pemeriksaan/show.dart';
import '../views/admin/pengguna/create.dart';
import '../views/admin/pengguna/edit.dart';
import '../views/admin/pengguna/index.dart';
import '../views/admin/pengguna/show.dart';
import '../views/admin/penyesuaian_stok/index.dart';
import '../views/admin/penyesuaian_stok/show.dart';
import '../views/admin/peran/create.dart';
import '../views/admin/peran/edit.dart';
import '../views/admin/peran/index.dart';
import '../views/admin/peran/show.dart';
import '../views/admin/riwayat_pasien/index.dart';
import '../views/admin/supplier/create.dart';
import '../views/admin/supplier/edit.dart';
import '../views/admin/supplier/index.dart';
import '../views/admin/supplier/show.dart';
import '../views/admin/transaksi/index.dart';
import '../views/admin/transaksi/show.dart';
import '../views/bidan/alergi/create.dart';
import '../views/bidan/alergi/edit.dart';
import '../views/bidan/alergi/index.dart';
import '../views/bidan/alergi/show.dart';
import '../views/bidan/antrian/index.dart';
import '../views/bidan/antrian/show.dart';
import '../views/bidan/dashboard/index.dart';
import '../views/bidan/imunisasi/create.dart';
import '../views/bidan/imunisasi/edit.dart';
import '../views/bidan/imunisasi/index.dart';
import '../views/bidan/imunisasi/show.dart';
import '../views/bidan/jadwal_kontrol/index.dart';
import '../views/bidan/kb/create.dart';
import '../views/bidan/kb/edit.dart';
import '../views/bidan/kb/index.dart';
import '../views/bidan/kb/show.dart';
import '../views/bidan/kehamilan/create.dart';
import '../views/bidan/kehamilan/edit.dart';
import '../views/bidan/kehamilan/index.dart';
import '../views/bidan/kehamilan/show.dart';
import '../views/bidan/pasien/edit.dart';
import '../views/bidan/pasien/index.dart';
import '../views/bidan/pasien/show.dart';
import '../views/bidan/pemeriksaan/create.dart';
import '../views/bidan/pemeriksaan/edit.dart';
import '../views/bidan/pemeriksaan/index.dart';
import '../views/bidan/pemeriksaan/show.dart';
import '../views/bidan/resep/create.dart';
import '../views/bidan/resep/edit.dart';
import '../views/bidan/resep/index.dart';
import '../views/bidan/resep/show.dart';
import '../views/bidan/riwayat_kunjungan/index.dart';
import '../views/bidan/riwayat_kunjungan/show.dart';
import '../views/bidan/riwayat_pasien/index.dart';
import '../views/owner/dashboard/index.dart';
import '../views/owner/laporan/ekspor/index.dart';
import '../views/owner/laporan/index.dart';
import '../views/owner/laporan/keuangan/laba_rugi/index.dart';
import '../views/owner/laporan/keuangan/pendapatan_bulanan/index.dart';
import '../views/owner/laporan/keuangan/pendapatan_harian/index.dart';
import '../views/owner/laporan/keuangan/pendapatan_tahunan/index.dart';
import '../views/owner/laporan/keuangan/pengeluaran_pembelian/index.dart';
import '../views/owner/laporan/keuangan/per_kasir/index.dart';
import '../views/owner/laporan/keuangan/per_layanan/index.dart';
import '../views/owner/laporan/keuangan/per_metode_bayar/index.dart';
import '../views/owner/laporan/keuangan/per_obat/index.dart';
import '../views/owner/laporan/keuangan/transaksi/index.dart';
import '../views/owner/laporan/keuangan/transaksi_batal/index.dart';
import '../views/owner/laporan/kinerja/bidan/index.dart';
import '../views/owner/laporan/kinerja/staf/index.dart';
import '../views/owner/laporan/klinis/diagnosa_terbanyak/index.dart';
import '../views/owner/laporan/klinis/imunisasi/index.dart';
import '../views/owner/laporan/klinis/jadwal_kontrol/index.dart';
import '../views/owner/laporan/klinis/kb/index.dart';
import '../views/owner/laporan/klinis/kehamilan/index.dart';
import '../views/owner/laporan/kunjungan/bulanan/index.dart';
import '../views/owner/laporan/kunjungan/harian/index.dart';
import '../views/owner/laporan/kunjungan/jam_sibuk/index.dart';
import '../views/owner/laporan/kunjungan/per_layanan/index.dart';
import '../views/owner/laporan/kunjungan/per_status/index.dart';
import '../views/owner/laporan/kunjungan/waktu_tunggu/index.dart';
import '../views/owner/laporan/obat/pembelian/index.dart';
import '../views/owner/laporan/obat/penyesuaian_stok/index.dart';
import '../views/owner/laporan/obat/per_supplier/index.dart';
import '../views/owner/laporan/obat/stok/index.dart';
import '../views/owner/laporan/obat/stok_menipis/index.dart';
import '../views/owner/laporan/obat/terlaris/index.dart';
import '../views/owner/laporan/pasien/baru/index.dart';
import '../views/owner/laporan/pasien/demografi/index.dart';
import '../views/owner/laporan/pasien/kunjungan_ulang/index.dart';
import '../views/owner/laporan/ringkasan/index.dart';
import '../views/staf/alergi/create.dart';
import '../views/staf/alergi/edit.dart';
import '../views/staf/alergi/index.dart';
import '../views/staf/alergi/show.dart';
import '../views/staf/antrian/index.dart';
import '../views/staf/antrian/layar/index.dart';
import '../views/staf/dashboard/index.dart';
import '../views/staf/jadwal_kontrol/index.dart';
import '../views/staf/kehamilan/create.dart';
import '../views/staf/kehamilan/edit.dart';
import '../views/staf/kehamilan/index.dart';
import '../views/staf/kehamilan/show.dart';
import '../views/staf/kunjungan/create.dart';
import '../views/staf/kunjungan/edit.dart';
import '../views/staf/kunjungan/index.dart';
import '../views/staf/kunjungan/show.dart';
import '../views/staf/kunjungan_layanan/create.dart';
import '../views/staf/kunjungan_layanan/index.dart';
import '../views/staf/obat/create.dart';
import '../views/staf/obat/edit.dart';
import '../views/staf/obat/index.dart';
import '../views/staf/obat/show.dart';
import '../views/staf/obat/stok/index.dart';
import '../views/staf/pasien/create.dart';
import '../views/staf/pasien/edit.dart';
import '../views/staf/pasien/index.dart';
import '../views/staf/pasien/show.dart';
import '../views/staf/pembelian_obat/create.dart';
import '../views/staf/pembelian_obat/edit.dart';
import '../views/staf/pembelian_obat/index.dart';
import '../views/staf/pembelian_obat/show.dart';
import '../views/staf/penyesuaian_stok/create.dart';
import '../views/staf/penyesuaian_stok/index.dart';
import '../views/staf/penyesuaian_stok/show.dart';
import '../views/staf/riwayat_pasien/index.dart';
import '../views/staf/struk/index.dart';
import '../views/staf/supplier/create.dart';
import '../views/staf/supplier/edit.dart';
import '../views/staf/supplier/index.dart';
import '../views/staf/supplier/show.dart';
import '../views/staf/tagihan/index.dart';
import '../views/staf/tagihan/show.dart';
import '../views/staf/transaksi/create.dart';
import '../views/staf/transaksi/index.dart';
import '../views/staf/transaksi/show.dart';
import 'app_routes.dart';

/// Router utama aplikasi.
///
/// Aturan redirect (dicek berurutan dari atas ke bawah):
///  1. Belum login           -> paksa ke halaman login.
///  2. Sudah login, tapi membuka /login atau '/' -> ke dashboard peran.
///  3. Membuka area peran lain (mis. staf membuka /admin/...) -> ke dashboard peran sendiri.
///  4. Selain itu            -> boleh lanjut (return null).
///
/// CATATAN: `auth.isLoggedIn` dan `auth.peran` harus ada di AuthViewModel.
/// Ubah namanya di sini bila di AuthViewModel berbeda.
GoRouter createRouter(AuthViewModel auth) {
  return GoRouter(
    initialLocation: AppRoutes.root,
    refreshListenable: auth,
    redirect: (context, state) {
      final String path = state.uri.path;
      final bool sudahLogin = auth.isLoggedIn;
      final String peran = (auth.peran ?? '').toLowerCase();
      final String home = AppRoutes.homeOf(peran);

      // 1. Belum login (atau peran tidak dikenal)
      if (sudahLogin == false || home == AppRoutes.login) {
        if (path == AppRoutes.login) {
          return null; // sudah di halaman login, tidak perlu pindah
        }
        return AppRoutes.login;
      }

      // 2. Sudah login tapi masih di login / halaman awal
      if (path == AppRoutes.login || path == AppRoutes.root) {
        return home;
      }

      // 3. Cegah akses ke area peran lain
      if (path.startsWith(AppRoutes.adminPrefix) && peran != 'admin') {
        return home;
      }
      if (path.startsWith(AppRoutes.bidanPrefix) && peran != 'bidan') {
        return home;
      }
      if (path.startsWith(AppRoutes.stafPrefix) && peran != 'staf') {
        return home;
      }
      if (path.startsWith(AppRoutes.ownerPrefix) && peran != 'owner') {
        return home;
      }

      // 4. Boleh lanjut
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Halaman tidak ditemukan')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.uri.toString()),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go(AppRoutes.root),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginView(),
      ),
      // Monitor ruang tunggu (tanpa layout).
      GoRoute(
        path: AppRoutes.stafAntrianLayar,
        builder: (context, state) => const StafAntrianLayarIndex(),
      ),

      // ---------- ADMIN ----------
      ShellRoute(
        builder: (context, state, child) => AdminLayout(child: child),
        routes: [
        GoRoute(
          path: AppRoutes.adminDashboard,
          builder: (context, state) => const AdminDashboardIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPeran,
          builder: (context, state) => const AdminPeranIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPeranCreate,
          builder: (context, state) => const AdminPeranCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminPeranShow,
          builder: (context, state) => AdminPeranShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPeranEdit,
          builder: (context, state) => AdminPeranEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPengguna,
          builder: (context, state) => const AdminPenggunaIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPenggunaCreate,
          builder: (context, state) => const AdminPenggunaCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminPenggunaShow,
          builder: (context, state) => AdminPenggunaShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPenggunaEdit,
          builder: (context, state) => AdminPenggunaEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminLayanan,
          builder: (context, state) => const AdminLayananIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminLayananCreate,
          builder: (context, state) => const AdminLayananCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminLayananShow,
          builder: (context, state) => AdminLayananShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminLayananEdit,
          builder: (context, state) => AdminLayananEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminJenisImunisasi,
          builder: (context, state) => const AdminJenisImunisasiIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminJenisImunisasiCreate,
          builder: (context, state) => const AdminJenisImunisasiCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminJenisImunisasiShow,
          builder: (context, state) => AdminJenisImunisasiShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminJenisImunisasiEdit,
          builder: (context, state) => AdminJenisImunisasiEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminMetodeKb,
          builder: (context, state) => const AdminMetodeKbIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminMetodeKbCreate,
          builder: (context, state) => const AdminMetodeKbCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminMetodeKbShow,
          builder: (context, state) => AdminMetodeKbShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminMetodeKbEdit,
          builder: (context, state) => AdminMetodeKbEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminObat,
          builder: (context, state) => const AdminObatIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminObatCreate,
          builder: (context, state) => const AdminObatCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminObatStok,
          builder: (context, state) => const AdminObatStokIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminObatShow,
          builder: (context, state) => AdminObatShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminObatEdit,
          builder: (context, state) => AdminObatEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminSupplier,
          builder: (context, state) => const AdminSupplierIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminSupplierCreate,
          builder: (context, state) => const AdminSupplierCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminSupplierShow,
          builder: (context, state) => AdminSupplierShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminSupplierEdit,
          builder: (context, state) => AdminSupplierEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPasien,
          builder: (context, state) => const AdminPasienIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPasienCreate,
          builder: (context, state) => const AdminPasienCreate(),
        ),
        GoRoute(
          path: AppRoutes.adminPasienShow,
          builder: (context, state) => AdminPasienShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPasienEdit,
          builder: (context, state) => AdminPasienEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminAlergi,
          builder: (context, state) => AdminAlergiIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.adminAlergiCreate,
          builder: (context, state) => AdminAlergiCreate(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.adminAlergiShow,
          builder: (context, state) => AdminAlergiShow(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.adminAlergiEdit,
          builder: (context, state) => AdminAlergiEdit(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.adminRiwayatPasien,
          builder: (context, state) => AdminRiwayatPasienIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.adminKehamilan,
          builder: (context, state) => const AdminKehamilanIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminKehamilanCreate,
          builder: (context, state) => AdminKehamilanCreate(pasienId: state.uri.queryParameters['pasien_id']),
        ),
        GoRoute(
          path: AppRoutes.adminKehamilanShow,
          builder: (context, state) => AdminKehamilanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminKehamilanEdit,
          builder: (context, state) => AdminKehamilanEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminKunjungan,
          builder: (context, state) => const AdminKunjunganIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminKunjunganShow,
          builder: (context, state) => AdminKunjunganShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPemeriksaan,
          builder: (context, state) => const AdminPemeriksaanIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPemeriksaanShow,
          builder: (context, state) => AdminPemeriksaanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminTransaksi,
          builder: (context, state) => const AdminTransaksiIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminTransaksiShow,
          builder: (context, state) => AdminTransaksiShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPembelianObat,
          builder: (context, state) => const AdminPembelianObatIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPembelianObatShow,
          builder: (context, state) => AdminPembelianObatShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.adminPenyesuaianStok,
          builder: (context, state) => const AdminPenyesuaianStokIndex(),
        ),
        GoRoute(
          path: AppRoutes.adminPenyesuaianStokShow,
          builder: (context, state) => AdminPenyesuaianStokShow(id: state.pathParameters['id']!),
        ),
        ],
      ),

      // ---------- BIDAN ----------
      ShellRoute(
        builder: (context, state, child) => BidanLayout(child: child),
        routes: [
        GoRoute(
          path: AppRoutes.bidanDashboard,
          builder: (context, state) => const BidanDashboardIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanAntrian,
          builder: (context, state) => const BidanAntrianIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanAntrianShow,
          builder: (context, state) => BidanAntrianShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanRiwayatKunjungan,
          builder: (context, state) => const BidanRiwayatKunjunganIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanRiwayatKunjunganShow,
          builder: (context, state) => BidanRiwayatKunjunganShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanPasien,
          builder: (context, state) => const BidanPasienIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanPasienShow,
          builder: (context, state) => BidanPasienShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanPasienEdit,
          builder: (context, state) => BidanPasienEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanAlergi,
          builder: (context, state) => BidanAlergiIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanAlergiCreate,
          builder: (context, state) => BidanAlergiCreate(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanAlergiShow,
          builder: (context, state) => BidanAlergiShow(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanAlergiEdit,
          builder: (context, state) => BidanAlergiEdit(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanRiwayatPasien,
          builder: (context, state) => BidanRiwayatPasienIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanKehamilan,
          builder: (context, state) => const BidanKehamilanIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanKehamilanCreate,
          builder: (context, state) => BidanKehamilanCreate(pasienId: state.uri.queryParameters['pasien_id']),
        ),
        GoRoute(
          path: AppRoutes.bidanKehamilanShow,
          builder: (context, state) => BidanKehamilanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanKehamilanEdit,
          builder: (context, state) => BidanKehamilanEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanPemeriksaan,
          builder: (context, state) => const BidanPemeriksaanIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanPemeriksaanCreate,
          builder: (context, state) => BidanPemeriksaanCreate(
              kunjunganId: state.uri.queryParameters['kunjungan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanPemeriksaanShow,
          builder: (context, state) => BidanPemeriksaanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanPemeriksaanEdit,
          builder: (context, state) => BidanPemeriksaanEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.bidanKb,
          builder: (context, state) => const BidanKbIndex(),
        ),
        GoRoute(
          path: AppRoutes.bidanResep,
          builder: (context, state) => BidanResepIndex(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanResepCreate,
          builder: (context, state) => BidanResepCreate(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanResepShow,
          builder: (context, state) => BidanResepShow(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
              obatId: state.uri.queryParameters['obat_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanResepEdit,
          builder: (context, state) => BidanResepEdit(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
              obatId: state.uri.queryParameters['obat_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanImunisasi,
          builder: (context, state) => BidanImunisasiIndex(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanImunisasiCreate,
          builder: (context, state) => BidanImunisasiCreate(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanImunisasiShow,
          builder: (context, state) => BidanImunisasiShow(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
              jenisImunisasiId: state.uri.queryParameters['jenis_imunisasi_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanImunisasiEdit,
          builder: (context, state) => BidanImunisasiEdit(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
              jenisImunisasiId: state.uri.queryParameters['jenis_imunisasi_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanKbCreate,
          builder: (context, state) => BidanKbCreate(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanKbShow,
          builder: (context, state) => BidanKbShow(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanKbEdit,
          builder: (context, state) => BidanKbEdit(
              pemeriksaanId: state.uri.queryParameters['pemeriksaan_id'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.bidanJadwalKontrol,
          builder: (context, state) => const BidanJadwalKontrolIndex(),
        ),
        ],
      ),

      // ---------- STAF ----------
      ShellRoute(
        builder: (context, state, child) => StafLayout(child: child),
        routes: [
        GoRoute(
          path: AppRoutes.stafDashboard,
          builder: (context, state) => const StafDashboardIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafPasien,
          builder: (context, state) => const StafPasienIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafPasienCreate,
          builder: (context, state) => const StafPasienCreate(),
        ),
        GoRoute(
          path: AppRoutes.stafPasienShow,
          builder: (context, state) => StafPasienShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafPasienEdit,
          builder: (context, state) => StafPasienEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafAlergi,
          builder: (context, state) => StafAlergiIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafAlergiCreate,
          builder: (context, state) => StafAlergiCreate(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafAlergiShow,
          builder: (context, state) => StafAlergiShow(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.stafAlergiEdit,
          builder: (context, state) => StafAlergiEdit(
              pasienId: state.uri.queryParameters['pasien_id'] ?? '',
              namaAlergi: state.uri.queryParameters['nama_alergi'] ?? '',
            ),
        ),
        GoRoute(
          path: AppRoutes.stafRiwayatPasien,
          builder: (context, state) => StafRiwayatPasienIndex(
              pasienId: state.uri.queryParameters['pasien_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafKehamilan,
          builder: (context, state) => const StafKehamilanIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafKehamilanCreate,
          builder: (context, state) => StafKehamilanCreate(pasienId: state.uri.queryParameters['pasien_id']),
        ),
        GoRoute(
          path: AppRoutes.stafKehamilanShow,
          builder: (context, state) => StafKehamilanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafKehamilanEdit,
          builder: (context, state) => StafKehamilanEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafAntrian,
          builder: (context, state) => const StafAntrianIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafKunjungan,
          builder: (context, state) => const StafKunjunganIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafKunjunganCreate,
          builder: (context, state) => StafKunjunganCreate(pasienId: state.uri.queryParameters['pasien_id']),
        ),
        GoRoute(
          path: AppRoutes.stafKunjunganShow,
          builder: (context, state) => StafKunjunganShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafKunjunganEdit,
          builder: (context, state) => StafKunjunganEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafKunjunganLayanan,
          builder: (context, state) => StafKunjunganLayananIndex(
              kunjunganId: state.uri.queryParameters['kunjungan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafKunjunganLayananCreate,
          builder: (context, state) => StafKunjunganLayananCreate(
              kunjunganId: state.uri.queryParameters['kunjungan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafStruk,
          builder: (context, state) => StafStrukIndex(
              id: state.uri.queryParameters['transaksi_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafJadwalKontrol,
          builder: (context, state) => const StafJadwalKontrolIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafTagihan,
          builder: (context, state) => const StafTagihanIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafTagihanShow,
          builder: (context, state) => StafTagihanShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafTransaksi,
          builder: (context, state) => const StafTransaksiIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafTransaksiCreate,
          builder: (context, state) => StafTransaksiCreate(
              kunjunganId: state.uri.queryParameters['kunjungan_id'],
            ),
        ),
        GoRoute(
          path: AppRoutes.stafTransaksiShow,
          builder: (context, state) => StafTransaksiShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafObat,
          builder: (context, state) => const StafObatIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafObatCreate,
          builder: (context, state) => const StafObatCreate(),
        ),
        GoRoute(
          path: AppRoutes.stafObatStok,
          builder: (context, state) => const StafObatStokIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafObatShow,
          builder: (context, state) => StafObatShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafObatEdit,
          builder: (context, state) => StafObatEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafSupplier,
          builder: (context, state) => const StafSupplierIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafSupplierCreate,
          builder: (context, state) => const StafSupplierCreate(),
        ),
        GoRoute(
          path: AppRoutes.stafSupplierShow,
          builder: (context, state) => StafSupplierShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafSupplierEdit,
          builder: (context, state) => StafSupplierEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafPembelianObat,
          builder: (context, state) => const StafPembelianObatIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafPembelianObatCreate,
          builder: (context, state) => const StafPembelianObatCreate(),
        ),
        GoRoute(
          path: AppRoutes.stafPembelianObatShow,
          builder: (context, state) => StafPembelianObatShow(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafPembelianObatEdit,
          builder: (context, state) => StafPembelianObatEdit(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.stafPenyesuaianStok,
          builder: (context, state) => const StafPenyesuaianStokIndex(),
        ),
        GoRoute(
          path: AppRoutes.stafPenyesuaianStokCreate,
          builder: (context, state) => StafPenyesuaianStokCreate(obatId: state.uri.queryParameters['obat_id']),
        ),
        GoRoute(
          path: AppRoutes.stafPenyesuaianStokShow,
          builder: (context, state) => StafPenyesuaianStokShow(id: state.pathParameters['id']!),
        ),
        ],
      ),

      // ---------- OWNER ----------
      ShellRoute(
        builder: (context, state, child) => OwnerLayout(child: child),
        routes: [
        GoRoute(
          path: AppRoutes.ownerDashboard,
          builder: (context, state) => const OwnerDashboardIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporan,
          builder: (context, state) => const OwnerLaporanIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanRingkasan,
          builder: (context, state) => ChangeNotifierProvider(
            create: (_) => LaporanRingkasanViewModel()..muat(),
            child: Consumer<LaporanRingkasanViewModel>(
              builder: (_, vm, __) => OwnerLaporanRingkasanIndex(
                data: vm.data,
                sedangMemuat: vm.sedangMemuat,
                pesanError: vm.pesanError,
                onCobaLagi: vm.muat,
                onUbahPeriode: (dari, sampai) =>
                    vm.muat(dari: dari, sampai: sampai),
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanEkspor,
          builder: (context, state) => const OwnerLaporanEksporIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPendapatanHarian,
          builder: (context, state) => const OwnerLaporanKeuanganPendapatanHarianIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPendapatanBulanan,
          builder: (context, state) => const OwnerLaporanKeuanganPendapatanBulananIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPendapatanTahunan,
          builder: (context, state) => const OwnerLaporanKeuanganPendapatanTahunanIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPerLayanan,
          builder: (context, state) => const OwnerLaporanKeuanganPerLayananIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPerObat,
          builder: (context, state) => const OwnerLaporanKeuanganPerObatIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPerMetodeBayar,
          builder: (context, state) => const OwnerLaporanKeuanganPerMetodeBayarIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPerKasir,
          builder: (context, state) => const OwnerLaporanKeuanganPerKasirIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganTransaksi,
          builder: (context, state) => const OwnerLaporanKeuanganTransaksiIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganTransaksiBatal,
          builder: (context, state) => const OwnerLaporanKeuanganTransaksiBatalIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganPengeluaranPembelian,
          builder: (context, state) => const OwnerLaporanKeuanganPengeluaranPembelianIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKeuanganLabaRugi,
          builder: (context, state) => ChangeNotifierProvider(
            create: (_) => LabaRugiViewModel()..muat(),
            child: Consumer<LabaRugiViewModel>(
              builder: (_, vm, __) => OwnerLaporanKeuanganLabaRugiIndex(
                data: vm.data,
                sedangMemuat: vm.sedangMemuat,
                pesanError: vm.pesanError,
                onCobaLagi: vm.muat,
                onUbahPeriode: (dari, sampai) =>
                    vm.muat(dari: dari, sampai: sampai),
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganHarian,
          builder: (context, state) => const OwnerLaporanKunjunganHarianIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganBulanan,
          builder: (context, state) => const OwnerLaporanKunjunganBulananIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganPerLayanan,
          builder: (context, state) => const OwnerLaporanKunjunganPerLayananIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganPerStatus,
          builder: (context, state) => const OwnerLaporanKunjunganPerStatusIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganJamSibuk,
          builder: (context, state) => const OwnerLaporanKunjunganJamSibukIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKunjunganWaktuTunggu,
          builder: (context, state) => const OwnerLaporanKunjunganWaktuTungguIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanPasienBaru,
          builder: (context, state) => const OwnerLaporanPasienBaruIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanPasienKunjunganUlang,
          builder: (context, state) => const OwnerLaporanPasienKunjunganUlangIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanPasienDemografi,
          builder: (context, state) => const OwnerLaporanPasienDemografiIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKlinisImunisasi,
          builder: (context, state) => const OwnerLaporanKlinisImunisasiIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKlinisKb,
          builder: (context, state) => const OwnerLaporanKlinisKbIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKlinisKehamilan,
          builder: (context, state) => const OwnerLaporanKlinisKehamilanIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKlinisDiagnosaTerbanyak,
          builder: (context, state) => const OwnerLaporanKlinisDiagnosaTerbanyakIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKlinisJadwalKontrol,
          builder: (context, state) => const OwnerLaporanKlinisJadwalKontrolIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKinerjaBidan,
          builder: (context, state) => const OwnerLaporanKinerjaBidanIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanKinerjaStaf,
          builder: (context, state) => const OwnerLaporanKinerjaStafIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatStok,
          builder: (context, state) => const OwnerLaporanObatStokIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatStokMenipis,
          builder: (context, state) => const OwnerLaporanObatStokMenipisIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatTerlaris,
          builder: (context, state) => const OwnerLaporanObatTerlarisIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatPembelian,
          builder: (context, state) => const OwnerLaporanObatPembelianIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatPerSupplier,
          builder: (context, state) => const OwnerLaporanObatPerSupplierIndex(),
        ),
        GoRoute(
          path: AppRoutes.ownerLaporanObatPenyesuaianStok,
          builder: (context, state) => const OwnerLaporanObatPenyesuaianStokIndex(),
        ),
        ],
      ),
    ],
  );
}