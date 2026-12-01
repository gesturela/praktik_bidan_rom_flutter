import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/kehamilan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/kehamilan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// File ini hanya MEMBACA dari view model. Sesuaikan nama di bawah bila berbeda.
//
// KehamilanViewModel (extends BaseViewModel)
//   List<KehamilanModel> daftar            data halaman sekarang
//   int halamanSekarang, halamanTerakhir, total
//   int jumlahAktif                        kehamilan yang belum berakhir
//   int jumlahSelesai                      kehamilan yang sudah berakhir
//   int jumlahSegeraLahir                  aktif & HPL <= 30 hari (termasuk lewat HPL)
//   Future<void> muat({int halaman, String? cari, String? status, String? pasienId})
//        status: null (semua) | 'aktif' | 'selesai'
//   Future<bool> hapus(int id)
//   (dari BaseViewModel) sedangMemuat, adaError, pesanError, error
//
// KehamilanModel
//   int id, int pasienId   (nama pasien dibaca lewat vm.namaPasienDari(pasienId))
//   DateTime hpht, int kehamilanKe, DateTime? tanggalBerakhir
// =============================================================================

/// Halaman daftar kehamilan (peran Admin).
///
/// Rute: /admin/kehamilan  atau  /admin/kehamilan?pasien_id=5
/// Di app_router.dart ubah menjadi:
///   builder: (context, state) => AdminKehamilanIndex(
///     pasienId: state.uri.queryParameters['pasien_id'],
///   ),
class AdminKehamilanIndex extends StatelessWidget {
  final String? pasienId;

  const AdminKehamilanIndex({super.key, this.pasienId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => KehamilanViewModel(),
      child: _IsiHalaman(pasienId: pasienId),
    );
  }
}

// =============================================================================
// FUNGSI BANTU (tanggal, status, warna)
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// 5 Mar 2026
String _tanggal(DateTime? t) {
  if (t == null) {
    return '-';
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

DateTime _hariIni() {
  final DateTime n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Hari Perkiraan Lahir (rumus Naegele sederhana: HPHT + 280 hari).
DateTime _hpl(DateTime hpht) {
  return DateTime(hpht.year, hpht.month, hpht.day + 280);
}

/// Usia kehamilan: "28 mgg 3 hr". Kosong bila belum / sudah tidak relevan.
String _usia(KehamilanModel k) {
  if (k.tanggalBerakhir != null) {
    return '-';
  }
  final int hari = _hariIni().difference(DateTime(k.hpht.year, k.hpht.month, k.hpht.day)).inDays;
  if (hari < 0) {
    return '-';
  }
  return '${hari ~/ 7} mgg ${hari % 7} hr';
}

/// Nama pasien diambil dari view model (model tabel tidak menyimpan nama).
String _namaPasien(BuildContext context, KehamilanModel k) {
  return context.read<KehamilanViewModel>().namaPasienDari(k.pasienId);
}

enum _Status { hamil, segera, lewat, selesai }

_Status _statusDari(KehamilanModel k) {
  if (k.tanggalBerakhir != null) {
    return _Status.selesai;
  }
  final int sisa = _hpl(k.hpht).difference(_hariIni()).inDays;
  if (sisa < 0) {
    return _Status.lewat;
  }
  if (sisa <= 30) {
    return _Status.segera;
  }
  return _Status.hamil;
}

/// Warna teks/ikon yang cukup kontras di atas latar pastel (terang & gelap).
Color _warnaTeks(BuildContext context, Color dasar) {
  final bool gelap = Theme.of(context).brightness == Brightness.dark;
  return Color.lerp(dasar, gelap ? Colors.white : Colors.black, gelap ? 0.4 : 0.35)!;
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  final String? pasienId;

  const _IsiHalaman({required this.pasienId});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  final TextEditingController _kontrolCari = TextEditingController();
  Timer? _tunda;

  String _cari = '';
  String? _status; // null = semua

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat(halaman: 1);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _IsiHalaman lama) {
    super.didUpdateWidget(lama);
    // Filter pasien berubah (mis. "Hapus filter") -> muat ulang dari halaman 1.
    if (lama.pasienId != widget.pasienId) {
      _muat(halaman: 1);
    }
  }

  @override
  void dispose() {
    _tunda?.cancel();
    _kontrolCari.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat({required int halaman}) async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();
    await vm.muat(
      halaman: halaman,
      cari: _cari.isEmpty ? null : _cari,
      status: _status,
      pasienId: widget.pasienId,
    );

    // Bila gagal padahal data lama masih tampil, beri tahu lewat toast.
    // (Bila daftar kosong, pesan error sudah tampil di tengah halaman.)
    if (!mounted) {
      return;
    }
    if (vm.adaError && vm.daftar.isNotEmpty) {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal memuat data.');
    }
  }

  /// Pencarian ditunda 400 ms setelah pengguna berhenti mengetik.
  void _saatMengetik(String teks) {
    setState(() => _cari = teks.trim());
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _muat(halaman: 1);
      }
    });
  }

  void _kosongkanCari() {
    _kontrolCari.clear();
    setState(() => _cari = '');
    _tunda?.cancel();
    _muat(halaman: 1);
  }

  void _gantiStatus(String? status) {
    if (_status == status) {
      return;
    }
    setState(() => _status = status);
    _muat(halaman: 1);
  }

  void _resetFilter() {
    _kontrolCari.clear();
    setState(() {
      _cari = '';
      _status = null;
    });
    _muat(halaman: 1);
  }

  void _lihat(KehamilanModel k) {
    context.go(AppRoutes.toAdminKehamilanShow(k.id.toString()));
  }

  void _ubah(KehamilanModel k) {
    context.go(AppRoutes.toAdminKehamilanEdit(k.id.toString()));
  }

  void _tambah() {
    context.go(AppRoutes.toAdminKehamilanCreate(pasienId: widget.pasienId));
  }

  Future<void> _hapus(KehamilanModel k) async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: 'Kehamilan ke-${k.kehamilanKe} - ${_namaPasien(context, k)}',
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(k.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data kehamilan berhasil dihapus.');
      // Jika yang dihapus item terakhir di halaman ini, mundur satu halaman.
      int halaman = vm.halamanSekarang;
      if (vm.daftar.length <= 1 && halaman > 1) {
        halaman = halaman - 1;
      }
      await _muat(halaman: halaman);
      return;
    }

    if (vm.error != null && vm.error!.konflik) {
      Notifier.gagal(
        context,
        'Kehamilan ini sudah dipakai pada kunjungan, sehingga tidak dapat dihapus.',
      );
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menghapus data.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KehamilanViewModel vm = context.watch<KehamilanViewModel>();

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
              if (widget.pasienId != null) ...[
                _BannerFilterPasien(pasienId: widget.pasienId!),
                const SizedBox(height: AppSpacing.s4),
              ],
              _BarisKpi(vm: vm),
              const SizedBox(height: AppSpacing.s6),
              _BarPencarian(
                kontrol: _kontrolCari,
                adaTeks: _cari.isNotEmpty,
                status: _status,
                onMengetik: _saatMengetik,
                onKosongkan: _kosongkanCari,
                onStatus: _gantiStatus,
              ),
              const SizedBox(height: AppSpacing.s4),
              _KartuData(
                vm: vm,
                sedangMencari: _cari.isNotEmpty || _status != null,
                onLihat: _lihat,
                onUbah: _ubah,
                onHapus: _hapus,
                onTambah: _tambah,
                onReset: _resetFilter,
                onCobaLagi: () => _muat(halaman: 1),
                onHalaman: (h) => _muat(halaman: h),
              ),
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
  final VoidCallback onTambah;

  const _Header({required this.onTambah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Data Kehamilan', style: tema.textTheme.headlineMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(
          'Pantau kehamilan setiap pasien, mulai dari HPHT sampai persalinan.',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final Widget tombol = FilledButton.icon(
      onPressed: onTambah,
      icon: const Icon(Icons.add),
      label: const Text('Tambah Kehamilan'),
    );

    return LayoutBuilder(
      builder: (context, ukuran) {
        // Layar sempit: judul di atas, tombol selebar layar di bawahnya.
        if (ukuran.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              judul,
              const SizedBox(height: AppSpacing.s4),
              tombol,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: judul),
            const SizedBox(width: AppSpacing.s4),
            tombol,
          ],
        );
      },
    );
  }
}

/// Info bahwa daftar sedang difilter untuk satu pasien (dari ?pasien_id=).
class _BannerFilterPasien extends StatelessWidget {
  final String pasienId;

  const _BannerFilterPasien({required this.pasienId});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: skema.primaryContainer,
        borderRadius: AppRadius.lgAll,
      ),
      child: Row(
        children: [
          Icon(Icons.filter_alt_outlined, color: skema.onPrimaryContainer, size: 20),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              'Menampilkan kehamilan untuk pasien dengan ID $pasienId.',
              style: TextStyle(color: skema.onPrimaryContainer),
            ),
          ),
          TextButton(
            onPressed: () => context.go(AppRoutes.adminKehamilan),
            child: const Text('Hapus filter'),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// KARTU KPI (ikon di kiri, label + angka di kanan)
// =============================================================================

class _BarisKpi extends StatelessWidget {
  final KehamilanViewModel vm;

  const _BarisKpi({required this.vm});

  @override
  Widget build(BuildContext context) {
    // Sebelum data pertama tiba, tampilkan "..." agar tidak terbaca sebagai 0.
    final bool belumAda = vm.sedangMemuat && vm.daftar.isEmpty;
    String teks(int n) => belumAda ? '...' : n.toString();

    final List<_KartuKpi> kartu = [
      _KartuKpi(
        label: 'Total Kehamilan',
        nilai: teks(vm.total),
        ikon: Icons.folder_copy_outlined,
        warna: const Color(0xFF0284C7), // sky-600
      ),
      _KartuKpi(
        label: 'Sedang Hamil',
        nilai: teks(vm.jumlahAktif),
        ikon: Icons.pregnant_woman_outlined,
        warna: const Color(0xFF059669), // emerald-600
      ),
      _KartuKpi(
        label: 'Segera Lahir (30 hari)',
        nilai: teks(vm.jumlahSegeraLahir),
        ikon: Icons.hourglass_bottom_outlined,
        warna: const Color(0xFFD97706), // amber-600
      ),
      _KartuKpi(
        label: 'Sudah Berakhir',
        nilai: teks(vm.jumlahSelesai),
        ikon: Icons.child_friendly_outlined,
        warna: AppColors.pink[600]!,
      ),
    ];

    return LayoutBuilder(
      builder: (context, ukuran) {
        // 4 kartu sebaris di layar lebar, 2 x 2 di layar sempit.
        final int kolom = ukuran.maxWidth >= 720 ? 4 : 2;
        final List<Widget> baris = [];

        for (int mulai = 0; mulai < kartu.length; mulai += kolom) {
          final List<Widget> isi = [];
          for (int i = mulai; i < mulai + kolom && i < kartu.length; i++) {
            if (i > mulai) {
              isi.add(const SizedBox(width: AppSpacing.s4));
            }
            isi.add(Expanded(child: kartu[i]));
          }
          if (baris.isNotEmpty) {
            baris.add(const SizedBox(height: AppSpacing.s4));
          }
          baris.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: isi,
              ),
            ),
          );
        }

        return Column(children: baris);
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.14),
                borderRadius: AppRadius.lgAll,
              ),
              child: Icon(ikon, color: _warnaTeks(context, warna)),
            ),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label, style: tema.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    nilai,
                    style: tema.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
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
// PENCARIAN & FILTER STATUS
// =============================================================================

class _BarPencarian extends StatelessWidget {
  final TextEditingController kontrol;
  final bool adaTeks;
  final String? status;
  final ValueChanged<String> onMengetik;
  final VoidCallback onKosongkan;
  final ValueChanged<String?> onStatus;

  const _BarPencarian({
    required this.kontrol,
    required this.adaTeks,
    required this.status,
    required this.onMengetik,
    required this.onKosongkan,
    required this.onStatus,
  });

  @override
  Widget build(BuildContext context) {
    final Widget kolomCari = TextField(
      controller: kontrol,
      onChanged: onMengetik,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama pasien...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: adaTeks
            ? IconButton(
                tooltip: 'Hapus kata kunci',
                icon: const Icon(Icons.close),
                onPressed: onKosongkan,
              )
            : null,
      ),
    );

    final Widget pilihanStatus = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: [
        ChoiceChip(
          label: const Text('Semua'),
          selected: status == null,
          onSelected: (_) => onStatus(null),
        ),
        ChoiceChip(
          label: const Text('Sedang hamil'),
          selected: status == 'aktif',
          onSelected: (_) => onStatus('aktif'),
        ),
        ChoiceChip(
          label: const Text('Sudah berakhir'),
          selected: status == 'selesai',
          onSelected: (_) => onStatus('selesai'),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, ukuran) {
        if (ukuran.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kolomCari,
              const SizedBox(height: AppSpacing.s3),
              pilihanStatus,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: kolomCari),
            const SizedBox(width: AppSpacing.s4),
            pilihanStatus,
          ],
        );
      },
    );
  }
}

// =============================================================================
// KARTU DATA (tabel / daftar kartu + footer paginasi)
// =============================================================================

class _KartuData extends StatelessWidget {
  final KehamilanViewModel vm;
  final bool sedangMencari;
  final void Function(KehamilanModel) onLihat;
  final void Function(KehamilanModel) onUbah;
  final void Function(KehamilanModel) onHapus;
  final VoidCallback onTambah;
  final VoidCallback onReset;
  final VoidCallback onCobaLagi;
  final void Function(int) onHalaman;

  const _KartuData({
    required this.vm,
    required this.sedangMencari,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
    required this.onTambah,
    required this.onReset,
    required this.onCobaLagi,
    required this.onHalaman,
  });

  Widget _isi(BuildContext context, double lebar) {
    // 1) Memuat pertama kali -> skeleton
    if (vm.sedangMemuat && vm.daftar.isEmpty) {
      return const _Skeleton();
    }

    // 2) Gagal memuat & belum ada data -> pesan + tombol coba lagi
    if (vm.adaError && vm.daftar.isEmpty) {
      return _StateKosong(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data tidak dapat dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        aksi: FilledButton.icon(
          onPressed: onCobaLagi,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      );
    }

    // 3) Data kosong
    if (vm.daftar.isEmpty) {
      if (sedangMencari) {
        return _StateKosong(
          ikon: Icons.search_off_outlined,
          judul: 'Tidak ada hasil',
          pesan: 'Tidak ada kehamilan yang cocok. Ubah kata kunci atau filter.',
          aksi: OutlinedButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Atur ulang filter'),
          ),
        );
      }
      return _StateKosong(
        ikon: Icons.pregnant_woman_outlined,
        judul: 'Belum ada data kehamilan',
        pesan: 'Tambahkan kehamilan pertama untuk mulai memantau pasien.',
        aksi: FilledButton.icon(
          onPressed: onTambah,
          icon: const Icon(Icons.add),
          label: const Text('Tambah Kehamilan'),
        ),
      );
    }

    // 4) Ada data: tabel di layar lebar, daftar kartu di layar sempit
    if (lebar >= 720) {
      return _Tabel(
        daftar: vm.daftar,
        onLihat: onLihat,
        onUbah: onUbah,
        onHapus: onHapus,
      );
    }
    return _DaftarKartu(
      daftar: vm.daftar,
      onLihat: onLihat,
      onUbah: onUbah,
      onHapus: onHapus,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: LayoutBuilder(
        builder: (context, ukuran) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Indikator tipis saat memuat ulang (tinggi tetap agar tidak "loncat").
              SizedBox(
                height: 3,
                child: (vm.sedangMemuat && vm.daftar.isNotEmpty)
                    ? const LinearProgressIndicator()
                    : null,
              ),
              _isi(context, ukuran.maxWidth),
              if (vm.daftar.isNotEmpty) ...[
                const Divider(),
                _FooterPaginasi(vm: vm, onHalaman: onHalaman),
              ],
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// TABEL (layar lebar) - selalu selebar kartu
// =============================================================================

class _Tabel extends StatelessWidget {
  final List<KehamilanModel> daftar;
  final void Function(KehamilanModel) onLihat;
  final void Function(KehamilanModel) onUbah;
  final void Function(KehamilanModel) onHapus;

  const _Tabel({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final List<DataRow> baris = [];

    for (final KehamilanModel k in daftar) {
      baris.add(
        DataRow(
          onSelectChanged: (_) => onLihat(k),
          cells: [
            // 1. Identitas
            DataCell(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _namaPasien(context, k),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text('ID pasien: ${k.pasienId}', style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            // 2. Kategori (gravida)
            DataCell(_Lencana(
              label: 'Ke-${k.kehamilanKe}',
              ikon: Icons.tag,
              warna: AppColors.pink[600]!,
            )),
            // 3. HPHT
            DataCell(Text(_tanggal(k.hpht))),
            // 4. HPL + usia / tanggal berakhir
            DataCell(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_tanggal(_hpl(k.hpht))),
                  Text(
                    k.tanggalBerakhir != null
                        ? 'Berakhir ${_tanggal(k.tanggalBerakhir)}'
                        : 'Usia ${_usia(k)}',
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            // 5. Status
            DataCell(_LencanaStatus(status: _statusDari(k))),
            // 6. Aksi
            DataCell(
              _AksiBaris(
                onLihat: () => onLihat(k),
                onUbah: () => onUbah(k),
                onHapus: () => onHapus(k),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, ukuran) {
        // minWidth = lebar kartu -> tabel melebar penuh tanpa celah di kanan;
        // jika kolom lebih lebar dari kartu, tabel bisa digeser mendatar.
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: ukuran.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              dataRowMinHeight: 64,
              dataRowMaxHeight: 72,
              columns: const [
                DataColumn(label: Text('PASIEN')),
                DataColumn(label: Text('KEHAMILAN')),
                DataColumn(label: Text('HPHT')),
                DataColumn(label: Text('PERKIRAAN LAHIR (HPL)')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('AKSI')),
              ],
              rows: baris,
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// DAFTAR KARTU (layar sempit)
// =============================================================================

class _DaftarKartu extends StatelessWidget {
  final List<KehamilanModel> daftar;
  final void Function(KehamilanModel) onLihat;
  final void Function(KehamilanModel) onUbah;
  final void Function(KehamilanModel) onHapus;

  const _DaftarKartu({
    required this.daftar,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    final List<Widget> isi = [];

    for (int i = 0; i < daftar.length; i++) {
      if (i > 0) {
        isi.add(const Divider());
      }
      isi.add(_BarisKartu(
        k: daftar[i],
        onLihat: () => onLihat(daftar[i]),
        onUbah: () => onUbah(daftar[i]),
        onHapus: () => onHapus(daftar[i]),
      ));
    }

    return Column(children: isi);
  }
}

class _BarisKartu extends StatelessWidget {
  final KehamilanModel k;
  final VoidCallback onLihat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _BarisKartu({
    required this.k,
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  Widget _info(BuildContext context, IconData ikon, String label, String nilai) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 16, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.s2),
          Text('$label: ', style: tema.textTheme.bodySmall),
          Expanded(child: Text(nilai, style: tema.textTheme.bodyMedium)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return InkWell(
      onTap: onLihat,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _namaPasien(context, k),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.titleSmall,
                      ),
                      Text('Kehamilan ke-${k.kehamilanKe}', style: tema.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                _LencanaStatus(status: _statusDari(k)),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            _info(context, Icons.event_outlined, 'HPHT', _tanggal(k.hpht)),
            _info(context, Icons.cake_outlined, 'HPL', _tanggal(_hpl(k.hpht))),
            if (k.tanggalBerakhir != null)
              _info(context, Icons.flag_outlined, 'Berakhir', _tanggal(k.tanggalBerakhir))
            else
              _info(context, Icons.timelapse_outlined, 'Usia', _usia(k)),
            const SizedBox(height: AppSpacing.s2),
            Align(
              alignment: Alignment.centerRight,
              child: _AksiBaris(onLihat: onLihat, onUbah: onUbah, onHapus: onHapus),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// AKSI BARIS (mata, pensil, titik tiga)
// =============================================================================

class _AksiBaris extends StatelessWidget {
  final VoidCallback onLihat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  const _AksiBaris({
    required this.onLihat,
    required this.onUbah,
    required this.onHapus,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Lihat detail',
          icon: const Icon(Icons.visibility_outlined),
          onPressed: onLihat,
        ),
        IconButton(
          tooltip: 'Ubah data',
          icon: const Icon(Icons.edit_outlined),
          onPressed: onUbah,
        ),
        PopupMenuButton<String>(
          tooltip: 'Opsi lainnya',
          icon: const Icon(Icons.more_vert),
          onSelected: (nilai) {
            if (nilai == 'hapus') {
              onHapus();
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'hapus',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppColors.danger),
                  SizedBox(width: AppSpacing.s2),
                  Text('Hapus', style: TextStyle(color: AppColors.danger)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// =============================================================================
// LENCANA (badge): warna + ikon + teks, tidak hanya warna
// =============================================================================

class _Lencana extends StatelessWidget {
  final String label;
  final IconData ikon;
  final Color warna;

  const _Lencana({required this.label, required this.ikon, required this.warna});

  @override
  Widget build(BuildContext context) {
    final Color teks = _warnaTeks(context, warna);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s2, vertical: 4),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: warna.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: teks),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: teks),
          ),
        ],
      ),
    );
  }
}

class _LencanaStatus extends StatelessWidget {
  final _Status status;

  const _LencanaStatus({required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case _Status.hamil:
        return const _Lencana(
          label: 'Sedang hamil',
          ikon: Icons.pregnant_woman_outlined,
          warna: AppColors.success,
        );
      case _Status.segera:
        return const _Lencana(
          label: 'Segera lahir',
          ikon: Icons.hourglass_bottom_outlined,
          warna: AppColors.warning,
        );
      case _Status.lewat:
        return const _Lencana(
          label: 'Lewat HPL',
          ikon: Icons.warning_amber_outlined,
          warna: AppColors.danger,
        );
      case _Status.selesai:
        return _Lencana(
          label: 'Berakhir',
          ikon: Icons.check_circle_outline,
          warna: AppColors.slate[500]!,
        );
    }
  }
}

// =============================================================================
// FOOTER PAGINASI
// =============================================================================

class _FooterPaginasi extends StatelessWidget {
  final KehamilanViewModel vm;
  final void Function(int) onHalaman;

  const _FooterPaginasi({required this.vm, required this.onHalaman});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool adaSebelumnya = vm.halamanSekarang > 1 && !vm.sedangMemuat;
    final bool adaBerikutnya =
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
          IconButton(
            tooltip: 'Halaman sebelumnya',
            icon: const Icon(Icons.chevron_left),
            onPressed: adaSebelumnya ? () => onHalaman(vm.halamanSekarang - 1) : null,
          ),
          IconButton(
            tooltip: 'Halaman berikutnya',
            icon: const Icon(Icons.chevron_right),
            onPressed: adaBerikutnya ? () => onHalaman(vm.halamanSekarang + 1) : null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE KOSONG / ERROR
// =============================================================================

class _StateKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget? aksi;

  const _StateKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    this.aksi,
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
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(ikon, size: 32, color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s1),
              Text(
                pesan,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              if (aksi != null) ...[
                const SizedBox(height: AppSpacing.s6),
                aksi!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SKELETON (kerangka saat memuat, selebar kartu)
// =============================================================================

class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _kontrol.repeat(reverse: true);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _balok(Color warna, double tinggi) {
    return Container(
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    final List<Widget> baris = [];

    for (int i = 0; i < 6; i++) {
      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s4,
          ),
          child: Row(
            children: [
              Expanded(flex: 4, child: _balok(warna, 16)),
              const SizedBox(width: AppSpacing.s6),
              Expanded(flex: 2, child: _balok(warna, 16)),
              const SizedBox(width: AppSpacing.s6),
              Expanded(flex: 3, child: _balok(warna, 16)),
              const SizedBox(width: AppSpacing.s6),
              Expanded(flex: 2, child: _balok(warna, 16)),
            ],
          ),
        ),
      );
      if (i < 5) {
        baris.add(const Divider());
      }
    }

    return Semantics(
      label: 'Memuat data kehamilan',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_kontrol),
          child: Column(children: baris),
        ),
      ),
    );
  }
}