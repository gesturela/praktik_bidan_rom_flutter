import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/peran_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Ubah Peran (Admin).  Rute: AppRoutes.adminPeranEdit (/admin/peran/:id/edit)
///
/// Mengikuti CRUD_DESIGN.md: kartu form full-width, grid 2 kolom di layar lebar,
/// tombol Batal / Simpan di kanan bawah kartu.
///
/// ---------------------------------------------------------------------------
/// KONTRAK PeranViewModel (extends BaseViewModel) YANG DIBUTUHKAN HALAMAN INI
/// ---------------------------------------------------------------------------
///   PeranModel? peran;                                  // hasil muatDetail
///   Future<bool> muatDetail(String id);                 // pakai jalankan()
///   Future<bool> ubah(String id, Map<String, dynamic> data);  // pakai kirim()
///       data = {'nama_peran': String, 'keterangan': String?}
///   Error validasi 422 dibaca lewat vm.kesalahanUntuk('nama_peran') dst.
///
/// PeranModel: id, namaPeran, keterangan (String?).
class AdminPeranEdit extends StatelessWidget {
  final String id; // dari state.pathParameters['id']

  const AdminPeranEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PeranViewModel>(
      create: (_) => PeranViewModel()..muatDetail(id),
      child: _PeranEditBody(id: id),
    );
  }
}

/// Peran bawaan: namanya dipakai langsung oleh server & router, jadi tidak
/// boleh diganti. Hanya keterangannya yang boleh diubah.
const Set<String> _peranBawaan = {'admin', 'bidan', 'staf', 'owner'};

const int _maksNama = 50; // varchar(50)
const int _maksKeterangan = 255; // varchar(255)

class _PeranEditBody extends StatefulWidget {
  final String id;
  const _PeranEditBody({required this.id});

  @override
  State<_PeranEditBody> createState() => _PeranEditBodyState();
}

class _PeranEditBodyState extends State<_PeranEditBody> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _keteranganCtrl = TextEditingController();

  late final PeranViewModel _vm;

  bool _terisi = false; // true setelah data lama dimasukkan ke form
  bool _bawaan = false; // peran bawaan -> nama dikunci
  bool _selesai = false; // true setelah berhasil simpan (matikan penjaga keluar)
  String _awalNama = '';
  String _awalKeterangan = '';

  /// Ada perubahan dibanding data awal dari server.
  bool get _kotor =>
      _terisi &&
      (_namaCtrl.text.trim() != _awalNama ||
          _keteranganCtrl.text.trim() != _awalKeterangan);

  @override
  void initState() {
    super.initState();
    _vm = context.read<PeranViewModel>();
    _vm.addListener(_isiBilaSiap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _isiBilaSiap());
  }

  @override
  void dispose() {
    _vm.removeListener(_isiBilaSiap);
    _namaCtrl.dispose();
    _keteranganCtrl.dispose();
    super.dispose();
  }

  /// Memasukkan data dari server ke form (hanya sekali).
  void _isiBilaSiap() {
    if (_terisi || !mounted) return;
    final peran = _vm.peran;
    if (peran == null) return;

    _awalNama = peran.namaPeran.trim();
    _awalKeterangan = (peran.keterangan ?? '').trim();
    _namaCtrl.text = _awalNama;
    _keteranganCtrl.text = _awalKeterangan;
    _bawaan = _peranBawaan.contains(_awalNama.toLowerCase());

    setState(() => _terisi = true);
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; server tetap memvalidasi ulang)
  // ---------------------------------------------------------------------------

  String? _validasiNama(String? nilai) {
    if (_bawaan) return null; // dikunci, tidak diubah
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Nama peran wajib diisi.';
    }
    if (teks.length > _maksNama) {
      return 'Nama peran maksimal $_maksNama karakter.';
    }
    if (_peranBawaan.contains(teks.toLowerCase())) {
      return 'Nama "$teks" sudah dipakai peran bawaan.';
    }
    return null;
  }

  String? _validasiKeterangan(String? nilai) {
    if ((nilai ?? '').trim().length > _maksKeterangan) {
      return 'Keterangan maksimal $_maksKeterangan karakter.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatBerubah(String _) {
    setState(() {}); // memperbarui status "kotor" & tombol Simpan
    _vm.bersihkanError(); // hapus pesan error server saat pengguna mengetik
  }

  Future<void> _simpan() async {
    if (_vm.sedangMenyimpan) return;

    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final String keterangan = _keteranganCtrl.text.trim();
    final bool berhasil = await _vm.ubah(widget.id, {
      'nama_peran': _namaCtrl.text.trim(),
      'keterangan': keterangan.isEmpty ? null : keterangan,
    });
    if (!mounted) return;

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Peran "${_namaCtrl.text.trim()}" berhasil diperbarui.');
      context.go(AppRoutes.adminPeran);
      return;
    }

    // Gagal. Untuk 422, pesan per kolom sudah tampil di bawah kolom terkait.
    if (_vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, _vm.pesanError ?? 'Perubahan gagal disimpan.');
    }
  }

  /// Kembali ke daftar. Jika ada perubahan yang belum disimpan, tanya dulu.
  Future<void> _kembali() async {
    if (_kotor && !_selesai) {
      final bool buang = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengubah',
        warnaYa: AppColors.danger,
      );
      if (!buang || !mounted) return;
    }
    context.go(AppRoutes.adminPeran);
  }

  void _muatUlang() {
    _vm.muatDetail(widget.id);
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PeranViewModel>();
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;

    return PopScope(
      canPop: !_kotor || _selesai,
      onPopInvokedWithResult: (sudahKembali, _) async {
        if (sudahKembali) return;
        await _kembali();
      },
      child: SingleChildScrollView(
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _bangunHeader(tema, menyimpan),
              const SizedBox(height: AppSpacing.s6),
              _bangunKartu(vm, tema, menyimpan),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunKartu(PeranViewModel vm, ThemeData tema, bool menyimpan) {
    final dekorasi = BoxDecoration(
      color: tema.colorScheme.surface,
      borderRadius: AppRadius.xlAll,
      border: Border.all(color: tema.colorScheme.outlineVariant),
      boxShadow: AppShadows.sm,
    );

    // ---- 1) Data lama belum masuk ke form
    if (!_terisi) {
      // Gagal memuat (404 / jaringan / server)
      if (vm.adaError && !vm.sedangMemuat) {
        return Container(
          decoration: dekorasi,
          child: _KeadaanGagal(
            tidakDitemukan: vm.error?.tidakDitemukan ?? false,
            pesan: vm.pesanError ?? 'Terjadi kesalahan.',
            jaringan: vm.error?.masalahJaringan ?? false,
            onCobaLagi: _muatUlang,
            onKembali: () => context.go(AppRoutes.adminPeran),
          ),
        );
      }
      // Sedang memuat
      return Container(decoration: dekorasi, child: const _SkeletonForm());
    }

    // ---- 2) Form
    return Container(
      decoration: dekorasi,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Indikator proses menyimpan (status sistem terlihat).
          SizedBox(
            height: 2,
            child: menyimpan ? const LinearProgressIndicator() : null,
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _bangunJudulKartu(tema),
                  const SizedBox(height: AppSpacing.s4),
                  _bangunInfo(),
                  const SizedBox(height: AppSpacing.s6),
                  _bangunKolom(vm, menyimpan),
                  const SizedBox(height: AppSpacing.s2),
                  Text('* wajib diisi', style: tema.textTheme.bodySmall),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: _bangunTombol(tema, menyimpan),
          ),
        ],
      ),
    );
  }

  Widget _bangunHeader(ThemeData tema, bool menyimpan) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar peran',
          icon: const Icon(Icons.arrow_back),
          onPressed: menyimpan ? null : _kembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Ubah Peran', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                _terisi
                    ? 'Perbarui data peran "$_awalNama".'
                    : 'Perbarui data peran yang sudah ada.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bangunJudulKartu(ThemeData tema) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(
            Icons.badge_outlined,
            color: tema.colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: AppSpacing.s3),
        Text('Informasi Peran', style: tema.textTheme.titleMedium),
      ],
    );
  }

  /// Petunjuk di awal form. Untuk peran bawaan: jelaskan kenapa nama dikunci.
  Widget _bangunInfo() {
    final bool bawaan = _bawaan;
    final Color latar = bawaan ? const Color(0xFFFEF3C7) : const Color(0xFFE0F2FE);
    final Color ikon = bawaan ? const Color(0xFFB45309) : const Color(0xFF0369A1);
    final Color teks = bawaan ? const Color(0xFF78350F) : const Color(0xFF0C4A6E);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(color: latar, borderRadius: AppRadius.lgAll),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            bawaan ? Icons.lock_outline : Icons.info_outline,
            size: 20,
            color: ikon,
          ),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Text(
              bawaan
                  ? 'Ini peran bawaan sistem. Namanya dikunci karena dipakai untuk '
                      'hak akses; hanya keterangan yang dapat diubah.'
                  : 'Nama peran harus unik. Nama peran bawaan (admin, bidan, staf, '
                      'owner) tidak dapat dipakai.',
              style: TextStyle(fontSize: 14, color: teks),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunKolom(PeranViewModel vm, bool menyimpan) {
    final namaField = TextFormField(
      controller: _namaCtrl,
      enabled: !menyimpan,
      readOnly: _bawaan,
      maxLength: _maksNama,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.none,
      validator: _validasiNama,
      onChanged: _saatBerubah,
      decoration: InputDecoration(
        labelText: _bawaan ? 'Nama Peran (dikunci)' : 'Nama Peran *',
        hintText: 'Contoh: kasir',
        helperText: _bawaan
            ? 'Nama peran bawaan tidak dapat diubah.'
            : 'Dipakai sebagai pengenal peran.',
        prefixIcon: Icon(_bawaan ? Icons.lock_outline : Icons.badge_outlined),
        errorText: vm.kesalahanUntuk('nama_peran'),
        filled: true,
        fillColor: _bawaan ? Theme.of(context).colorScheme.surfaceContainerLow : null,
      ),
    );

    final keteranganField = TextFormField(
      controller: _keteranganCtrl,
      enabled: !menyimpan,
      autofocus: _bawaan, // nama dikunci -> langsung ke kolom yang bisa diubah
      maxLength: _maksKeterangan,
      minLines: 3,
      maxLines: 5,
      keyboardType: TextInputType.multiline,
      validator: _validasiKeterangan,
      onChanged: _saatBerubah,
      decoration: InputDecoration(
        labelText: 'Keterangan',
        hintText: 'Jelaskan fungsi peran ini (opsional)',
        alignLabelWithHint: true,
        errorText: vm.kesalahanUntuk('keterangan'),
      ),
    );

    return LayoutBuilder(
      builder: (context, kendala) {
        // Layar lebar: 2 kolom sejajar, mengisi 100% lebar kartu.
        if (kendala.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: namaField),
              const SizedBox(width: AppSpacing.s4),
              Expanded(flex: 3, child: keteranganField),
            ],
          );
        }
        // Layar sempit: ditumpuk satu kolom.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            namaField,
            const SizedBox(height: AppSpacing.s4),
            keteranganField,
          ],
        );
      },
    );
  }

  Widget _bangunTombol(ThemeData tema, bool menyimpan) {
    final bool adaPerubahan = _kotor;

    final batal = OutlinedButton(
      onPressed: menyimpan ? null : _kembali,
      child: const Text('Batal'),
    );

    final simpan = FilledButton.icon(
      // Tidak ada perubahan -> tombol nonaktif (alasannya dijelaskan di teks).
      onPressed: (menyimpan || !adaPerubahan) ? null : _simpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    final petunjuk = Text(
      adaPerubahan ? 'Ada perubahan yang belum disimpan.' : 'Belum ada perubahan.',
      style: tema.textTheme.bodySmall,
    );

    return LayoutBuilder(
      builder: (context, kendala) {
        if (kendala.maxWidth >= 560) {
          return Row(
            children: [
              Expanded(child: petunjuk),
              batal,
              const SizedBox(width: AppSpacing.s3),
              simpan,
            ],
          );
        }
        // Layar sempit: tombol penuh; aksi utama di atas.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            petunjuk,
            const SizedBox(height: AppSpacing.s3),
            simpan,
            const SizedBox(height: AppSpacing.s2),
            batal,
          ],
        );
      },
    );
  }
}

// =============================================================================
// KEADAAN: GAGAL MEMUAT & SKELETON
// =============================================================================

class _KeadaanGagal extends StatelessWidget {
  final bool tidakDitemukan;
  final bool jaringan;
  final String pesan;
  final VoidCallback onCobaLagi;
  final VoidCallback onKembali;

  const _KeadaanGagal({
    required this.tidakDitemukan,
    required this.jaringan,
    required this.pesan,
    required this.onCobaLagi,
    required this.onKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final IconData ikon = tidakDitemukan
        ? Icons.search_off
        : (jaringan ? Icons.wifi_off_outlined : Icons.error_outline);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s10),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ikon,
              size: 48,
              color: tidakDitemukan
                  ? tema.colorScheme.onSurfaceVariant
                  : AppColors.danger,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              tidakDitemukan ? 'Peran tidak ditemukan' : 'Data gagal dimuat',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s4),
            // 404 tidak bisa dicoba ulang -> hanya tombol kembali.
            if (tidakDitemukan)
              FilledButton(onPressed: onKembali, child: const Text('Kembali ke Daftar'))
            else
              Wrap(
                spacing: AppSpacing.s3,
                runSpacing: AppSpacing.s2,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(onPressed: onKembali, child: const Text('Kembali')),
                  FilledButton.icon(
                    onPressed: onCobaLagi,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton: bentuknya meniru form agar tidak ada lompatan tata letak.
class _SkeletonForm extends StatefulWidget {
  const _SkeletonForm();

  @override
  State<_SkeletonForm> createState() => _SkeletonFormState();
}

class _SkeletonFormState extends State<_SkeletonForm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, required double tinggi}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.lgAll,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Memuat data peran',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_ctrl),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _batang(lebar: 40, tinggi: 40),
                    const SizedBox(width: AppSpacing.s3),
                    _batang(lebar: 140, tinggi: 18),
                  ],
                ),
                const SizedBox(height: AppSpacing.s4),
                _batang(tinggi: 48),
                const SizedBox(height: AppSpacing.s6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: _batang(tinggi: 56)),
                    const SizedBox(width: AppSpacing.s4),
                    Expanded(flex: 3, child: _batang(tinggi: 120)),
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