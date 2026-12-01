import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/peran_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Tambah Peran (Admin).  Rute: AppRoutes.adminPeranCreate
///
/// Mengikuti CRUD_DESIGN.md: kartu form full-width, grid 2 kolom di layar lebar,
/// tombol Batal / Simpan di kanan bawah kartu.
///
/// ---------------------------------------------------------------------------
/// KONTRAK PeranViewModel (extends BaseViewModel) YANG DIBUTUHKAN HALAMAN INI
/// ---------------------------------------------------------------------------
///   Future<bool> tambah(Map<String, dynamic> data);   // pakai kirim()
///       data = {'nama_peran': String, 'keterangan': String?}
///   Error validasi 422 dibaca lewat vm.kesalahanUntuk('nama_peran') dst.
///
/// Nama field JSON mengikuti tabel `peran`: nama_peran, keterangan.
class AdminPeranCreate extends StatelessWidget {
  const AdminPeranCreate({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PeranViewModel>(
      create: (_) => PeranViewModel(),
      child: const _PeranCreateBody(),
    );
  }
}

/// Peran bawaan tidak boleh dibuat ulang (dilindungi server).
const Set<String> _peranBawaan = {'admin', 'bidan', 'staf', 'owner'};

const int _maksNama = 50; // varchar(50)
const int _maksKeterangan = 255; // varchar(255)

class _PeranCreateBody extends StatefulWidget {
  const _PeranCreateBody();

  @override
  State<_PeranCreateBody> createState() => _PeranCreateBodyState();
}

class _PeranCreateBodyState extends State<_PeranCreateBody> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _keteranganCtrl = TextEditingController();

  bool _selesai = false; // true setelah berhasil simpan (matikan penjaga keluar)

  bool get _kotor =>
      _namaCtrl.text.trim().isNotEmpty || _keteranganCtrl.text.trim().isNotEmpty;

  @override
  void dispose() {
    _namaCtrl.dispose();
    _keteranganCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; server tetap memvalidasi ulang)
  // ---------------------------------------------------------------------------

  String? _validasiNama(String? nilai) {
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
    setState(() {}); // memperbarui status "kotor"
    // Pengguna mulai memperbaiki isian -> hapus pesan error dari server.
    context.read<PeranViewModel>().bersihkanError();
  }

  Future<void> _simpan() async {
    final vm = context.read<PeranViewModel>();
    if (vm.sedangMenyimpan) return;

    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final String keterangan = _keteranganCtrl.text.trim();
    final bool berhasil = await vm.tambah({
      'nama_peran': _namaCtrl.text.trim(),
      'keterangan': keterangan.isEmpty ? null : keterangan,
    });
    if (!mounted) return;

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Peran "${_namaCtrl.text.trim()}" berhasil ditambahkan.');
      context.go(AppRoutes.adminPeran);
      return;
    }

    // Gagal. Untuk 422, pesan per kolom sudah tampil di bawah kolom terkait.
    if (vm.error?.validasiGagal ?? false) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Peran gagal disimpan.');
    }
  }

  /// Kembali ke daftar. Jika ada isian yang belum disimpan, tanya dulu.
  Future<void> _kembali() async {
    if (_kotor && !_selesai) {
      final bool buang = await Notifier.konfirmasi(
        context,
        judul: 'Buang isian?',
        pesan: 'Isian yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengisi',
        warnaYa: AppColors.danger,
      );
      if (!buang || !mounted) return;
    }
    context.go(AppRoutes.adminPeran);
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
              Container(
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
                            _bangunInfo(tema),
                            const SizedBox(height: AppSpacing.s6),
                            _bangunKolom(vm, menyimpan),
                            const SizedBox(height: AppSpacing.s2),
                            Text(
                              '* wajib diisi',
                              style: tema.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.s4),
                      child: _bangunTombol(menyimpan),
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
                child: Text('Tambah Peran', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Buat peran baru untuk dipakai pada akun pengguna.',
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

  /// Petunjuk singkat di awal form (bantuan sebelum pengguna salah mengisi).
  Widget _bangunInfo(ThemeData tema) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE), // sky-100
        borderRadius: AppRadius.lgAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 20, color: Color(0xFF0369A1)),
          const SizedBox(width: AppSpacing.s2),
          const Expanded(
            child: Text(
              'Nama peran harus unik. Nama peran bawaan (admin, bidan, staf, owner) '
              'tidak dapat dibuat ulang.',
              style: TextStyle(fontSize: 14, color: Color(0xFF0C4A6E)),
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
      autofocus: true,
      maxLength: _maksNama,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.none,
      validator: _validasiNama,
      onChanged: _saatBerubah,
      decoration: InputDecoration(
        labelText: 'Nama Peran *',
        hintText: 'Contoh: kasir',
        helperText: 'Dipakai sebagai pengenal peran.',
        prefixIcon: const Icon(Icons.badge_outlined),
        errorText: vm.kesalahanUntuk('nama_peran'),
      ),
    );

    final keteranganField = TextFormField(
      controller: _keteranganCtrl,
      enabled: !menyimpan,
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

  Widget _bangunTombol(bool menyimpan) {
    final batal = OutlinedButton(
      onPressed: menyimpan ? null : _kembali,
      child: const Text('Batal'),
    );

    final simpan = FilledButton.icon(
      onPressed: menyimpan ? null : _simpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );

    return LayoutBuilder(
      builder: (context, kendala) {
        if (kendala.maxWidth >= 480) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [batal, const SizedBox(width: AppSpacing.s3), simpan],
          );
        }
        // Layar sempit: tombol penuh; aksi utama di atas.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [simpan, const SizedBox(height: AppSpacing.s2), batal],
        );
      },
    );
  }
}