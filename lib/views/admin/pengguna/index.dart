import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app_theme.dart';
import '../../../models/pengguna_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/admin/pengguna_service.dart';
import '../../../view_models/admin/pengguna_view_model.dart';
import '../../partials/notifier.dart';
import 'create.dart';

/// Daftar pengguna: pencarian, tabel (layar lebar) / kartu (layar sempit),
/// aksi per baris, dan pagination.
class AdminPenggunaIndex extends StatefulWidget {
  const AdminPenggunaIndex({super.key});

  @override
  State<AdminPenggunaIndex> createState() => _AdminPenggunaIndexState();
}

class _AdminPenggunaIndexState extends State<AdminPenggunaIndex> {
  final PenggunaViewModel _vm = PenggunaViewModel();
  final TextEditingController _cari = TextEditingController();
  Timer? _tunda;

  @override
  void initState() {
    super.initState();
    _vm.muat();
  }

  @override
  void dispose() {
    _tunda?.cancel();
    _cari.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _muat({int halaman = 1}) {
    final kata = _cari.text.trim();
    return _vm.muat(halaman: halaman, cari: kata.isEmpty ? null : kata);
  }

  void _saatMengetik(String _) {
    setState(() {}); // memperbarui ikon "hapus teks"
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () => _muat());
  }

  int get _halamanSekarang => _vm.halaman?.halamanSekarang ?? 1;

  // ------------------------------- aksi -------------------------------------

  Future<void> _tambah() async {
    final hasil = await context.push<bool>(AppRoutes.adminPenggunaCreate);
    if (hasil == true && mounted) _muat(halaman: _halamanSekarang);
  }

  void _lihat(PenggunaModel p) async {
    final hasil = await context.push<bool>(AppRoutes.toAdminPenggunaShow('${p.id}'));
    if (hasil == true && mounted) _muat(halaman: _halamanSekarang);
  }

  void _ubah(PenggunaModel p) async {
    final hasil = await context.push<bool>(AppRoutes.toAdminPenggunaEdit('${p.id}'));
    if (hasil == true && mounted) _muat(halaman: _halamanSekarang);
  }

  Future<void> _ubahStatus(PenggunaModel p) async {
    final bool aktifBaru = !p.aktif;
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(aktifBaru ? 'Aktifkan akun?' : 'Nonaktifkan akun?'),
        content: Text(
          aktifBaru
              ? '${p.nama} akan dapat login kembali.'
              : '${p.nama} tidak akan bisa login sampai akunnya diaktifkan lagi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(aktifBaru ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;

    final bool ok = await _vm.setAktif('${p.id}', aktifBaru);
    if (!mounted) return;
    if (ok) {
      Notifier.sukses(context, aktifBaru ? 'Akun diaktifkan.' : 'Akun dinonaktifkan.');
      _muat(halaman: _halamanSekarang);
    } else {
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal mengubah status akun.');
    }
  }

  Future<void> _hapus(PenggunaModel p) async {
    final bool setuju = await Notifier.konfirmasiHapus(
      context,
      nama: p.nama,
    );
    if (!setuju || !mounted) return;

    final bool ok = await _vm.hapus('${p.id}');
    if (!mounted) return;

    if (ok) {
      Notifier.sukses(context, 'Pengguna berhasil dihapus.');
      // Jika halaman terakhir jadi kosong, mundur satu halaman.
      final int halaman = (_vm.halaman?.data.length ?? 0) <= 1 && _halamanSekarang > 1
          ? _halamanSekarang - 1
          : _halamanSekarang;
      _muat(halaman: halaman);
    } else {
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal menghapus pengguna.');
    }
  }

  void _saatMenu(String aksi, PenggunaModel p) {
    switch (aksi) {
      case 'lihat':
        _lihat(p);
      case 'ubah':
        _ubah(p);
      case 'status':
        _ubahStatus(p);
      case 'hapus':
        _hapus(p);
    }
  }

  // ------------------------------ tampilan ----------------------------------

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _muat(halaman: _halamanSekarang),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PenggunaPageHeader(
                    judul: 'Daftar Pengguna',
                    subjudul: 'Kelola akun admin, bidan, staf, dan pemilik klinik.',
                    aksi: [
                      FilledButton.icon(
                        onPressed: _tambah,
                        icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                        label: const Text('Tambah Pengguna'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _kartuKpi(context),
                  const SizedBox(height: AppSpacing.s4),
                  _kolomCari(),
                  const SizedBox(height: AppSpacing.s4),
                  _isi(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ------------------------------ kartu KPI ---------------------------------

  /// Kartu ringkasan di atas daftar. Jumlah kolom mengikuti lebar layar
  /// (1 / 2 / 3 / 4), tiap kartu sama lebar.
  Widget _kartuKpi(BuildContext context) {
    final PenggunaRingkasan? r = _vm.ringkasan;

    // '...' saat pertama kali memuat, '-' bila server tidak mengirim ringkasan.
    final bool memuat = r == null && _vm.sedangMemuat;
    final String kosong = memuat ? '...' : '-';
    final String ketKosong = memuat ? 'Memuat data...' : 'Ringkasan tidak diterima';

    final List<_DataKpi> data = [
      _DataKpi(
        judul: 'Total Pengguna',
        nilai: r == null ? kosong : '${r.total}',
        keterangan: r == null ? ketKosong : 'Seluruh akun terdaftar',
        ikon: Icons.groups_outlined,
        warna: AppColors.pink[600]!,
      ),
      _DataKpi(
        judul: 'Akun Aktif',
        nilai: r == null ? kosong : '${r.aktif}',
        keterangan: r == null ? ketKosong : 'Dapat login',
        ikon: Icons.check_circle_outline,
        warna: AppColors.success,
      ),
      _DataKpi(
        judul: 'Akun Nonaktif',
        nilai: r == null ? kosong : '${r.nonaktif}',
        keterangan: r == null ? ketKosong : 'Tidak dapat login',
        ikon: Icons.block,
        warna: AppColors.danger,
      ),
      _DataKpi(
        judul: 'Per Peran',
        nilai: r == null ? kosong : '${r.admin + r.bidan + r.staf + r.owner}',
        keterangan: r == null
            ? ketKosong
            : 'Admin ${r.admin} · Bidan ${r.bidan} · Staf ${r.staf} · Owner ${r.owner}',
        ikon: Icons.badge_outlined,
        warna: AppColors.info,
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final int kolom = context.gridColumns;
        final double lebar =
            (box.maxWidth - AppSpacing.s4 * (kolom - 1)) / kolom;

        final List<Widget> kartu = [];
        for (final d in data) {
          kartu.add(SizedBox(width: lebar, child: _KartuKpi(data: d)));
        }

        return Wrap(
          spacing: AppSpacing.s4,
          runSpacing: AppSpacing.s4,
          children: kartu,
        );
      },
    );
  }

  Widget _kolomCari() {
    return TextField(
      controller: _cari,
      onChanged: _saatMengetik,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _muat(),
      decoration: InputDecoration(
        hintText: 'Cari nama atau username...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _cari.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _cari.clear();
                  setState(() {});
                  _muat();
                },
              ),
      ),
    );
  }

  Widget _isi(BuildContext context) {
    final daftar = _vm.halaman?.data ?? <PenggunaModel>[];

    if (_vm.sedangMemuat && daftar.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.s12),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_vm.adaError && daftar.isEmpty) {
      return _PesanKeadaan(
        ikon: Icons.error_outline,
        warna: AppColors.danger,
        judul: 'Data tidak dapat dimuat',
        pesan: _vm.pesanError ?? 'Terjadi kesalahan.',
        tombol: FilledButton.icon(
          onPressed: () => _muat(),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Coba lagi'),
        ),
      );
    }

    if (daftar.isEmpty) {
      final bool mencari = _cari.text.trim().isNotEmpty;
      return _PesanKeadaan(
        ikon: mencari ? Icons.search_off : Icons.people_outline,
        warna: AppColors.slate[400]!,
        judul: mencari ? 'Pengguna tidak ditemukan' : 'Belum ada pengguna',
        pesan: mencari
            ? 'Coba kata kunci lain atau periksa ejaannya.'
            : 'Tambahkan pengguna pertama untuk mulai.',
        tombol: mencari
            ? null
            : FilledButton.icon(
                onPressed: _tambah,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Tambah Pengguna'),
              ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pemuatan ulang (ganti halaman / cari): daftar lama tetap tampil.
        if (_vm.sedangMemuat) const LinearProgressIndicator(minHeight: 2),
        const SizedBox(height: AppSpacing.s2),
        context.isMobile ? _daftarKartu(daftar) : _tabel(daftar),
        const SizedBox(height: AppSpacing.s4),
        _paginasi(),
      ],
    );
  }

  // ----------------------------- layar lebar --------------------------------

  /// Menghitung jarak antar kolom supaya tabel mengisi seluruh lebar kartu.
  /// 650 = perkiraan lebar isi 6 kolom, 32 = margin kiri + kanan tabel,
  /// 6 = jumlah kolom. Minimal 24 agar kolom tidak berdempetan di layar sempit.
  double _jarakKolom(double lebarTersedia) {
    final double sisa = lebarTersedia - 650 - 32;
    final double jarak = sisa / 6;
    if (jarak < AppSpacing.s6) {
      return AppSpacing.s6;
    }
    return jarak;
  }

  Widget _tabel(List<PenggunaModel> daftar) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DataTable(
                // Sembunyikan kolom checkbox. Checkbox muncul otomatis karena
                // onSelectChanged diisi, padahal dipakai hanya untuk "klik baris".
                showCheckboxColumn: false,
                // DataTable hanya selebar isinya, jadi jarak antar kolom dibuat
                // mengikuti lebar yang tersedia agar tabel memenuhi kartu.
                columnSpacing: _jarakKolom(box.maxWidth),
                dataRowMinHeight: 56,
                dataRowMaxHeight: 64,
                columns: const [
                  DataColumn(label: Text('NAMA')),
                  DataColumn(label: Text('USERNAME')),
                  DataColumn(label: Text('PERAN')),
                  DataColumn(label: Text('NO. HP')),
                  DataColumn(label: Text('STATUS')),
                  DataColumn(label: Text('AKSI')),
                ],
                rows: [
                  for (final p in daftar)
                    DataRow(
                      onSelectChanged: (_) => _lihat(p),
                      cells: [
                        DataCell(Text(p.nama, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text('@${p.username}')),
                        DataCell(PenggunaPeranBadge(peranId: p.peranId)),
                        DataCell(Text((p.noHp ?? '').isEmpty ? '-' : p.noHp!)),
                        DataCell(PenggunaStatusBadge(aktif: p.aktif)),
                        DataCell(_aksiBaris(p)),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _aksiBaris(PenggunaModel p) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: () => _lihat(p),
        ),
        IconButton(
          tooltip: 'Ubah',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _ubah(p),
        ),
        _menuLainnya(p),
      ],
    );
  }

  // ----------------------------- layar sempit -------------------------------

  Widget _daftarKartu(List<PenggunaModel> daftar) {
    return Column(
      children: [
        for (final p in daftar)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s3),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _lihat(p),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                        child: Text(
                          p.nama.trim().isEmpty ? '?' : p.nama.trim()[0].toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text('@${p.username}', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: AppSpacing.s2),
                            Wrap(
                              spacing: AppSpacing.s2,
                              runSpacing: AppSpacing.s1,
                              children: [
                                PenggunaPeranBadge(peranId: p.peranId),
                                PenggunaStatusBadge(aktif: p.aktif),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _menuLainnya(p, semua: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Menu titik tiga. [semua] true = termasuk Lihat & Ubah (layar sempit).
  Widget _menuLainnya(PenggunaModel p, {bool semua = false}) {
    return PopupMenuButton<String>(
      tooltip: 'Aksi lainnya',
      onSelected: (v) => _saatMenu(v, p),
      itemBuilder: (_) => [
        if (semua) ...[
          const PopupMenuItem(
            value: 'lihat',
            child: ListTile(leading: Icon(Icons.visibility_outlined), title: Text('Lihat detail')),
          ),
          const PopupMenuItem(
            value: 'ubah',
            child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Ubah')),
          ),
        ],
        PopupMenuItem(
          value: 'status',
          child: ListTile(
            leading: Icon(p.aktif ? Icons.block : Icons.check_circle_outline),
            title: Text(p.aktif ? 'Nonaktifkan' : 'Aktifkan'),
          ),
        ),
        const PopupMenuItem(
          value: 'hapus',
          child: ListTile(
            leading: Icon(Icons.delete_outline, color: AppColors.danger),
            title: Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ),
      ],
    );
  }

  // ------------------------------ pagination --------------------------------

  Widget _paginasi() {
    final h = _vm.halaman;
    if (h == null) return const SizedBox.shrink();

    final bool bisaMundur = h.halamanSekarang > 1;
    final bool bisaMaju = h.adaHalamanBerikutnya;
    final tema = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            'Halaman ${h.halamanSekarang} dari ${h.halamanTerakhir} - ${h.total} pengguna',
            style: tema.textTheme.bodySmall,
          ),
        ),
        IconButton.outlined(
          tooltip: 'Halaman sebelumnya',
          onPressed: bisaMundur && !_vm.sedangMemuat ? () => _muat(halaman: h.halamanSekarang - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        const SizedBox(width: AppSpacing.s2),
        IconButton.outlined(
          tooltip: 'Halaman berikutnya',
          onPressed: bisaMaju && !_vm.sedangMemuat ? () => _muat(halaman: h.halamanSekarang + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------

class _PesanKeadaan extends StatelessWidget {
  final IconData ikon;
  final Color warna;
  final String judul;
  final String pesan;
  final Widget? tombol;

  const _PesanKeadaan({
    required this.ikon,
    required this.warna,
    required this.judul,
    required this.pesan,
    this.tombol,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s10),
        child: Column(
          children: [
            Icon(ikon, size: 48, color: warna),
            const SizedBox(height: AppSpacing.s3),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodySmall, textAlign: TextAlign.center),
            if (tombol != null) ...[
              const SizedBox(height: AppSpacing.s4),
              tombol!,
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// KARTU KPI
// ---------------------------------------------------------------------------

class _DataKpi {
  final String judul;
  final String nilai;
  final String keterangan;
  final IconData ikon;
  final Color warna;

  const _DataKpi({
    required this.judul,
    required this.nilai,
    required this.keterangan,
    required this.ikon,
    required this.warna,
  });
}

class _KartuKpi extends StatelessWidget {
  final _DataKpi data;

  const _KartuKpi({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: data.warna.withValues(alpha: 0.12),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(data.ikon, color: data.warna),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(data.judul, style: tema.textTheme.labelMedium),
                  Text(
                    data.nilai,
                    style: tema.textTheme.headlineMedium,
                  ),
                  Text(
                    data.keterangan,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodySmall,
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