import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/supplier_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/supplier_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman detail supplier (Admin).
///
/// Mengikuti CRUD_DESIGN.md bagian 4B (Halaman Detail / Show):
///  - header detail FULL WIDTH: tombol kembali, judul, dan aksi (Ubah, Hapus),
///  - kartu profil ringkas (avatar, nama, ID, status kontak),
///  - grid informasi 2 kolom di layar >= md (Kontak | Kelengkapan Data),
///    1 kolom di mobile, lalu kartu Alamat selebar penuh.
///
/// Prinsip UI/UX yang diterapkan:
///  - Orientasi jelas: tombol kembali + judul + nama data yang sedang dilihat.
///  - Hierarki visual: nama (terbesar) > label (kecil, abu-abu) > nilai.
///  - Semua state ditangani: memuat (skeleton), data tidak ditemukan,
///    error + "Coba Lagi", dan tarik-untuk-memuat-ulang (pull to refresh).
///  - Data kosong tidak dibiarkan blank: ditulis "Belum diisi" lengkap dengan ikon.
///  - Status tidak hanya bergantung warna: selalu disertai ikon + teks
///    (ramah pengguna buta warna).
///  - Aksi berbahaya (Hapus) dipisah secara visual (merah, outline) dan
///    SELALU meminta konfirmasi; kegagalan karena data dipakai (409) dijelaskan.
///  - Efisiensi: tombol salin (No. HP & Alamat) dengan umpan balik toast.
///  - Aksesibilitas: target sentuh >= 44 dp, tooltip, Semantics, teks bisa
///    diseleksi (SelectableText), layout mobile menumpuk & tombol selebar layar.
///
/// Kontrak yang dibutuhkan dari [SupplierViewModel] (turunan BaseViewModel):
///   SupplierModel? detail                       // hasil muatDetail
///   Future<bool> muatDetail(int id)             // GET /admin/supplier/{id}
///   Future<bool> hapus(int id)                  // DELETE /admin/supplier/{id}
///   sedangMemuat, sedangMenyimpan, adaError, error, pesanError, bersihkanError()
/// dan dari [SupplierModel]: id, namaSupplier, noHp (String?), alamat (String?).
class AdminSupplierShow extends StatelessWidget {
  /// ID dari path (/admin/supplier/:id).
  final String id;

  const AdminSupplierShow({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // View model dibuat di sini agar halaman berdiri sendiri; app_router.dart
    // cukup memanggil `AdminSupplierShow(id: ...)`.
    return ChangeNotifierProvider<SupplierViewModel>(
      create: (_) => SupplierViewModel(),
      child: _SupplierShowIsi(idTeks: id),
    );
  }
}

// =============================================================================
// WARNA PASTEL (sesuai CRUD_DESIGN.md bagian 3B)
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

class _SupplierShowIsi extends StatefulWidget {
  final String idTeks;
  const _SupplierShowIsi({required this.idTeks});

  @override
  State<_SupplierShowIsi> createState() => _SupplierShowIsiState();
}

class _SupplierShowIsiState extends State<_SupplierShowIsi> {
  late final int? _id = int.tryParse(widget.idTeks);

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

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    final int? id = _id;
    if (id == null) {
      return; // ID tidak valid -> tampilan "tidak ditemukan"
    }
    await context.read<SupplierViewModel>().muatDetail(id);
  }

  void _kembali() => context.go(AppRoutes.adminSupplier);

  void _ubah() {
    final int? id = _id;
    if (id == null) {
      return;
    }
    context.go(AppRoutes.toAdminSupplierEdit(id.toString()));
  }

  Future<void> _hapus(SupplierModel supplier) async {
    final SupplierViewModel vm = context.read<SupplierViewModel>();
    if (vm.sedangMenyimpan) {
      return;
    }

    final bool yakin = await Notifier.konfirmasiHapus(
      context,
      nama: supplier.namaSupplier,
    );
    if (!yakin || !mounted) {
      return;
    }

    final bool berhasil = await vm.hapus(supplier.id);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(
        context,
        'Supplier "${supplier.namaSupplier}" berhasil dihapus.',
      );
      context.go(AppRoutes.adminSupplier);
      return;
    }

    final bool dipakai = vm.error?.konflik ?? false;
    final String pesan = dipakai
        ? 'Supplier ini sudah dipakai pada data pembelian obat sehingga tidak dapat dihapus.'
        : (vm.pesanError ?? 'Supplier gagal dihapus. Silakan coba lagi.');
    Notifier.gagal(context, pesan);
    vm.bersihkanError();
  }

  /// Menyalin teks ke clipboard + umpan balik ke pengguna.
  Future<void> _salin(String label, String teks) async {
    await Clipboard.setData(ClipboardData(text: teks));
    if (!mounted) {
      return;
    }
    Notifier.sukses(context, '$label disalin ke papan klip.');
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final SupplierViewModel vm = context.watch<SupplierViewModel>();
    final SupplierModel? data = vm.detail;

    Widget isi;
    if (data != null) {
      isi = _IsiDetail(data: data, onSalin: _salin);
    } else if (_id == null || (vm.error?.tidakDitemukan ?? false)) {
      isi = _StateGagal(
        ikon: Icons.search_off_outlined,
        judul: 'Supplier tidak ditemukan',
        pesan: 'Data supplier ini tidak ada atau sudah dihapus.',
        teksTombol: 'Kembali ke Daftar',
        ikonTombol: Icons.arrow_back,
        onTombol: _kembali,
      );
    } else if (vm.adaError && !vm.sedangMemuat) {
      isi = _StateGagal(
        ikon: Icons.cloud_off_outlined,
        judul: 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: 'Coba Lagi',
        ikonTombol: Icons.refresh,
        onTombol: _muat,
      );
    } else {
      isi = const _SkeletonDetail();
    }

    return RefreshIndicator(
      onRefresh: _muat,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                nama: data?.namaSupplier,
                onKembali: _kembali,
                // Aksi baru aktif setelah data tersedia.
                onUbah: data == null ? null : _ubah,
                onHapus: (data == null || vm.sedangMenyimpan)
                    ? null
                    : () => _hapus(data),
                menghapus: vm.sedangMenyimpan,
              ),
              const SizedBox(height: AppSpacing.s6),
              // Garis kemajuan tipis saat data dimuat ulang (data lama tetap terlihat).
              SizedBox(
                height: 3,
                child: (vm.sedangMemuat && data != null)
                    ? const LinearProgressIndicator()
                    : null,
              ),
              isi,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 1. HEADER (judul + aksi)
// =============================================================================

class _Header extends StatelessWidget {
  final String? nama;
  final VoidCallback onKembali;
  final VoidCallback? onUbah;
  final VoidCallback? onHapus;
  final bool menghapus;

  const _Header({
    required this.nama,
    required this.onKembali,
    required this.onUbah,
    required this.onHapus,
    required this.menghapus,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final String deskripsi = (nama == null || nama!.isEmpty)
        ? 'Informasi lengkap pemasok obat.'
        : 'Informasi lengkap pemasok "$nama".';

    final Widget teks = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar supplier',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Detail Supplier', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                deskripsi,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final Widget tombolUbah = FilledButton.icon(
      onPressed: onUbah,
      icon: const Icon(Icons.edit_outlined),
      label: const Text('Ubah'),
    );

    final Widget tombolHapus = OutlinedButton.icon(
      onPressed: onHapus,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.danger,
        side: BorderSide(
          color: onHapus == null
              ? tema.colorScheme.outlineVariant
              : AppColors.danger,
        ),
      ),
      icon: menghapus
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.delete_outline),
      label: Text(menghapus ? 'Menghapus...' : 'Hapus'),
    );

    // Mobile: tombol turun ke bawah, berdampingan dan selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          teks,
          const SizedBox(height: AppSpacing.s4),
          Row(
            children: [
              Expanded(child: tombolHapus),
              const SizedBox(width: AppSpacing.s3),
              Expanded(child: tombolUbah),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: teks),
        const SizedBox(width: AppSpacing.s4),
        tombolHapus,
        const SizedBox(width: AppSpacing.s3),
        tombolUbah,
      ],
    );
  }
}

// =============================================================================
// 2. ISI DETAIL (profil + grid informasi)
// =============================================================================

class _IsiDetail extends StatelessWidget {
  final SupplierModel data;
  final Future<void> Function(String label, String teks) onSalin;

  const _IsiDetail({required this.data, required this.onSalin});

  @override
  Widget build(BuildContext context) {
    final bool lebar = !context.isMobile; // >= md -> grid 2 kolom

    final Widget kartuKontak = _KartuKontak(data: data, onSalin: onSalin);
    final Widget kartuLengkap = _KartuKelengkapan(data: data);

    final Widget grid = lebar
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: kartuKontak),
                const SizedBox(width: AppSpacing.s4),
                Expanded(child: kartuLengkap),
              ],
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kartuKontak,
              const SizedBox(height: AppSpacing.s4),
              kartuLengkap,
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuProfil(data: data),
        const SizedBox(height: AppSpacing.s4),
        grid,
        const SizedBox(height: AppSpacing.s4),
        _KartuAlamat(data: data, onSalin: onSalin),
        const SizedBox(height: AppSpacing.s6),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Kartu profil: avatar + nama + ID + status kontak
// -----------------------------------------------------------------------------

class _KartuProfil extends StatelessWidget {
  final SupplierModel data;
  const _KartuProfil({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final skema = tema.colorScheme;
    final String huruf = data.namaSupplier.trim().isEmpty
        ? '?'
        : data.namaSupplier.trim()[0].toUpperCase();

    final Widget avatar = ExcludeSemantics(
      child: CircleAvatar(
        radius: 32,
        backgroundColor: skema.primaryContainer,
        foregroundColor: skema.onPrimaryContainer,
        child: Text(
          huruf,
          style: tema.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: skema.onPrimaryContainer,
          ),
        ),
      ),
    );

    final Widget identitas = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          data.namaSupplier,
          style: tema.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.s2),
        Wrap(
          spacing: AppSpacing.s2,
          runSpacing: AppSpacing.s2,
          children: [
            _Lencana(
              ikon: Icons.tag,
              teks: 'ID Supplier: ${data.id}',
              latar: _pastelBiru.latar,
              warnaTeks: const Color(0xFF075985),
            ),
            _Lencana(
              ikon: _terisi(data.noHp)
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              teks: _terisi(data.noHp) ? 'Ada No. HP' : 'Belum ada No. HP',
              latar: _terisi(data.noHp)
                  ? _pastelHijau.latar
                  : _pastelKuning.latar,
              warnaTeks: _terisi(data.noHp)
                  ? const Color(0xFF065F46)
                  : const Color(0xFF92400E),
            ),
          ],
        ),
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: context.isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  avatar,
                  const SizedBox(height: AppSpacing.s3),
                  identitas,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  avatar,
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: identitas),
                ],
              ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Kartu kontak
// -----------------------------------------------------------------------------

class _KartuKontak extends StatelessWidget {
  final SupplierModel data;
  final Future<void> Function(String label, String teks) onSalin;

  const _KartuKontak({required this.data, required this.onSalin});

  @override
  Widget build(BuildContext context) {
    return _KartuInfo(
      ikon: Icons.phone_in_talk_outlined,
      warna: _pastelHijau,
      judul: 'Kontak',
      anak: _BarisInfo(
        label: 'No. HP',
        nilai: data.noHp,
        pesanKosong: 'Belum diisi. Tambahkan lewat tombol Ubah.',
        namaSalin: 'No. HP',
        onSalin: onSalin,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Kartu alamat (full width)
// -----------------------------------------------------------------------------

class _KartuAlamat extends StatelessWidget {
  final SupplierModel data;
  final Future<void> Function(String label, String teks) onSalin;

  const _KartuAlamat({required this.data, required this.onSalin});

  @override
  Widget build(BuildContext context) {
    return _KartuInfo(
      ikon: Icons.location_on_outlined,
      warna: _pastelPink,
      judul: 'Alamat',
      anak: _BarisInfo(
        label: 'Alamat lengkap',
        nilai: data.alamat,
        pesanKosong: 'Belum diisi. Tambahkan lewat tombol Ubah.',
        namaSalin: 'Alamat',
        onSalin: onSalin,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Kartu kelengkapan data (checklist + progres)
// -----------------------------------------------------------------------------

class _KartuKelengkapan extends StatelessWidget {
  final SupplierModel data;
  const _KartuKelengkapan({required this.data});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final List<_ItemCek> item = [
      _ItemCek('Nama supplier', _terisi(data.namaSupplier)),
      _ItemCek('No. HP', _terisi(data.noHp)),
      _ItemCek('Alamat', _terisi(data.alamat)),
    ];

    int terisi = 0;
    for (final i in item) {
      if (i.terisi) {
        terisi++;
      }
    }
    final bool lengkap = terisi == item.length;

    final List<Widget> baris = [];
    for (final i in item) {
      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s1),
          child: Row(
            children: [
              Icon(
                i.terisi ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 20,
                color: i.terisi ? AppColors.success : AppColors.warning,
              ),
              const SizedBox(width: AppSpacing.s2),
              Expanded(child: Text(i.label, style: tema.textTheme.bodyMedium)),
              // Teks status mendampingi ikon (tidak hanya bergantung warna).
              Text(
                i.terisi ? 'Terisi' : 'Belum diisi',
                style: tema.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _KartuInfo(
      ikon: Icons.fact_check_outlined,
      warna: _pastelKuning,
      judul: 'Kelengkapan Data',
      anak: Semantics(
        container: true,
        label: 'Kelengkapan data: $terisi dari ${item.length} terisi',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '$terisi / ${item.length}',
                  style: tema.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    lengkap ? 'Data sudah lengkap' : 'Data belum lengkap',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            ClipRRect(
              borderRadius: AppRadius.smAll,
              child: LinearProgressIndicator(
                value: terisi / item.length,
                minHeight: 8,
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            ...baris,
          ],
        ),
      ),
    );
  }
}

class _ItemCek {
  final String label;
  final bool terisi;
  const _ItemCek(this.label, this.terisi);
}

// =============================================================================
// KOMPONEN BERSAMA
// =============================================================================

/// Kartu informasi: kotak ikon pastel + judul, lalu isi di bawahnya.
class _KartuInfo extends StatelessWidget {
  final IconData ikon;
  final _Pastel warna;
  final String judul;
  final Widget anak;

  const _KartuInfo({
    required this.ikon,
    required this.warna,
    required this.judul,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: warna.latar,
                      borderRadius: AppRadius.lgAll,
                    ),
                    child: Icon(ikon, color: warna.ikon, size: 22),
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(judul, style: tema.textTheme.titleMedium),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.s4),
            anak,
          ],
        ),
      ),
    );
  }
}

/// Satu pasang label + nilai. Bila nilai kosong tampil pesan "belum diisi";
/// bila ada, tersedia tombol salin.
class _BarisInfo extends StatelessWidget {
  final String label;
  final String? nilai;
  final String pesanKosong;
  final String namaSalin;
  final Future<void> Function(String label, String teks) onSalin;

  const _BarisInfo({
    required this.label,
    required this.nilai,
    required this.pesanKosong,
    required this.namaSalin,
    required this.onSalin,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bool ada = _terisi(nilai);

    final Widget isi = ada
        ? SelectableText(nilai!.trim(), style: tema.textTheme.bodyLarge)
        : Row(
            children: [
              const Icon(Icons.error_outline, size: 18, color: AppColors.warning),
              const SizedBox(width: AppSpacing.s2),
              Expanded(
                child: Text(
                  pesanKosong,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.s1),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: isi),
            if (ada)
              IconButton(
                tooltip: 'Salin $namaSalin',
                icon: const Icon(Icons.copy_outlined, size: 20),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => onSalin(namaSalin, nilai!.trim()),
              ),
          ],
        ),
      ],
    );
  }
}

/// Lencana kecil. Selalu berisi ikon + teks, tidak hanya warna.
class _Lencana extends StatelessWidget {
  final IconData ikon;
  final String teks;
  final Color latar;
  final Color warnaTeks;

  const _Lencana({
    required this.ikon,
    required this.teks,
    required this.latar,
    required this.warnaTeks,
  });

  @override
  Widget build(BuildContext context) {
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
          Icon(ikon, size: 14, color: warnaTeks),
          const SizedBox(width: AppSpacing.s1),
          Text(
            teks,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: warnaTeks,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STATE: MEMUAT (SKELETON) & GAGAL / TIDAK DITEMUKAN
// =============================================================================

/// Kerangka halaman detail (lebar 100%, mengikuti bentuk kartu asli).
class _SkeletonDetail extends StatelessWidget {
  const _SkeletonDetail();

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang(double? lebar, {double tinggi = 14}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    Widget kartu(List<Widget> isi) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: isi,
          ),
        ),
      );
    }

    final Widget profil = kartu([
      Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                batang(220, tinggi: 20),
                const SizedBox(height: AppSpacing.s3),
                batang(140),
              ],
            ),
          ),
        ],
      ),
    ]);

    Widget kartuIsi() {
      return kartu([
        batang(120, tinggi: 18),
        const SizedBox(height: AppSpacing.s6),
        batang(80, tinggi: 10),
        const SizedBox(height: AppSpacing.s2),
        batang(double.infinity),
        const SizedBox(height: AppSpacing.s4),
        batang(180),
      ]);
    }

    final Widget grid = context.isMobile
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              kartuIsi(),
              const SizedBox(height: AppSpacing.s4),
              kartuIsi(),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kartuIsi()),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: kartuIsi()),
            ],
          );

    return Semantics(
      label: 'Memuat detail supplier',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            profil,
            const SizedBox(height: AppSpacing.s4),
            grid,
            const SizedBox(height: AppSpacing.s4),
            kartuIsi(),
          ],
        ),
      ),
    );
  }
}

/// Tampilan di tengah kartu: data tidak ditemukan / gagal dimuat.
class _StateGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final IconData ikonTombol;
  final VoidCallback onTombol;

  const _StateGagal({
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

    return Card(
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