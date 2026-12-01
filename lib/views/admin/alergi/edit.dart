import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/alergi_pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/alergi_pasien_view_model.dart';
import '../../../services/admin/alergi_pasien_service.dart';
import '../../partials/notifier.dart';

/// Halaman ubah alergi pasien (Admin).  Rute: AppRoutes.adminAlergiEdit
///
///   /admin/alergi/edit?pasien_id=5&nama_alergi=Penisilin
///
/// Alergi memakai kunci gabungan (pasien_id + nama_alergi). Karena kunci itu
/// adalah identitas data, Pasien dan Nama Alergi ditampilkan HANYA-BACA;
/// yang dapat diubah adalah Keterangan. Untuk mengganti nama alergi,
/// hapus lalu tambahkan data baru (dijelaskan di halaman).
///
/// Tata letak sama dengan create.dart (CRUD_DESIGN.md bagian 4A), ditambah:
///   - memuat data lebih dulu (skeleton -> form terisi)
///   - state "tidak ditemukan" / gagal memuat dengan tombol Coba Lagi
///   - mendeteksi perubahan: konfirmasi saat keluar, info bila tidak ada perubahan
///   - tombol "Kembalikan Data Awal"
///
/// Kontrak yang dibutuhkan dari [AlergiPasienViewModel] (extends BaseViewModel):
///   AlergiPasienModel? alergi                                  // hasil muatDetail
///   Future<void> muatDetail(String pasienId, String namaAlergi) // memakai jalankan()
///   Future<bool> ubah(String pasienId, String namaAlergi,
///                     Map<String, dynamic> data)                // memakai kirim()
///   bool sedangMemuat, sedangMenyimpan, sibuk, adaError
///   ApiException? error, String? pesanError
///
/// Kunci data yang dikirim: keterangan (String? — kosong dikirim sebagai null).
/// pasien_id & nama_alergi dikirim lewat query oleh service (bukan body).
///
/// Kontrak yang dibutuhkan dari [AlergiPasienModel]:
///   int pasienId, String namaAlergi, String? keterangan, String? namaPasien
class AdminAlergiEdit extends StatelessWidget {
  final String pasienId; // dari ?pasien_id=
  final String namaAlergi; // dari ?nama_alergi=

  const AdminAlergiEdit({
    super.key,
    required this.pasienId,
    required this.namaAlergi,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AlergiPasienViewModel>(
      create: (_) => AlergiPasienViewModel(),
      child: _FormUbahAlergi(pasienId: pasienId, namaAlergi: namaAlergi),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

/// Satu elemen grid: [penuh] = true membuatnya selebar satu baris penuh.
class _Sel {
  final Widget isi;
  final bool penuh;

  const _Sel(this.isi, {this.penuh = false});
}

/// Nama pasien untuk ditampilkan; bila tidak dikirim API -> "ID 5".
String _teksPasien(AlergiPasienModel a) {
  final String nama =
      (AlergiPasienService.namaPasienDari(a.pasienId) ?? '').trim();
  if (nama.isNotEmpty) {
    return '$nama (ID ${a.pasienId})';
  }
  return 'ID ${a.pasienId}';
}

// =============================================================================
// HALAMAN
// =============================================================================

class _FormUbahAlergi extends StatefulWidget {
  final String pasienId;
  final String namaAlergi;

  const _FormUbahAlergi({required this.pasienId, required this.namaAlergi});

  @override
  State<_FormUbahAlergi> createState() => _FormUbahAlergiState();
}

class _FormUbahAlergiState extends State<_FormUbahAlergi> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _kunciKeterangan =
      GlobalKey<FormFieldState<String>>();
  final FocusNode _fokusKeterangan = FocusNode();

  final TextEditingController _keterangan = TextEditingController();

  /// Kesalahan dari server (422) untuk kolom keterangan. Dihapus saat diubah.
  String? _galatServer;

  /// Nilai awal (dari server) untuk mendeteksi perubahan & mengembalikan data.
  String _awal = '';

  /// Form sudah diisi dari data server?
  bool _terisi = false;

  /// true setelah berhasil disimpan, agar tidak muncul konfirmasi keluar.
  bool _selesai = false;

  /// Parameter rute lengkap? (kunci gabungan tidak boleh kosong)
  bool get _paramLengkap =>
      widget.pasienId.trim().isNotEmpty && widget.namaAlergi.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _paramLengkap) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _keterangan.dispose();
    _fokusKeterangan.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    _terisi = false;
    await context
        .read<AlergiPasienViewModel>()
        .muatDetail(widget.pasienId, widget.namaAlergi);
  }

  String _nilaiSekarang() => _keterangan.text.trim();

  /// Mengisi kolom dari data alergi dan mencatatnya sebagai nilai awal.
  void _isiDari(AlergiPasienModel a) {
    _keterangan.text = a.keterangan ?? '';
    _awal = _nilaiSekarang();
    _terisi = true;
  }

  /// Ada perubahan dari data awal?
  bool get _kotor => _terisi && _nilaiSekarang() != _awal;

  void _kembalikan() {
    final AlergiPasienModel? a = context.read<AlergiPasienViewModel>().alergi;
    if (a == null) {
      return;
    }
    context.read<AlergiPasienViewModel>().bersihkanError();
    setState(() {
      _galatServer = null;
      _isiDari(a);
    });
  }

  void _saatBerubah() {
    _galatServer = null;
    context.read<AlergiPasienViewModel>().bersihkanError();
    setState(() {}); // memperbarui status "ada perubahan"
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _keDaftar() {
    context.go(AppRoutes.toAdminAlergi(pasienId: widget.pasienId));
  }

  Future<void> _simpan() async {
    final AlergiPasienViewModel vm = context.read<AlergiPasienViewModel>();
    if (vm.sibuk) {
      return;
    }
    FocusScope.of(context).unfocus();

    if (!_kotor) {
      Notifier.info(context, 'Tidak ada perubahan yang perlu disimpan.');
      return;
    }

    final String teks = _nilaiSekarang();
    final bool berhasil = await vm.ubah(
      widget.pasienId,
      widget.namaAlergi,
      {'keterangan': teks.isEmpty ? null : teks},
    );
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Alergi "${widget.namaAlergi}" berhasil diperbarui.');
      context.go(
        AppRoutes.toAdminAlergiShow(widget.pasienId, widget.namaAlergi),
      );
      return;
    }

    final error = vm.error;
    if (error != null && error.validasiGagal) {
      // 422 -> tandai kolom keterangan.
      setState(() => _galatServer = error.kesalahanUntuk('keterangan'));
      _kunciForm.currentState?.validate();
      Notifier.peringatan(context, 'Data belum diterima. Periksa kolom yang ditandai.');
      _fokusKeterangan.requestFocus();
    } else if (error != null && error.tidakDitemukan) {
      Notifier.gagal(context, 'Data alergi sudah tidak ada. Muat ulang daftar alergi.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan perubahan.');
    }
  }

  /// Kembali ke daftar. Jika ada perubahan, minta konfirmasi dulu.
  Future<void> _keluar() async {
    if (_kotor && !_selesai) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang Anda buat belum disimpan dan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut Mengubah',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    _keDaftar();
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final AlergiPasienViewModel vm = context.watch<AlergiPasienViewModel>();
    final AlergiPasienModel? alergi = vm.alergi;

    // Isi form satu kali setelah data tiba (controller tidak memerlukan setState).
    if (alergi != null && !_terisi) {
      _isiDari(alergi);
    }

    Widget isi;
    if (!_paramLengkap) {
      isi = _KeadaanGagal(
        ikon: Icons.link_off_outlined,
        judul: 'Alamat halaman tidak lengkap',
        pesan: 'Alergi yang akan diubah tidak diketahui. '
            'Buka kembali dari daftar alergi.',
        saatCobaLagi: null,
        saatKembali: _keDaftar,
      );
    } else if (alergi == null && vm.sedangMemuat) {
      isi = const _KerangkaForm();
    } else if (alergi == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;
      isi = _KeadaanGagal(
        ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Alergi tidak ditemukan' : 'Data gagal dimuat',
        pesan: hilang
            ? 'Catatan alergi ini mungkin sudah dihapus. Kembali ke daftar untuk memilih data lain.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        // 404: percobaan ulang tidak berguna, tawarkan kembali ke daftar saja.
        saatCobaLagi: hilang ? null : _muat,
        saatKembali: _keDaftar,
      );
    } else {
      isi = _bangunForm(context, vm, alergi);
    }

    return PopScope(
      // Tombol kembali sistem: tahan dulu bila ada perubahan yang belum disimpan.
      canPop: !_kotor || _selesai,
      onPopInvokedWithResult: (sudahKembali, _) {
        if (!sudahKembali) {
          _keluar();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Kepala(
                alergi: alergi,
                nonaktif: vm.sibuk,
                saatKembali: _keluar,
              ),
              const SizedBox(height: AppSpacing.s6),
              isi,
            ],
          ),
        ),
      ),
    );
  }

  Widget _bangunForm(
    BuildContext context,
    AlergiPasienViewModel vm,
    AlergiPasienModel alergi,
  ) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;

    return Container(
      padding: EdgeInsets.all(sempit ? AppSpacing.s4 : AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Form(
        key: _kunciForm,
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ===== Bagian 1: Identitas (hanya-baca)
              const _JudulBagian(
                ikon: Icons.lock_outline,
                judul: 'Identitas Alergi',
                keterangan: 'Pasien dan nama alergi tidak dapat diubah.',
              ),
              const SizedBox(height: AppSpacing.s4),
              _GridForm(
                sel: [
                  _Sel(_BidangBacaSaja(
                    label: 'Pasien',
                    nilai: _teksPasien(alergi),
                    ikon: Icons.person_outline,
                  )),
                  _Sel(_BidangBacaSaja(
                    label: 'Nama Alergi',
                    nilai: alergi.namaAlergi,
                    ikon: Icons.warning_amber_rounded,
                  )),
                ],
              ),
              const SizedBox(height: AppSpacing.s3),
              const _Catatan(
                teks: 'Pasien dan nama alergi menjadi identitas data ini. '
                    'Jika salah, hapus catatan ini lalu tambahkan yang baru.',
              ),

              const SizedBox(height: AppSpacing.s6),
              const Divider(),
              const SizedBox(height: AppSpacing.s6),

              // ===== Bagian 2: Detail yang dapat diubah
              const _JudulBagian(
                ikon: Icons.notes_outlined,
                judul: 'Detail Alergi',
                keterangan: 'Reaksi yang muncul, tingkat keparahan, atau catatan lain.',
              ),
              const SizedBox(height: AppSpacing.s4),
              TextFormField(
                key: _kunciKeterangan,
                controller: _keterangan,
                focusNode: _fokusKeterangan,
                enabled: !vm.sibuk,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.newline,
                minLines: 4,
                maxLines: 4,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (_) => _galatServer,
                onChanged: (_) => _saatBerubah(),
                decoration: const InputDecoration(
                  labelText: 'Keterangan',
                  hintText: 'Reaksi yang muncul, tingkat keparahan, kapan terjadi...',
                  helperText: 'Opsional. Kosongkan bila tidak ada keterangan.',
                  helperMaxLines: 2,
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),

              const SizedBox(height: AppSpacing.s6),
              const Divider(),
              const SizedBox(height: AppSpacing.s4),

              // ===== Tombol aksi
              _BarisTombol(
                menyimpan: vm.sedangMenyimpan,
                sibuk: vm.sibuk,
                adaPerubahan: _kotor,
                saatBatal: _keluar,
                saatKembalikan: _kembalikan,
                saatSimpan: _simpan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KOMPONEN TAMPILAN
// =============================================================================

class _Kepala extends StatelessWidget {
  final AlergiPasienModel? alergi;
  final bool nonaktif;
  final VoidCallback saatKembali;

  const _Kepala({
    required this.alergi,
    required this.nonaktif,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Kembali ke daftar alergi',
          icon: const Icon(Icons.arrow_back),
          onPressed: nonaktif ? null : saatKembali,
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Ubah Alergi Pasien', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                alergi == null
                    ? 'Perbarui keterangan alergi pasien.'
                    : 'Memperbarui alergi "${alergi!.namaAlergi}" milik ${_teksPasien(alergi!)}.',
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _JudulBagian extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String keterangan;

  const _JudulBagian({
    required this.ikon,
    required this.judul,
    required this.keterangan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: tema.colorScheme.primaryContainer,
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(ikon, color: tema.colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(judul, style: tema.textTheme.titleMedium),
              ),
              Text(keterangan, style: tema.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Kolom hanya-baca: terlihat jelas sebagai data tetap (ikon gembok + latar
/// redup), tetapi tetap terbaca dengan kontras penuh (bukan kolom "disabled").
class _BidangBacaSaja extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;

  const _BidangBacaSaja({
    required this.label,
    required this.nilai,
    required this.ikon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      container: true,
      label: '$label: $nilai. Tidak dapat diubah.',
      child: ExcludeSemantics(
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(ikon),
            suffixIcon: Icon(
              Icons.lock_outline,
              size: 18,
              color: tema.colorScheme.onSurfaceVariant,
            ),
            fillColor: tema.colorScheme.surfaceContainerLow,
          ),
          child: Text(
            nilai,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodyLarge,
          ),
        ),
      ),
    );
  }
}

/// Catatan informasi kecil (ikon + teks).
class _Catatan extends StatelessWidget {
  final String teks;

  const _Catatan({required this.teks});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 16, color: tema.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s2),
        Expanded(child: Text(teks, style: tema.textTheme.bodySmall)),
      ],
    );
  }
}

/// Grid form: 2 kolom bila lebar >= 640, selain itu 1 kolom.
/// Selalu mengisi 100% lebar kartu.
class _GridForm extends StatelessWidget {
  final List<_Sel> sel;

  const _GridForm({required this.sel});

  @override
  Widget build(BuildContext context) {
    const double jarak = AppSpacing.s4;

    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= 640 ? 2 : 1;
        final double lebarSatu = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: jarak,
          children: [
            for (final _Sel s in sel)
              SizedBox(
                width: s.penuh ? c.maxWidth : lebarSatu,
                child: s.isi,
              ),
          ],
        );
      },
    );
  }
}

class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final bool sibuk;
  final bool adaPerubahan;
  final VoidCallback saatBatal;
  final VoidCallback saatKembalikan;
  final VoidCallback saatSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.sibuk,
    required this.adaPerubahan,
    required this.saatBatal,
    required this.saatKembalikan,
    required this.saatSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    final Widget batal = OutlinedButton(
      onPressed: sibuk ? null : saatBatal,
      child: const Text('Batal'),
    );

    // Hanya muncul bila ada yang bisa dikembalikan.
    final Widget kembalikan = TextButton.icon(
      onPressed: sibuk ? null : saatKembalikan,
      icon: const Icon(Icons.restore),
      label: const Text('Kembalikan Data Awal'),
    );

    // Saat menyimpan: tombol dikunci + spinner agar tidak terkirim dua kali.
    final Widget simpan = FilledButton.icon(
      onPressed: sibuk ? null : saatSimpan,
      icon: menyimpan
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: skema.onPrimary,
              ),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // Layar sempit: bertumpuk, Simpan di atas, selebar penuh.
        if (c.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              simpan,
              const SizedBox(height: AppSpacing.s2),
              batal,
              if (adaPerubahan) ...[
                const SizedBox(height: AppSpacing.s1),
                kembalikan,
              ],
            ],
          );
        }
        return Row(
          children: [
            if (adaPerubahan) kembalikan,
            const Spacer(),
            batal,
            const SizedBox(width: AppSpacing.s3),
            simpan,
          ],
        );
      },
    );
  }
}

/// State gagal memuat / data tidak ditemukan.
class _KeadaanGagal extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final VoidCallback? saatCobaLagi; // null = tombol Coba Lagi disembunyikan
  final VoidCallback saatKembali;

  const _KeadaanGagal({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.saatCobaLagi,
    required this.saatKembali,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.error;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s10,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Semantics(
        liveRegion: true,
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
                    color: warna.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 32, color: warna),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  judul,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  pesan,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.s5),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.s3,
                  runSpacing: AppSpacing.s2,
                  children: [
                    if (saatCobaLagi != null)
                      FilledButton.icon(
                        onPressed: saatCobaLagi,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    OutlinedButton.icon(
                      onPressed: saatKembali,
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Kembali ke Daftar'),
                    ),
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

/// Skeleton loader berbentuk kartu form (menyesuaikan grid 2 kolom / 1 kolom).
class _KerangkaForm extends StatefulWidget {
  const _KerangkaForm();

  @override
  State<_KerangkaForm> createState() => _KerangkaFormState();
}

class _KerangkaFormState extends State<_KerangkaForm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _kedip =
      Tween<double>(begin: 0.4, end: 1).animate(_kontrol);

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, double tinggi = 12}) {
    return Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
      ),
    );
  }

  Widget _kolom() => _batang(tinggi: 48);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      label: 'Memuat data alergi',
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.all(
            context.isMobile ? AppSpacing.s4 : AppSpacing.s6,
          ),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: FadeTransition(
            opacity: _kedip,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _batang(lebar: 140, tinggi: 18),
                const SizedBox(height: AppSpacing.s4),
                _GridForm(
                  sel: [
                    _Sel(_kolom()),
                    _Sel(_kolom()),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                _batang(lebar: 140, tinggi: 18),
                const SizedBox(height: AppSpacing.s4),
                _batang(tinggi: 104),
              ],
            ),
          ),
        ),
      ),
    );
  }
}