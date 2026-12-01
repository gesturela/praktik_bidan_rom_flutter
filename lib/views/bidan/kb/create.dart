import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/metode_kb_model.dart';
import '../../../models/pemeriksaan_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/bidan/kb_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// HALAMAN: TAMBAH PELAYANAN KB (BIDAN)
// =============================================================================
//
// Route : AppRoutes.bidanKbCreate -> /bidan/kb/create?pemeriksaan_id=
//         (pemeriksaan_id boleh kosong; jika ada, kolom Pemeriksaan terkunci)
// Aturan: 1 pemeriksaan = 1 data KB (server membalas 409/422 bila sudah ada).
//
// KONTRAK dengan KbViewModel (view_models/bidan/kb_view_model.dart):
//   List<MetodeKbModel>    daftarMetode        // id, namaMetode, harga
//   List<PemeriksaanModel> daftarPemeriksaan   // pemeriksaan yang BELUM punya KB
//   Future<void> muatReferensi()               // pakai jalankan(): isi dua daftar di atas
//   Future<bool> tambah(Map<String, dynamic> data) // pakai kirim(); true = berhasil
//     data: {'pemeriksaan_id', 'metode_kb_id', 'harga', 'catatan'}
//   (dari BaseViewModel: sedangMemuat, sedangMenyimpan, adaError, pesanError,
//    kesalahanUntuk('kolom'), bersihkanError())
//
// Field model hanya dibaca di _PilihanMetode.dari() dan _PilihanPemeriksaan.dari().

class BidanKbCreate extends StatelessWidget {
  /// Dari query ?pemeriksaan_id= (opsional).
  final String? pemeriksaanId;

  const BidanKbCreate({super.key, this.pemeriksaanId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<KbViewModel>(
      create: (_) => KbViewModel()..muatReferensi(),
      child: _IsiHalaman(pemeriksaanId: pemeriksaanId),
    );
  }
}

// =============================================================================
// ADAPTER MODEL -> PILIHAN DROPDOWN
// =============================================================================

class _PilihanMetode {
  final String id;
  final String nama;
  final double harga;

  const _PilihanMetode(this.id, this.nama, this.harga);

  // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
  factory _PilihanMetode.dari(MetodeKbModel m) {
    return _PilihanMetode(
      '${m.id}',
      '${m.namaMetode}',
      double.tryParse('${m.harga}') ?? 0,
    );
  }
}

class _PilihanPemeriksaan {
  final String id;
  final String label;

  const _PilihanPemeriksaan(this.id, this.label);

  // ---- SESUAIKAN DI SINI bila nama field model berbeda ----
  // Nama pasien datang dari vm.namaPasienDari() karena PemeriksaanModel
  // hanya berisi kolom tabel pemeriksaan.
  factory _PilihanPemeriksaan.dari(PemeriksaanModel m, String? nama) {
    final bool adaNama = nama != null && nama.trim().isNotEmpty;
    return _PilihanPemeriksaan(
      '${m.id}',
      adaNama ? '${nama.trim()} (Pemeriksaan #${m.id})' : 'Pemeriksaan #${m.id}',
    );
  }
}

/// 150000 -> "Rp 150.000"
String _rupiah(double nilai) {
  final String angka = nilai.round().toString();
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

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _IsiHalaman extends StatefulWidget {
  final String? pemeriksaanId;

  const _IsiHalaman({required this.pemeriksaanId});

  @override
  State<_IsiHalaman> createState() => _IsiHalamanState();
}

class _IsiHalamanState extends State<_IsiHalaman> {
  static const int _maksCatatan = 255;

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _harga = TextEditingController();
  final TextEditingController _catatan = TextEditingController();

  String? _pemeriksaanId;
  String? _metodeId;

  /// true setelah pengguna mengetik tarif sendiri -> tarif tidak lagi
  /// ditimpa otomatis saat metode diganti.
  bool _hargaManual = false;

  @override
  void initState() {
    super.initState();
    final String? awal = widget.pemeriksaanId;
    _pemeriksaanId = (awal == null || awal.isEmpty) ? null : awal;
  }

  @override
  void dispose() {
    _harga.dispose();
    _catatan.dispose();
    super.dispose();
  }

  bool get _terkunci => widget.pemeriksaanId != null && widget.pemeriksaanId!.isNotEmpty;

  /// Sudah ada isian yang akan hilang bila halaman ditinggalkan?
  bool get _kotor {
    final bool pemeriksaanDiubah = !_terkunci && _pemeriksaanId != null;
    return pemeriksaanDiubah ||
        _metodeId != null ||
        _hargaManual ||
        _catatan.text.trim().isNotEmpty;
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _saatMetodeDipilih(String? id, List<_PilihanMetode> daftar) {
    context.read<KbViewModel>().bersihkanError();
    setState(() {
      _metodeId = id;
      if (!_hargaManual && id != null) {
        for (final _PilihanMetode m in daftar) {
          if (m.id == id) {
            _harga.text = m.harga.round().toString();
          }
        }
      }
    });
  }

  Future<void> _kembali() async {
    if (_kotor) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Batalkan pengisian?',
        pesan: 'Data yang sudah diisi belum disimpan dan akan hilang.',
        teksYa: 'Ya, Batalkan',
        teksTidak: 'Lanjut Mengisi',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    context.go(AppRoutes.bidanKb);
  }

  Future<void> _simpan() async {
    final KbViewModel vm = context.read<KbViewModel>();
    FocusScope.of(context).unfocus();

    if (!(_form.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final bool berhasil = await vm.tambah({
      'pemeriksaan_id': _pemeriksaanId,
      'metode_kb_id': _metodeId,
      'harga': int.parse(_harga.text.trim()),
      'catatan': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });

    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Pelayanan KB berhasil ditambahkan.');
      context.go(AppRoutes.bidanKb);
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Data gagal disimpan.');
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final KbViewModel vm = context.watch<KbViewModel>();

    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(onKembali: _kembali),
            const SizedBox(height: AppSpacing.s6),
            _buatKonten(vm),
          ],
        ),
      ),
    );
  }

  Widget _buatKonten(KbViewModel vm) {
    // Memuat referensi (metode & pemeriksaan) pertama kali.
    if (vm.sedangMemuat && vm.daftarMetode.isEmpty) {
      return const _KartuForm(child: _KerangkaForm());
    }

    // Gagal memuat referensi -> form tidak berguna tanpa daftar metode.
    if (vm.adaError && vm.daftarMetode.isEmpty && !vm.sedangMenyimpan) {
      return _KartuForm(
        child: _StateGagal(
          pesan: vm.pesanError ?? 'Daftar metode KB tidak dapat dimuat.',
          onUlangi: () => vm.muatReferensi(),
        ),
      );
    }

    final List<_PilihanMetode> metode = [
      for (final MetodeKbModel m in vm.daftarMetode) _PilihanMetode.dari(m),
    ];
    final List<_PilihanPemeriksaan> pemeriksaan = [
      for (final PemeriksaanModel m in vm.daftarPemeriksaan) _PilihanPemeriksaan.dari(m, vm.namaPasienDari('${m.id}')),
    ];

    final bool menyimpan = vm.sedangMenyimpan;

    return _KartuForm(
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _BannerInfo(
              pesan: 'Satu pemeriksaan hanya dapat memiliki satu data pelayanan KB. '
                  'Tanda * berarti wajib diisi.',
            ),
            const SizedBox(height: AppSpacing.s6),

            const _JudulSeksi('Data Pelayanan'),
            const SizedBox(height: AppSpacing.s4),

            // ---- Baris 1: Pemeriksaan | Metode KB
            _DuaKolom(
              kiri: _buatPemeriksaan(vm, pemeriksaan, menyimpan),
              kanan: _buatMetode(vm, metode, menyimpan),
            ),
            const SizedBox(height: AppSpacing.s4),

            // ---- Baris 2: Tarif | Catatan
            _DuaKolom(
              kiri: _buatTarif(vm, menyimpan),
              kanan: _buatCatatan(vm, menyimpan),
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
    );
  }

  // ---- Pemeriksaan
  Widget _buatPemeriksaan(
    KbViewModel vm,
    List<_PilihanPemeriksaan> pilihan,
    bool menyimpan,
  ) {
    // Datang dari halaman pemeriksaan: nilai dikunci, hanya ditampilkan.
    if (_terkunci) {
      String teks = 'Pemeriksaan #${widget.pemeriksaanId}';
      for (final _PilihanPemeriksaan p in pilihan) {
        if (p.id == widget.pemeriksaanId) {
          teks = p.label;
        }
      }
      return TextFormField(
        key: ValueKey('terkunci-$teks'),
        initialValue: teks,
        enabled: false,
        decoration: InputDecoration(
          labelText: 'Pemeriksaan *',
          prefixIcon: const Icon(Icons.lock_outline),
          helperText: 'Terisi otomatis dari pemeriksaan yang dipilih.',
          errorText: vm.kesalahanUntuk('pemeriksaan_id'),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      // ignore: deprecated_member_use
      value: _pemeriksaanId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Pemeriksaan *',
        hintText: 'Pilih pemeriksaan',
        prefixIcon: const Icon(Icons.monitor_heart_outlined),
        helperText: pilihan.isEmpty
            ? 'Belum ada pemeriksaan yang tersedia untuk ditambah KB.'
            : 'Hanya pemeriksaan yang belum memiliki data KB.',
        errorText: vm.kesalahanUntuk('pemeriksaan_id'),
      ),
      items: [
        for (final _PilihanPemeriksaan p in pilihan)
          DropdownMenuItem<String>(
            value: p.id,
            child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: menyimpan
          ? null
          : (v) {
              vm.bersihkanError();
              setState(() => _pemeriksaanId = v);
            },
      validator: (v) => v == null ? 'Pemeriksaan wajib dipilih.' : null,
    );
  }

  // ---- Metode KB
  Widget _buatMetode(KbViewModel vm, List<_PilihanMetode> pilihan, bool menyimpan) {
    return DropdownButtonFormField<String>(
      // ignore: deprecated_member_use
      value: _metodeId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Metode KB *',
        hintText: 'Pilih metode',
        prefixIcon: const Icon(Icons.family_restroom_outlined),
        helperText: pilihan.isEmpty
            ? 'Belum ada metode KB. Hubungi admin untuk menambahkannya.'
            : 'Tarif akan terisi otomatis sesuai metode.',
        errorText: vm.kesalahanUntuk('metode_kb_id'),
      ),
      items: [
        for (final _PilihanMetode m in pilihan)
          DropdownMenuItem<String>(
            value: m.id,
            child: Text(
              '${m.nama} - ${_rupiah(m.harga)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: menyimpan ? null : (v) => _saatMetodeDipilih(v, pilihan),
      validator: (v) => v == null ? 'Metode KB wajib dipilih.' : null,
    );
  }

  // ---- Tarif
  Widget _buatTarif(KbViewModel vm, bool menyimpan) {
    return TextFormField(
      controller: _harga,
      enabled: !menyimpan,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      decoration: InputDecoration(
        labelText: 'Tarif *',
        hintText: '0',
        prefixText: 'Rp ',
        prefixIcon: const Icon(Icons.payments_outlined),
        helperText: 'Boleh diubah bila tarif berbeda dari tarif metode.',
        errorText: vm.kesalahanUntuk('harga'),
      ),
      onChanged: (_) {
        _hargaManual = true;
        vm.bersihkanError();
      },
      validator: (v) {
        final String teks = (v ?? '').trim();
        if (teks.isEmpty) {
          return 'Tarif wajib diisi (isi 0 bila gratis).';
        }
        if (int.tryParse(teks) == null) {
          return 'Tarif harus berupa angka.';
        }
        return null;
      },
    );
  }

  // ---- Catatan
  Widget _buatCatatan(KbViewModel vm, bool menyimpan) {
    return TextFormField(
      controller: _catatan,
      enabled: !menyimpan,
      minLines: 3,
      maxLines: 3,
      maxLength: _maksCatatan,
      textInputAction: TextInputAction.newline,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: 'Catatan (opsional)',
        hintText: 'Contoh: kontrol ulang 1 bulan lagi',
        alignLabelWithHint: true,
        errorText: vm.kesalahanUntuk('catatan'),
      ),
      onChanged: (_) {
        setState(() {}); // memperbarui status "kotor"
        vm.bersihkanError();
      },
    );
  }
}

// =============================================================================
// KOMPONEN TAMPILAN
// =============================================================================

class _Header extends StatelessWidget {
  final VoidCallback onKembali;

  const _Header({required this.onKembali});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.outlined(
          tooltip: 'Kembali ke daftar KB',
          icon: const Icon(Icons.arrow_back),
          onPressed: onKembali,
        ),
        const SizedBox(width: AppSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pelayanan KB / Tambah', style: tema.textTheme.bodySmall),
              Semantics(
                header: true,
                child: Text('Tambah Pelayanan KB',
                    style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Catat metode keluarga berencana yang diberikan pada pemeriksaan pasien.',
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

/// Kartu form full-width (sesuai CRUD_DESIGN.md).
class _KartuForm extends StatelessWidget {
  final Widget child;

  const _KartuForm({required this.child});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: child,
    );
  }
}

class _JudulSeksi extends StatelessWidget {
  final String teks;

  const _JudulSeksi(this.teks);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(teks, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _BannerInfo extends StatelessWidget {
  final String pesan;

  const _BannerInfo({required this.pesan});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: AppColors.info.withValues(alpha: 0.1),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: AppColors.info, size: 20),
          const SizedBox(width: AppSpacing.s3),
          Expanded(child: Text(pesan, style: tema.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Dua kolom sejajar di layar lebar, bertumpuk di layar sempit.
/// Selalu mengisi 100% lebar kartu.
class _DuaKolom extends StatelessWidget {
  final Widget kiri;
  final Widget kanan;

  const _DuaKolom({required this.kiri, required this.kanan});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, ukuran) {
        if (ukuran.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [kiri, const SizedBox(height: AppSpacing.s4), kanan],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: kiri),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kanan),
          ],
        );
      },
    );
  }
}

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

    // Layar sempit: tombol utama di atas, selebar layar.
    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [simpan, const SizedBox(height: AppSpacing.s3), batal],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [batal, const SizedBox(width: AppSpacing.s3), simpan],
    );
  }
}

class _StateGagal extends StatelessWidget {
  final String pesan;
  final VoidCallback onUlangi;

  const _StateGagal({required this.pesan, required this.onUlangi});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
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
                child: Icon(Icons.cloud_off_outlined,
                    size: 30, color: tema.colorScheme.primary),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text('Formulir tidak dapat dimuat',
                  textAlign: TextAlign.center, style: tema.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.s2),
              Text(pesan,
                  textAlign: TextAlign.center, style: tema.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.s6),
              OutlinedButton.icon(
                onPressed: onUlangi,
                icon: const Icon(Icons.refresh, size: 20),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton loader berbentuk form (grid 2 kolom) yang berdenyut.
class _KerangkaForm extends StatefulWidget {
  const _KerangkaForm();

  @override
  State<_KerangkaForm> createState() => _KerangkaFormState();
}

class _KerangkaFormState extends State<_KerangkaForm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color warna = Theme.of(context).colorScheme.surfaceContainerHighest;

    Widget kotak(double tinggi) => Container(
          height: tinggi,
          decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
        );

    Widget baris(double tinggi) => Row(
          children: [
            Expanded(child: kotak(tinggi)),
            const SizedBox(width: AppSpacing.s4),
            Expanded(child: kotak(tinggi)),
          ],
        );

    return Semantics(
      label: 'Memuat formulir',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_anim),
          child: Column(
            children: [
              kotak(48),
              const SizedBox(height: AppSpacing.s6),
              baris(48),
              const SizedBox(height: AppSpacing.s4),
              baris(96),
              const SizedBox(height: AppSpacing.s6),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(width: 200, child: kotak(44)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}