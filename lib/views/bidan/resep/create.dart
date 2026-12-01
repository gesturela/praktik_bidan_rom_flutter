import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/referensi_view_model.dart';
import '../../../view_models/bidan/resep_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK YANG DIANGGAP ADA (sesuaikan nama jika di proyek berbeda)
// =============================================================================
//
// BidanResepViewModel extends BaseViewModel
//   Future<bool> simpan(Map<String, dynamic> data)
//        -> POST /bidan/resep
//           body: pemeriksaan_id, obat_id, dosis, jumlah, harga_satuan
//
// BidanReferensiViewModel extends BaseViewModel
//   List<ObatModel> obat                 (id, namaObat, hargaJual)
//   Future<bool> muatObat()              -> GET /bidan/referensi/obat
//
// Validasi server (422) ditampilkan di bawah kolom terkait lewat
// vm.kesalahanUntuk('obat_id' | 'dosis' | 'jumlah' | 'harga_satuan' | 'pemeriksaan_id').
// Obat yang sama pada pemeriksaan yang sama (unique key) dilaporkan server
// sebagai 422 pada 'obat_id' atau 409; keduanya ditangani.
// =============================================================================

/// Halaman tambah Resep Obat (Bidan).
///
/// Mengikuti CRUD_DESIGN.md: kartu form full-width, grid 2 kolom di layar lebar,
/// tombol Batal / Simpan di kanan bawah kartu.
class BidanResepCreate extends StatelessWidget {
  /// Dikirim lewat ?pemeriksaan_id= agar langsung terisi. Boleh kosong.
  final String? pemeriksaanId;

  const BidanResepCreate({super.key, this.pemeriksaanId});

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
      child: _FormResep(pemeriksaanId: pemeriksaanId),
    );
  }
}

class _FormResep extends StatefulWidget {
  final String? pemeriksaanId;

  const _FormResep({this.pemeriksaanId});

  @override
  State<_FormResep> createState() => _FormResepState();
}

class _FormResepState extends State<_FormResep> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _pemeriksaanCtrl = TextEditingController();
  final TextEditingController _dosisCtrl = TextEditingController();
  final TextEditingController _jumlahCtrl = TextEditingController();
  final TextEditingController _hargaCtrl = TextEditingController();

  int? _obatId;

  bool get _pemeriksaanTerkunci =>
      widget.pemeriksaanId != null && widget.pemeriksaanId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_pemeriksaanTerkunci) {
      _pemeriksaanCtrl.text = widget.pemeriksaanId!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BidanReferensiViewModel>().muatObat();
    });
  }

  @override
  void dispose() {
    _pemeriksaanCtrl.dispose();
    _dosisCtrl.dispose();
    _jumlahCtrl.dispose();
    _hargaCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() {
    context.go(AppRoutes.toBidanResep(
      pemeriksaanId: _pemeriksaanCtrl.text.trim().isEmpty
          ? null
          : _pemeriksaanCtrl.text.trim(),
    ));
  }

  /// Saat obat dipilih, harga satuan diisi otomatis dari harga jual (masih bisa diubah).
  void _saatObatDipilih(int? id) {
    setState(() => _obatId = id);
    context.read<BidanResepViewModel>().bersihkanError();

    if (id == null) return;
    final obat = context.read<BidanReferensiViewModel>().obat;
    for (final o in obat) {
      if (o.id == id) {
        _hargaCtrl.text = o.hargaJual.round().toString();
        break;
      }
    }
  }

  Future<void> _simpan() async {
    if (!(_kunciForm.currentState?.validate() ?? false)) return;

    final vm = context.read<BidanResepViewModel>();

    final bool berhasil = await vm.simpan({
      'pemeriksaan_id': int.parse(_pemeriksaanCtrl.text.trim()),
      'obat_id': _obatId,
      'dosis': _dosisCtrl.text.trim(),
      'jumlah': int.parse(_jumlahCtrl.text.trim()),
      'harga_satuan': double.parse(_hargaCtrl.text.trim()),
    });

    if (!mounted) return;

    if (berhasil) {
      Notifier.sukses(context, 'Resep obat berhasil ditambahkan.');
      _kembali();
      return;
    }

    // Kesalahan per kolom sudah tampil di form; toast hanya untuk error umum.
    final error = vm.error;
    if (error == null || error.kesalahanField.isEmpty) {
      Notifier.gagal(context, vm.pesanError ?? 'Resep gagal disimpan.');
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
    final ref = context.watch<BidanReferensiViewModel>();
    final tema = Theme.of(context);
    final bool menyimpan = vm.sedangMenyimpan;

    return SingleChildScrollView(
      child: AppContainer(
        child: SizedBox(
          width: double.infinity, // aturan full-width
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---- Header
              TextButton.icon(
                onPressed: menyimpan ? null : _kembali,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Kembali ke daftar resep'),
              ),
              const SizedBox(height: AppSpacing.s2),
              Semantics(
                header: true,
                child: Text('Tambah Resep Obat', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat obat yang diresepkan beserta dosis dan jumlahnya.',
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
                child: Form(
                  key: _kunciForm,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bagian(judul: 'Data Resep'),
                      _GridKolom(
                        anak: [
                          _bidangPemeriksaan(vm),
                          _bidangObat(vm, ref),
                          _bidangDosis(vm),
                          _bidangJumlah(vm),
                          _bidangHarga(vm),
                          _RingkasanSubtotal(
                            jumlah: _jumlahCtrl,
                            harga: _hargaCtrl,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s6),
                      const Divider(),
                      const SizedBox(height: AppSpacing.s4),
                      _BarisTombol(
                        menyimpan: menyimpan,
                        onBatal: _kembali,
                        onSimpan: _simpan,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BIDANG FORM
  // ---------------------------------------------------------------------------

  Widget _bidangPemeriksaan(BidanResepViewModel vm) {
    return TextFormField(
      controller: _pemeriksaanCtrl,
      enabled: !_pemeriksaanTerkunci && !vm.sedangMenyimpan,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (_) => vm.bersihkanError(),
      decoration: InputDecoration(
        labelText: 'ID Pemeriksaan *',
        hintText: 'Contoh: 12',
        helperText: _pemeriksaanTerkunci
            ? 'Terisi otomatis dari pemeriksaan yang dipilih.'
            : 'Nomor pemeriksaan yang akan diberi resep.',
        prefixIcon: const Icon(Icons.monitor_heart_outlined),
        errorText: vm.kesalahanUntuk('pemeriksaan_id'),
      ),
      validator: (v) => _wajibAngka(v, 'ID pemeriksaan'),
    );
  }

  Widget _bidangObat(BidanResepViewModel vm, BidanReferensiViewModel ref) {
    final bool memuat = ref.sedangMemuat && ref.obat.isEmpty;

    // Error memuat daftar obat: beri jalan keluar langsung di dalam form.
    if (ref.adaError && ref.obat.isEmpty) {
      return InputDecorator(
        decoration: InputDecoration(
          labelText: 'Obat *',
          prefixIcon: const Icon(Icons.medication_outlined),
          errorText: ref.pesanError ?? 'Daftar obat gagal dimuat.',
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => ref.muatObat(),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Muat ulang'),
          ),
        ),
      );
    }

    return DropdownButtonFormField<int>(
      // ignore: deprecated_member_use
      value: _obatId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Obat *',
        hintText: memuat ? 'Memuat daftar obat...' : 'Pilih obat',
        prefixIcon: const Icon(Icons.medication_outlined),
        errorText: vm.kesalahanUntuk('obat_id'),
      ),
      items: [
        for (final o in ref.obat)
          DropdownMenuItem<int>(
            value: o.id,
            child: Text(o.namaObat, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (memuat || vm.sedangMenyimpan) ? null : _saatObatDipilih,
      validator: (v) => v == null ? 'Obat wajib dipilih' : null,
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
      validator: (v) =>
          (v ?? '').trim().isEmpty ? 'Dosis wajib diisi' : null,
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
        helperText: 'Terisi otomatis dari harga jual obat, boleh diubah.',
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

/// Judul bagian di dalam kartu form.
class _Bagian extends StatelessWidget {
  final String judul;

  const _Bagian({required this.judul});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s4),
      child: Text(judul, style: Theme.of(context).textTheme.titleMedium),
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

/// Pratinjau subtotal (jumlah x harga), diperbarui saat pengguna mengetik.
class _RingkasanSubtotal extends StatelessWidget {
  final TextEditingController jumlah;
  final TextEditingController harga;

  const _RingkasanSubtotal({required this.jumlah, required this.harga});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([jumlah, harga]),
      builder: (context, _) {
        final int j = int.tryParse(jumlah.text) ?? 0;
        final int h = int.tryParse(harga.text) ?? 0;

        return Semantics(
          liveRegion: true,
          label: 'Subtotal ${_rupiah(j * h)}',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.s3),
            decoration: BoxDecoration(
              color: tema.colorScheme.primaryContainer,
              borderRadius: AppRadius.lgAll,
            ),
            child: Row(
              children: [
                Icon(Icons.calculate_outlined,
                    color: tema.colorScheme.onPrimaryContainer),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Subtotal',
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        _rupiah(j * h),
                        style: tema.textTheme.titleMedium?.copyWith(
                          color: tema.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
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

/// Tombol Batal + Simpan, rata kanan. Di layar sempit membentang penuh.
class _BarisTombol extends StatelessWidget {
  final bool menyimpan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.menyimpan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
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
      label: Text(menyimpan ? 'Menyimpan...' : 'Simpan'),
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < Breakpoints.sm) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              simpan,
              const SizedBox(height: AppSpacing.s2),
              batal,
            ],
          );
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            batal,
            const SizedBox(width: AppSpacing.s3),
            simpan,
          ],
        );
      },
    );
  }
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