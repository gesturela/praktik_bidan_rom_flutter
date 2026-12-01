import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/resep_obat_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/referensi_view_model.dart';
import '../../../view_models/bidan/resep_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK YANG DIANGGAP ADA (sesuaikan nama jika di proyek berbeda)
// =============================================================================
//
// BidanResepViewModel extends BaseViewModel   (view_models/bidan/resep_view_model.dart)
//   ResepObatModel? detail
//   Future<bool> muatDetail(String pemeriksaanId, String obatId)
//        -> GET /bidan/resep/detail?pemeriksaan_id=&obat_id=
//           (hasilnya disimpan di `detail`)
//   Future<bool> ubah(String pemeriksaanId, String obatId, Map<String, dynamic> data)
//        -> PUT /bidan/resep/detail?pemeriksaan_id=&obat_id=
//           body: dosis, jumlah, harga_satuan
//
// ResepObatModel (kolom tabel resep_obat)
//   int id, pemeriksaanId, obatId
//   String dosis
//   int jumlah
//   double hargaSatuan
//   String? namaObat
//
// Key gabungan (pemeriksaan_id, obat_id) TIDAK boleh diubah, jadi keduanya
// ditampilkan read-only. Jika salah obat: hapus resep lalu tambah ulang.
// Validasi server (422) tampil di bawah kolom lewat vm.kesalahanUntuk('dosis' |
// 'jumlah' | 'harga_satuan').
// =============================================================================

/// Halaman ubah Resep Obat (Bidan).
///
/// Mengikuti CRUD_DESIGN.md: kartu form full-width, grid 2 kolom di layar lebar,
/// tombol Batal / Simpan di kanan bawah kartu, state loading (skeleton),
/// error, dan data tidak ditemukan.
class BidanResepEdit extends StatelessWidget {
  final String pemeriksaanId;
  final String obatId;

  const BidanResepEdit({
    super.key,
    required this.pemeriksaanId,
    required this.obatId,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BidanResepViewModel>(
          create: (_) => BidanResepViewModel(),
        ),
        ChangeNotifierProvider<BidanReferensiViewModel>(
          create: (_) => BidanReferensiViewModel(),
        ),
      ],
      child: _FormUbahResep(pemeriksaanId: pemeriksaanId, obatId: obatId),
    );
  }
}

enum _Tahap { memuat, siap, gagal }

class _FormUbahResep extends StatefulWidget {
  final String pemeriksaanId;
  final String obatId;

  const _FormUbahResep({required this.pemeriksaanId, required this.obatId});

  @override
  State<_FormUbahResep> createState() => _FormUbahResepState();
}

class _FormUbahResepState extends State<_FormUbahResep> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _dosisCtrl = TextEditingController();
  final TextEditingController _jumlahCtrl = TextEditingController();
  final TextEditingController _hargaCtrl = TextEditingController();

  _Tahap _tahap = _Tahap.memuat;
  ResepObatModel? _resep;

  // Nilai awal, dipakai untuk mendeteksi perubahan yang belum disimpan.
  String _dosisAwal = '';
  String _jumlahAwal = '';
  String _hargaAwal = '';

  bool get _parameterValid =>
      int.tryParse(widget.pemeriksaanId) != null &&
      int.tryParse(widget.obatId) != null;

  bool get _adaPerubahan =>
      _tahap == _Tahap.siap &&
      (_dosisCtrl.text.trim() != _dosisAwal ||
          _jumlahCtrl.text.trim() != _jumlahAwal ||
          _hargaCtrl.text.trim() != _hargaAwal);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BidanReferensiViewModel>().muatObat(); // untuk nama obat
      _muat();
    });
  }

  @override
  void dispose() {
    _dosisCtrl.dispose();
    _jumlahCtrl.dispose();
    _hargaCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    if (!mounted) return;

    if (!_parameterValid) {
      setState(() => _tahap = _Tahap.gagal);
      return;
    }

    setState(() => _tahap = _Tahap.memuat);

    final vm = context.read<BidanResepViewModel>();
    final bool berhasil = await vm.muatDetail(widget.pemeriksaanId, widget.obatId);
    if (!mounted) return;

    final ResepObatModel? data = vm.detail;
    if (!berhasil || data == null) {
      setState(() => _tahap = _Tahap.gagal);
      return;
    }

    _resep = data;
    _dosisAwal = data.dosis;
    _jumlahAwal = data.jumlah.toString();
    _hargaAwal = data.hargaSatuan.round().toString();

    _dosisCtrl.text = _dosisAwal;
    _jumlahCtrl.text = _jumlahAwal;
    _hargaCtrl.text = _hargaAwal;

    setState(() => _tahap = _Tahap.siap);
  }

  /// Kembali ke daftar tanpa konfirmasi (dipakai setelah simpan berhasil).
  void _keDaftar() {
    context.go(AppRoutes.toBidanResep(pemeriksaanId: widget.pemeriksaanId));
  }

  /// Kembali dengan konfirmasi bila ada perubahan yang belum disimpan.
  Future<void> _batal() async {
    if (_adaPerubahan) {
      final bool buang = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengedit',
        warnaYa: AppColors.danger,
      );
      if (!buang || !mounted) return;
    }
    _keDaftar();
  }

  Future<void> _simpan() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) return;

    if (!_adaPerubahan) {
      Notifier.info(context, 'Belum ada perubahan untuk disimpan.');
      return;
    }

    final vm = context.read<BidanResepViewModel>();

    final bool berhasil = await vm.ubah(widget.pemeriksaanId, widget.obatId, {
      'dosis': _dosisCtrl.text.trim(),
      'jumlah': int.parse(_jumlahCtrl.text.trim()),
      'harga_satuan': double.parse(_hargaCtrl.text.trim()),
    });

    if (!mounted) return;

    if (berhasil) {
      Notifier.sukses(context, 'Resep "${_namaObat(_resep!)}" berhasil diperbarui.');
      _keDaftar();
      return;
    }

    // Kesalahan per kolom sudah tampil di form; toast hanya untuk error umum.
    final error = vm.error;
    if (error == null || error.kesalahanField.isEmpty) {
      Notifier.gagal(context, vm.pesanError ?? 'Resep gagal diperbarui.');
    } else {
      Notifier.peringatan(context, 'Periksa kembali isian yang bertanda merah.');
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  String? _wajibAngka(String? v, String nama, {int minimal = 1}) {
    final String teks = (v ?? '').trim();
    if (teks.isEmpty) return '$nama wajib diisi';
    final int? angka = int.tryParse(teks);
    if (angka == null) return '$nama harus berupa angka';
    if (angka < minimal) return '$nama minimal $minimal';
    return null;
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BidanResepViewModel>();
    context.watch<BidanReferensiViewModel>(); // rebuild saat nama obat selesai dimuat
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;

    // Rebuild saat teks berubah agar penjaga "belum disimpan" selalu akurat.
    return ListenableBuilder(
      listenable: Listenable.merge([_dosisCtrl, _jumlahCtrl, _hargaCtrl]),
      builder: (context, _) {
        return PopScope(
          canPop: !_adaPerubahan && !menyimpan,
          onPopInvokedWithResult: (sudahKeluar, _) {
            if (sudahKeluar || menyimpan) return;
            _batal();
          },
          child: SingleChildScrollView(
            child: AppContainer(
              child: SizedBox(
                width: double.infinity, // aturan full-width
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ---- Header
                    TextButton.icon(
                      onPressed: menyimpan ? null : _batal,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Kembali ke daftar resep'),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Semantics(
                      header: true,
                      child: Text('Ubah Resep Obat', style: tema.textTheme.headlineSmall),
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      'Perbarui dosis, jumlah, atau harga satuan obat pada resep ini.',
                      style: tema.textTheme.bodyMedium
                          ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppSpacing.s6),

                    // ---- Kartu form
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.s6),
                      decoration: BoxDecoration(
                        color: tema.colorScheme.surface,
                        borderRadius: AppRadius.xlAll,
                        border: Border.all(color: tema.colorScheme.outlineVariant),
                        boxShadow: AppShadows.sm,
                      ),
                      child: _isiKartu(vm, menyimpan),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Isi kartu bergantung pada tahap: memuat / gagal / siap.
  Widget _isiKartu(BidanResepViewModel vm, bool menyimpan) {
    switch (_tahap) {
      case _Tahap.memuat:
        return const _SkeletonForm();

      case _Tahap.gagal:
        final bool tidakAda = !_parameterValid || (vm.error?.tidakDitemukan ?? false);
        return _StateTengah(
          ikon: tidakAda ? Icons.search_off_outlined : Icons.cloud_off_outlined,
          judul: tidakAda ? 'Resep tidak ditemukan' : 'Data gagal dimuat',
          pesan: !_parameterValid
              ? 'Alamat halaman tidak lengkap. Buka lagi dari daftar resep.'
              : (vm.pesanError ?? 'Terjadi kesalahan saat memuat resep.'),
          aksiLabel: tidakAda ? 'Kembali ke daftar' : 'Coba lagi',
          onAksi: tidakAda ? _keDaftar : _muat,
        );

      case _Tahap.siap:
        final ResepObatModel resep = _resep!;
        return Form(
          key: _kunciForm,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Bagian(
                judul: 'Identitas Resep',
                keterangan: 'Tidak dapat diubah. Jika salah obat, hapus resep lalu tambah ulang.',
              ),
              _GridKolom(
                anak: [
                  _bidangBaca(
                    label: 'Pemeriksaan',
                    nilai: '#${resep.pemeriksaanId}',
                    ikon: Icons.monitor_heart_outlined,
                  ),
                  _bidangBaca(
                    label: 'Obat',
                    nilai: _namaObat(resep),
                    ikon: Icons.medication_outlined,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),
              const _Bagian(judul: 'Detail Resep'),
              _GridKolom(
                anak: [
                  _bidangDosis(vm),
                  _bidangJumlah(vm),
                  _bidangHarga(vm),
                  _RingkasanSubtotal(
                    jumlah: _jumlahCtrl,
                    harga: _hargaCtrl,
                    sebelumnya: resep.jumlah * resep.hargaSatuan.round(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),
              const Divider(),
              const SizedBox(height: AppSpacing.s4),
              _BarisTombol(
                menyimpan: menyimpan,
                adaPerubahan: _adaPerubahan,
                onBatal: _batal,
                onSimpan: _simpan,
              ),
            ],
          ),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // BIDANG FORM
  // ---------------------------------------------------------------------------

  /// Kolom hanya-baca (key gabungan). Tetap bisa dibaca pembaca layar.
  Widget _bidangBaca({
    required String label,
    required String nilai,
    required IconData ikon,
  }) {
    final tema = Theme.of(context);

    return TextFormField(
      key: ValueKey('baca-$label-$nilai'),
      initialValue: nilai,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: tema.colorScheme.surfaceContainerHighest,
        prefixIcon: Icon(ikon),
        suffixIcon: const Icon(Icons.lock_outline, size: 18),
      ),
    );
  }

  Widget _bidangDosis(BidanResepViewModel vm) {
    return TextFormField(
      controller: _dosisCtrl,
      enabled: !vm.sedangMenyimpan,
      maxLength: 100,
      textInputAction: TextInputAction.next,
      onChanged: (_) => vm.bersihkanError(),
      decoration: InputDecoration(
        labelText: 'Dosis *',
        hintText: 'Contoh: 3 x 1 tablet sesudah makan',
        prefixIcon: const Icon(Icons.schedule_outlined),
        errorText: vm.kesalahanUntuk('dosis'),
      ),
      validator: (v) => (v ?? '').trim().isEmpty ? 'Dosis wajib diisi' : null,
    );
  }

  Widget _bidangJumlah(BidanResepViewModel vm) {
    return TextFormField(
      controller: _jumlahCtrl,
      enabled: !vm.sedangMenyimpan,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.next,
      onChanged: (_) => vm.bersihkanError(),
      decoration: InputDecoration(
        labelText: 'Jumlah *',
        hintText: 'Contoh: 10',
        prefixIcon: const Icon(Icons.numbers),
        errorText: vm.kesalahanUntuk('jumlah'),
      ),
      validator: (v) => _wajibAngka(v, 'Jumlah'),
    );
  }

  Widget _bidangHarga(BidanResepViewModel vm) {
    return TextFormField(
      controller: _hargaCtrl,
      enabled: !vm.sedangMenyimpan,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textInputAction: TextInputAction.done,
      onChanged: (_) => vm.bersihkanError(),
      onFieldSubmitted: (_) => _simpan(),
      decoration: InputDecoration(
        labelText: 'Harga Satuan *',
        prefixText: 'Rp ',
        prefixIcon: const Icon(Icons.payments_outlined),
        errorText: vm.kesalahanUntuk('harga_satuan'),
      ),
      validator: (v) => _wajibAngka(v, 'Harga satuan', minimal: 0),
    );
  }
}

// =============================================================================
// KOMPONEN
// =============================================================================

/// Judul bagian di dalam kartu form (+ keterangan singkat opsional).
class _Bagian extends StatelessWidget {
  final String judul;
  final String? keterangan;

  const _Bagian({required this.judul, this.keterangan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(judul, style: tema.textTheme.titleMedium),
          if (keterangan != null) ...[
            const SizedBox(height: AppSpacing.s1),
            Text(
              keterangan!,
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

/// Grid form: 2 kolom di layar >= md, 1 kolom di layar sempit.
class _GridKolom extends StatelessWidget {
  final List<Widget> anak;

  const _GridKolom({required this.anak});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final int kolom = c.maxWidth >= Breakpoints.md ? 2 : 1;
        const double jarak = AppSpacing.s4;
        final double lebar = (c.maxWidth - jarak * (kolom - 1)) / kolom;

        return Wrap(
          spacing: jarak,
          runSpacing: AppSpacing.s4,
          children: [
            for (final w in anak) SizedBox(width: lebar, child: w),
          ],
        );
      },
    );
  }
}

/// Pratinjau subtotal (jumlah x harga) + pembanding dengan nilai tersimpan.
class _RingkasanSubtotal extends StatelessWidget {
  final TextEditingController jumlah;
  final TextEditingController harga;
  final int sebelumnya;

  const _RingkasanSubtotal({
    required this.jumlah,
    required this.harga,
    required this.sebelumnya,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warnaTeks = tema.colorScheme.onPrimaryContainer;

    return ListenableBuilder(
      listenable: Listenable.merge([jumlah, harga]),
      builder: (context, _) {
        final int j = int.tryParse(jumlah.text) ?? 0;
        final int h = int.tryParse(harga.text) ?? 0;
        final int sekarang = j * h;
        final bool berubah = sekarang != sebelumnya;

        return Semantics(
          liveRegion: true,
          label: berubah
              ? 'Subtotal ${_rupiah(sekarang)}, sebelumnya ${_rupiah(sebelumnya)}'
              : 'Subtotal ${_rupiah(sekarang)}',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.s3),
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Row(
              children: [
                Icon(Icons.calculate_outlined, color: warnaTeks),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Subtotal',
                        style: tema.textTheme.bodySmall?.copyWith(color: warnaTeks),
                      ),
                      Text(
                        _rupiah(sekarang),
                        style: tema.textTheme.titleMedium?.copyWith(
                          color: warnaTeks,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (berubah)
                        Text(
                          'Sebelumnya ${_rupiah(sebelumnya)}',
                          style: tema.textTheme.bodySmall?.copyWith(color: warnaTeks),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Penanda perubahan + tombol Batal / Simpan, rata kanan.
/// Di layar sempit tombol membentang penuh.
class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final bool adaPerubahan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.adaPerubahan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget batal = OutlinedButton(
      onPressed: menyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    final Widget simpan = FilledButton.icon(
      onPressed: menyimpan ? null : onSimpan,
      icon: menyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined, size: 20),
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Perubahan'),
    );

    // Penanda memakai ikon + teks (bukan warna saja) agar jelas bagi semua pengguna.
    final Widget penanda = Semantics(
      liveRegion: true,
      child: adaPerubahan
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_note, size: 18, color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.s1),
                Flexible(
                  child: Text(
                    'Ada perubahan yang belum disimpan',
                    style: tema.textTheme.bodySmall
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (adaPerubahan) ...[
                penanda,
                const SizedBox(height: AppSpacing.s3),
              ],
              simpan,
              const SizedBox(height: AppSpacing.s2),
              batal,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: penanda)),
            batal,
            const SizedBox(width: AppSpacing.s3),
            simpan,
          ],
        );
      },
    );
  }
}

/// Tampilan tengah untuk state error / tidak ditemukan.
class _StateTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final String aksiLabel;
  final VoidCallback onAksi;

  const _StateTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.aksiLabel,
    required this.onAksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.s12,
        horizontal: AppSpacing.s4,
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: tema.colorScheme.primaryContainer,
              foregroundColor: tema.colorScheme.onPrimaryContainer,
              child: Icon(ikon, size: 30),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(judul, style: tema.textTheme.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s1),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.s4),
            OutlinedButton(onPressed: onAksi, child: Text(aksiLabel)),
          ],
        ),
      ),
    );
  }
}

/// Skeleton loader berbentuk form (judul bagian + grid 2 kolom), selebar 100%.
class _SkeletonForm extends StatelessWidget {
  const _SkeletonForm();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget batang({double? lebar, double tinggi = 14}) {
      return Container(
        width: lebar,
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.smAll),
      );
    }

    Widget bidang() => batang(tinggi: 56);

    Widget grid(int jumlah) {
      return _GridKolom(anak: [for (int i = 0; i < jumlah; i++) bidang()]);
    }

    return Semantics(
      label: 'Memuat data resep',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          batang(lebar: 140, tinggi: 18),
          const SizedBox(height: AppSpacing.s4),
          grid(2),
          const SizedBox(height: AppSpacing.s6),
          batang(lebar: 120, tinggi: 18),
          const SizedBox(height: AppSpacing.s4),
          grid(4),
          const SizedBox(height: AppSpacing.s6),
          const Divider(),
          const SizedBox(height: AppSpacing.s4),
          Align(
            alignment: Alignment.centerRight,
            child: batang(lebar: 200, tinggi: 40),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

/// ResepObatModel tidak punya nama obat, jadi dicari dari daftar obat yang
/// dimuat BidanReferensiViewModel. Bila belum ada: "Obat #id".
String _namaObat(ResepObatModel r) {
  return BidanReferensiViewModel.namaObatDari(r.obatId);
}

/// 1500000 -> "Rp 1.500.000"
String _rupiah(int nilai) {
  final String angka = nilai.toString();
  final StringBuffer hasil = StringBuffer();
  for (int i = 0; i < angka.length; i++) {
    final int sisa = angka.length - i;
    hasil.write(angka[i]);
    if (sisa > 1 && sisa % 3 == 1) {
      hasil.write('.');
    }
  }
  return 'Rp $hasil';
}