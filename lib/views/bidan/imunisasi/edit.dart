import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/imunisasi_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman Ubah Pemberian Imunisasi (peran Bidan).
///
/// Route : AppRoutes.bidanImunisasiEdit
///         -> /bidan/imunisasi/edit?pemeriksaan_id=&jenis_imunisasi_id=
/// Dipakai oleh app_router.dart:
///   BidanImunisasiEdit(pemeriksaanId: ..., jenisImunisasiId: ...)
///
/// Aturan:
///  - (pemeriksaan_id, jenis_imunisasi_id) adalah kunci gabungan, jadi
///    DIKUNCI dan hanya ditampilkan. Yang bisa diubah: dosis_ke dan harga.
///    (Salah memilih jenis/pemeriksaan -> hapus data lalu tambah baru.)
///  - Tombol Simpan aktif hanya jika ada perubahan.
///
/// Kontrak dari BidanImunisasiViewModel yang dipakai halaman ini:
///   detail                                   : PemberianImunisasiModel?
///   muatDetail({required String pemeriksaanId,
///               required String jenisImunisasiId})   : Future<void>
///   ubah(String pemeriksaanId, String jenisImunisasiId,
///        Map<String, dynamic> data)                  : Future<bool>
///   + dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError,
///     pesanError, error, kesalahanUntuk('kolom'), bersihkanError()
///
/// Data yang dikirim ke API (PUT /bidan/imunisasi/detail): dosis_ke, harga
/// Field model yang dibaca: pemeriksaanId, jenisImunisasiId, namaPasien,
///   namaImunisasi, dosisKe, harga
class BidanImunisasiEdit extends StatelessWidget {
  final String pemeriksaanId;
  final String jenisImunisasiId;

  const BidanImunisasiEdit({
    super.key,
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BidanImunisasiViewModel>(
      create: (_) => BidanImunisasiViewModel(),
      child: _FormUbah(
        pemeriksaanId: pemeriksaanId,
        jenisImunisasiId: jenisImunisasiId,
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// 150000 -> "Rp 150.000"
String _rupiah(num nilai) {
  final int bulat = nilai.round();
  final String angka = bulat.abs().toString();

  String hasil = '';
  int hitung = 0;
  for (int i = angka.length - 1; i >= 0; i--) {
    hasil = angka[i] + hasil;
    hitung++;
    if (hitung % 3 == 0 && i != 0) {
      hasil = '.$hasil';
    }
  }
  return 'Rp ${bulat < 0 ? '-' : ''}$hasil';
}

// =============================================================================
// FORM
// =============================================================================
class _FormUbah extends StatefulWidget {
  final String pemeriksaanId;
  final String jenisImunisasiId;

  const _FormUbah({
    required this.pemeriksaanId,
    required this.jenisImunisasiId,
  });

  @override
  State<_FormUbah> createState() => _FormUbahState();
}

class _FormUbahState extends State<_FormUbah> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();
  final GlobalKey _kunciBanner = GlobalKey();

  final TextEditingController _kontrolDosis = TextEditingController();
  final TextEditingController _kontrolHarga = TextEditingController();

  /// Nilai awal dari server, pembanding untuk mendeteksi perubahan.
  String _dosisAwal = '';
  String _hargaAwal = '';

  /// true setelah detail berhasil dimuat dan form terisi.
  bool _terisi = false;

  /// true jika id di URL kosong (halaman dibuka tanpa query yang lengkap).
  bool _parameterSalah = false;

  bool get _adaPerubahan {
    return _kontrolDosis.text.trim() != _dosisAwal ||
        _kontrolHarga.text.trim() != _hargaAwal;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _muat();
      }
    });
  }

  @override
  void dispose() {
    _kontrolDosis.dispose();
    _kontrolHarga.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    if (widget.pemeriksaanId.isEmpty || widget.jenisImunisasiId.isEmpty) {
      setState(() => _parameterSalah = true);
      return;
    }

    final vm = context.read<BidanImunisasiViewModel>();
    await vm.muatDetail(
      pemeriksaanId: widget.pemeriksaanId,
      jenisImunisasiId: widget.jenisImunisasiId,
    );
    if (!mounted) {
      return;
    }

    final data = vm.detail;
    if (data != null) {
      _dosisAwal = data.dosisKe.toString();
      _hargaAwal = data.harga.round().toString();
      _kontrolDosis.text = _dosisAwal;
      _kontrolHarga.text = _hargaAwal;
      setState(() => _terisi = true);
    }
  }

  /// Menghapus error server lama saat pengguna mengetik ulang.
  void _saatBerubah() {
    context.read<BidanImunisasiViewModel>().bersihkanError();
    setState(() {}); // memperbarui status tombol Simpan & pratinjau rupiah
  }

  /// Kembali ke halaman detail data yang sedang diubah.
  void _kembali() {
    context.go(AppRoutes.toBidanImunisasiShow(
      widget.pemeriksaanId,
      widget.jenisImunisasiId,
    ));
  }

  void _kembaliKeDaftar() {
    context.go(AppRoutes.toBidanImunisasi());
  }

  Future<void> _batal() async {
    if (!_adaPerubahan) {
      _kembali();
      return;
    }
    final bool yakin = await Notifier.konfirmasi(
      context,
      judul: 'Buang perubahan?',
      pesan: 'Perubahan yang belum disimpan akan hilang.',
      teksYa: 'Buang',
      teksTidak: 'Lanjut Mengubah',
      warnaYa: AppColors.danger,
    );
    if (yakin && mounted) {
      _kembali();
    }
  }

  void _kembalikanNilaiAwal() {
    context.read<BidanImunisasiViewModel>().bersihkanError();
    setState(() {
      _kontrolDosis.text = _dosisAwal;
      _kontrolHarga.text = _hargaAwal;
    });
    _kunciForm.currentState?.reset();
  }

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();

    final bool valid = _kunciForm.currentState?.validate() ?? false;
    if (!valid) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final vm = context.read<BidanImunisasiViewModel>();
    final bool berhasil = await vm.ubah(
      widget.pemeriksaanId,
      widget.jenisImunisasiId,
      {
        'dosis_ke': int.parse(_kontrolDosis.text.trim()),
        'harga': int.parse(_kontrolHarga.text.trim()),
      },
    );
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data imunisasi berhasil diperbarui.');
      _kembali();
      return;
    }

    // Gagal: gulir ke banner error supaya pasti terlihat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? c = _kunciBanner.currentContext;
      if (c != null) {
        Scrollable.ensureVisible(
          c,
          duration: const Duration(milliseconds: 250),
          alignment: 0.1,
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  String? _cekDosis(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Dosis ke- wajib diisi.';
    }
    final int? angka = int.tryParse(teks);
    if (angka == null || angka < 1) {
      return 'Dosis minimal 1.';
    }
    if (angka > 255) {
      return 'Dosis maksimal 255.';
    }
    return null;
  }

  String? _cekHarga(String? nilai) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return 'Harga wajib diisi (isi 0 jika gratis).';
    }
    if (int.tryParse(teks) == null) {
      return 'Harga harus berupa angka.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanImunisasiViewModel>();
    final tema = Theme.of(context);

    final bool menyimpan = vm.sedangMenyimpan;

    // ---- Tentukan isi kartu sesuai keadaan
    Widget isi;
    if (_parameterSalah) {
      isi = _KeadaanKosong(
        ikon: Icons.link_off,
        judul: 'Alamat halaman tidak lengkap',
        pesan: 'Data yang akan diubah tidak diketahui. Buka lewat daftar imunisasi.',
        teksTombol: 'Ke Daftar Imunisasi',
        onTombol: _kembaliKeDaftar,
      );
    } else if (!_terisi && vm.sedangMemuat) {
      isi = const _SkeletonForm();
    } else if (!_terisi && vm.adaError) {
      final bool tidakAda = vm.error?.tidakDitemukan ?? false;
      isi = _KeadaanKosong(
        ikon: tidakAda ? Icons.search_off : Icons.cloud_off_outlined,
        judul: tidakAda ? 'Data tidak ditemukan' : 'Data gagal dimuat',
        pesan: vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.',
        teksTombol: tidakAda ? 'Ke Daftar Imunisasi' : 'Coba Lagi',
        onTombol: tidakAda ? _kembaliKeDaftar : _muat,
      );
    } else if (!_terisi) {
      // Frame pertama sebelum pemuatan dimulai.
      isi = const _SkeletonForm();
    } else {
      isi = _isiForm(vm, menyimpan);
    }

    return PopScope(
      canPop: !(_terisi && _adaPerubahan),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _batal();
        }
      },
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: AppContainer(
          child: SizedBox(
            width: double.infinity, // full width (CRUD_DESIGN bagian 1)
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(onKembali: menyimpan ? null : _batal),
                const SizedBox(height: AppSpacing.s6),
                Container(
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surface,
                    borderRadius: AppRadius.xlAll,
                    border: Border.all(color: tema.colorScheme.outlineVariant),
                    boxShadow: AppShadows.sm,
                  ),
                  child: isi,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Isi form setelah data berhasil dimuat.
  Widget _isiForm(BidanImunisasiViewModel vm, bool menyimpan) {
    final data = vm.detail!;

    // ---- Bagian 1: data terkunci
    final Widget bagianTerkunci = _Bagian(
      judul: 'Data Imunisasi',
      keterangan:
          'Bagian ini tidak dapat diubah. Jika salah memilih jenis imunisasi atau '
          'pemeriksaan, hapus data ini lalu tambahkan yang baru.',
      anak: _Grid3(
        a: _KolomBaca(
          label: 'Pasien',
          nilai: data.namaPasien,
          ikon: Icons.person_outline,
        ),
        b: _KolomBaca(
          label: 'Pemeriksaan',
          nilai: '#${data.pemeriksaanId}',
          ikon: Icons.monitor_heart_outlined,
        ),
        c: _KolomBaca(
          label: 'Jenis Imunisasi',
          nilai: data.namaImunisasi,
          ikon: Icons.vaccines_outlined,
        ),
      ),
    );

    // ---- Bagian 2: yang boleh diubah
    final Widget kolomDosis = TextFormField(
      controller: _kontrolDosis,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: _cekDosis,
      onChanged: (_) => _saatBerubah(),
      decoration: InputDecoration(
        labelText: 'Dosis Ke- *',
        prefixIcon: const Icon(Icons.numbers),
        helperText: _kontrolDosis.text.trim() == _dosisAwal
            ? 'Contoh: 1 untuk dosis pertama.'
            : 'Sebelumnya: dosis ke-$_dosisAwal',
        errorText: vm.kesalahanUntuk('dosis_ke'),
      ),
    );

    String bantuHarga = 'Dapat diubah bila harga berbeda dari semula.';
    final int? hargaKetik = int.tryParse(_kontrolHarga.text.trim());
    if (hargaKetik != null) {
      bantuHarga = _rupiah(hargaKetik);
      if (_kontrolHarga.text.trim() != _hargaAwal) {
        bantuHarga =
            '$bantuHarga  •  Sebelumnya ${_rupiah(int.tryParse(_hargaAwal) ?? 0)}';
      }
    }

    final Widget kolomHarga = TextFormField(
      controller: _kontrolHarga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: _cekHarga,
      onFieldSubmitted: (_) {
        if (_adaPerubahan) {
          _simpan();
        }
      },
      onChanged: (_) => _saatBerubah(),
      decoration: InputDecoration(
        labelText: 'Harga *',
        prefixIcon: const Icon(Icons.payments_outlined),
        prefixText: 'Rp ',
        helperText: bantuHarga,
        errorText: vm.kesalahanUntuk('harga'),
      ),
    );

    final Widget bagianUbah = _Bagian(
      judul: 'Yang Dapat Diubah',
      keterangan: 'Perbarui urutan dosis dan harga yang dibebankan.',
      anak: _Grid2(kiri: kolomDosis, kanan: kolomHarga),
    );

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s6),
      child: Form(
        key: _kunciForm,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (vm.adaError)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                child: _BannerError(
                  key: _kunciBanner,
                  pesan: vm.pesanError ?? 'Terjadi kesalahan.',
                ),
              ),
            bagianTerkunci,
            const SizedBox(height: AppSpacing.s6),
            const Divider(),
            const SizedBox(height: AppSpacing.s6),
            bagianUbah,
            const SizedBox(height: AppSpacing.s6),
            const Divider(),
            const SizedBox(height: AppSpacing.s4),
            _TombolForm(
              menyimpan: menyimpan,
              adaPerubahan: _adaPerubahan,
              onBatal: _batal,
              onKembalikan: _kembalikanNilaiAwal,
              onSimpan: _simpan,
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// KOMPONEN
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback? onKembali;

  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke detail imunisasi',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Ubah Imunisasi', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Perbarui dosis atau harga pemberian imunisasi. '
                'Tanda * berarti wajib diisi.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bagian extends StatelessWidget {
  final String judul;
  final String keterangan;
  final Widget anak;

  const _Bagian({
    required this.judul,
    required this.keterangan,
    required this.anak,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(judul, style: tema.textTheme.titleMedium),
        ),
        const SizedBox(height: AppSpacing.s1),
        Text(keterangan, style: tema.textTheme.bodySmall),
        const SizedBox(height: AppSpacing.s4),
        anak,
      ],
    );
  }
}

/// Kolom baca-saja (terkunci): ikon gembok menandakan tidak bisa diubah.
class _KolomBaca extends StatelessWidget {
  final String label;
  final String nilai;
  final IconData ikon;

  const _KolomBaca({
    required this.label,
    required this.nilai,
    required this.ikon,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      label: '$label: $nilai, tidak dapat diubah',
      excludeSemantics: true,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(ikon),
          suffixIcon: const Icon(Icons.lock_outline, size: 18),
          filled: true,
          fillColor: tema.colorScheme.surfaceContainerLow,
        ),
        child: Text(
          nilai,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tema.textTheme.bodyLarge,
        ),
      ),
    );
  }
}

/// 3 kolom di layar >= 720 px, menumpuk di layar sempit.
class _Grid3 extends StatelessWidget {
  final Widget a;
  final Widget b;
  final Widget c;

  const _Grid3({required this.a, required this.b, required this.c});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: b),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: c),
            ],
          );
        }
        return Column(
          children: [
            a,
            const SizedBox(height: AppSpacing.s4),
            b,
            const SizedBox(height: AppSpacing.s4),
            c,
          ],
        );
      },
    );
  }
}

/// 2 kolom sama lebar di layar >= 600 px, menumpuk di layar sempit.
class _Grid2 extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;

  const _Grid2({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kiri),
              const SizedBox(width: AppSpacing.s4),
              Expanded(child: kanan),
            ],
          );
        }
        return Column(
          children: [
            kiri,
            const SizedBox(height: AppSpacing.s4),
            kanan,
          ],
        );
      },
    );
  }
}

class _BannerError extends StatelessWidget {
  final String pesan;

  const _BannerError({super.key, required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2), // red-100
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: const Color(0xFFFCA5A5)), // red-300
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Color(0xFF991B1B)),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Text(
                pesan,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: const Color(0xFF991B1B)), // red-800
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tombol: Batal, Kembalikan, Simpan.
/// Simpan hanya aktif bila ada perubahan; petunjuk teks menjelaskan alasannya.
class _TombolForm extends StatelessWidget {
  final bool menyimpan;
  final bool adaPerubahan;
  final VoidCallback onBatal;
  final VoidCallback onKembalikan;
  final VoidCallback onSimpan;

  const _TombolForm({
    required this.menyimpan,
    required this.adaPerubahan,
    required this.onBatal,
    required this.onKembalikan,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget tombolBatal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    final Widget tombolKembalikan = TextButton.icon(
      onPressed: (menyimpan || !adaPerubahan) ? null : onKembalikan,
      icon: const Icon(Icons.restart_alt),
      label: const Text('Kembalikan'),
    );

    final Widget tombolSimpan = FilledButton.icon(
      onPressed: (menyimpan || !adaPerubahan) ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    final Widget petunjuk = Text(
      adaPerubahan ? 'Ada perubahan yang belum disimpan.' : 'Belum ada perubahan.',
      style: tema.textTheme.bodySmall,
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          petunjuk,
          const SizedBox(height: AppSpacing.s3),
          tombolSimpan,
          const SizedBox(height: AppSpacing.s2),
          tombolBatal,
          tombolKembalikan,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: petunjuk),
        tombolKembalikan,
        const SizedBox(width: AppSpacing.s3),
        tombolBatal,
        const SizedBox(width: AppSpacing.s3),
        tombolSimpan,
      ],
    );
  }
}

/// Keadaan kosong / error di tengah kartu full-width.
class _KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String teksTombol;
  final VoidCallback onTombol;

  const _KeadaanKosong({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.teksTombol,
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              foregroundColor: tema.colorScheme.onPrimaryContainer,
              child: Icon(ikon, size: 32),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(pesan, style: tema.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s4),
            FilledButton(onPressed: onTombol, child: Text(teksTombol)),
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader: bentuknya meniru form (3 kolom terkunci + 2 kolom isian).
class _SkeletonForm extends StatefulWidget {
  const _SkeletonForm();

  @override
  State<_SkeletonForm> createState() => _SkeletonFormState();
}

class _SkeletonFormState extends State<_SkeletonForm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _kontrol;

  @override
  void initState() {
    super.initState();
    _kontrol = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Widget _batang({double? lebar, double tinggi = 48}) {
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
      label: 'Memuat data',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.4, end: 1).animate(_kontrol),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _batang(lebar: 160, tinggi: 18),
              const SizedBox(height: AppSpacing.s4),
              Row(
                children: [
                  Expanded(child: _batang()),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: _batang()),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: _batang()),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              _batang(lebar: 160, tinggi: 18),
              const SizedBox(height: AppSpacing.s4),
              Row(
                children: [
                  Expanded(child: _batang()),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: _batang()),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Align(
                alignment: Alignment.centerRight,
                child: _batang(lebar: 180, tinggi: 44),
              ),
            ],
          ),
        ),
      ),
    );
  }
}