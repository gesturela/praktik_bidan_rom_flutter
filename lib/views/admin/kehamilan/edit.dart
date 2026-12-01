import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
// KehamilanViewModel (extends BaseViewModel)
//   KehamilanModel? kehamilan               data yang sedang diedit
//   Future<void> ambil(int id)              isi `kehamilan` (GET /kehamilan/{id})
//   Future<bool> ubah(int id, Map<String, dynamic> data)   PUT; true = berhasil
//        data: hpht ('yyyy-MM-dd'), kehamilan_ke (int),
//              tanggal_berakhir ('yyyy-MM-dd' atau null untuk mengosongkan)
//   String namaPasienDari(int pasienId)     nama pasien (dari JSON, bukan dari model)
//   (dari BaseViewModel) sedangMemuat, sedangMenyimpan, adaError, pesanError,
//        error, kesalahanUntuk('kolom'), bersihkanError()
//
// KehamilanModel
//   int id, int pasienId,
//   DateTime hpht, int kehamilanKe, DateTime? tanggalBerakhir
//
// Pasien TIDAK bisa diganti di halaman ini: kunjungan terikat ke pasangan
// (kehamilan, pasien). Bila salah pilih pasien, hapus lalu buat ulang.
// =============================================================================

/// Halaman ubah kehamilan (peran Admin). Rute: /admin/kehamilan/:id/edit
class AdminKehamilanEdit extends StatelessWidget {
  final String id;

  const AdminKehamilanEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => KehamilanViewModel(),
      child: _Isi(id: id),
    );
  }
}

// =============================================================================
// FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _tanggal(DateTime? t) {
  if (t == null) {
    return '';
  }
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

String _tanggalApi(DateTime t) {
  final String bulan = t.month.toString().padLeft(2, '0');
  final String hari = t.day.toString().padLeft(2, '0');
  return '${t.year}-$bulan-$hari';
}

DateTime _hariIni() {
  final DateTime n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime _hpl(DateTime hpht) {
  return DateTime(hpht.year, hpht.month, hpht.day + 280);
}

// =============================================================================
// ISI HALAMAN
// =============================================================================

class _Isi extends StatefulWidget {
  final String id;

  const _Isi({required this.id});

  @override
  State<_Isi> createState() => _IsiState();
}

class _IsiState extends State<_Isi> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _kontrolHpht = TextEditingController();
  final TextEditingController _kontrolBerakhir = TextEditingController();
  final TextEditingController _kontrolKe = TextEditingController();

  KehamilanModel? _asli; // data awal, untuk mendeteksi perubahan
  DateTime? _hpht;
  DateTime? _berakhir;
  bool _formSiap = false; // form sudah diisi dari data server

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
    _kontrolHpht.dispose();
    _kontrolBerakhir.dispose();
    _kontrolKe.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // MEMUAT & MENGISI FORM
  // ---------------------------------------------------------------------------

  int? get _idAngka => int.tryParse(widget.id);

  Future<void> _muat() async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();
    final int? id = _idAngka;
    if (id == null) {
      return;
    }

    await vm.ambil(id);
    if (!mounted) {
      return;
    }

    final KehamilanModel? data = vm.kehamilan;
    if (data != null) {
      setState(() {
        _asli = data;
        _hpht = data.hpht;
        _berakhir = data.tanggalBerakhir;
        _kontrolHpht.text = _tanggal(data.hpht);
        _kontrolBerakhir.text = _tanggal(data.tanggalBerakhir);
        _kontrolKe.text = data.kehamilanKe.toString();
        _formSiap = true;
      });
    }
  }

  /// true bila isian berbeda dari data awal.
  bool get _berubah {
    final KehamilanModel? a = _asli;
    if (a == null) {
      return false;
    }
    final bool samaHpht = _hpht != null && _hpht == a.hpht;
    final bool samaBerakhir = _berakhir == a.tanggalBerakhir;
    final bool samaKe = _kontrolKe.text == a.kehamilanKe.toString();
    return !(samaHpht && samaBerakhir && samaKe);
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  void _kembali() {
    context.go(AppRoutes.toAdminKehamilanShow(widget.id));
  }

  Future<void> _batal() async {
    if (_berubah) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Perubahan yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengubah',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    _kembali();
  }

  void _saatBerubah() {
    context.read<KehamilanViewModel>().bersihkanError();
    setState(() {});
  }

  Future<void> _pilihHpht() async {
    final DateTime hariIni = _hariIni();
    final DateTime duaTahun = DateTime(hariIni.year - 2);
    // Data lama bisa lebih tua dari 2 tahun: jangan sampai terkunci.
    final DateTime awal = (_hpht != null && _hpht!.isBefore(duaTahun)) ? _hpht! : duaTahun;

    final DateTime? hasil = await showDatePicker(
      context: context,
      helpText: 'Pilih HPHT',
      initialDate: _hpht ?? hariIni,
      firstDate: awal,
      lastDate: hariIni,
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _hpht = hasil;
      _kontrolHpht.text = _tanggal(hasil);
    });
    context.read<KehamilanViewModel>().bersihkanError();
    _kunciForm.currentState?.validate();
  }

  Future<void> _pilihBerakhir() async {
    final DateTime hariIni = _hariIni();
    final DateTime awal = _hpht ?? DateTime(hariIni.year - 2);
    final DateTime? hasil = await showDatePicker(
      context: context,
      helpText: 'Pilih tanggal persalinan',
      initialDate: _berakhir ?? (hariIni.isBefore(awal) ? awal : hariIni),
      firstDate: awal,
      lastDate: DateTime(hariIni.year + 1),
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _berakhir = hasil;
      _kontrolBerakhir.text = _tanggal(hasil);
    });
    context.read<KehamilanViewModel>().bersihkanError();
  }

  void _hapusBerakhir() {
    setState(() {
      _berakhir = null;
      _kontrolBerakhir.clear();
    });
    context.read<KehamilanViewModel>().bersihkanError();
  }

  void _ubahKe(int selisih) {
    final int sekarang = int.tryParse(_kontrolKe.text) ?? 1;
    int baru = sekarang + selisih;
    if (baru < 1) {
      baru = 1;
    }
    if (baru > 20) {
      baru = 20;
    }
    _kontrolKe.text = baru.toString();
    _saatBerubah();
  }

  Future<void> _simpan() async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();

    if (!(_kunciForm.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final Map<String, dynamic> data = {
      'hpht': _tanggalApi(_hpht!),
      'kehamilan_ke': int.parse(_kontrolKe.text),
      // null = kosongkan tanggal berakhir (kehamilan dianggap masih berjalan)
      'tanggal_berakhir': _berakhir == null ? null : _tanggalApi(_berakhir!),
    };

    final bool berhasil = await vm.ubah(_idAngka!, data);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Perubahan berhasil disimpan.');
      _kembali();
      return;
    }

    if (vm.error != null && vm.error!.validasiGagal) {
      _kunciForm.currentState?.validate();
      Notifier.gagal(context, 'Data belum benar. Periksa isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan perubahan.');
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  String? _cekHpht(KehamilanViewModel vm) {
    if (_hpht == null) {
      return 'HPHT wajib diisi.';
    }
    return vm.kesalahanUntuk('hpht');
  }

  String? _cekKe(KehamilanViewModel vm, String? teks) {
    final int? n = int.tryParse(teks ?? '');
    if (n == null) {
      return 'Isi dengan angka.';
    }
    if (n < 1 || n > 20) {
      return 'Isi antara 1 sampai 20.';
    }
    return vm.kesalahanUntuk('kehamilan_ke');
  }

  String? _cekBerakhir(KehamilanViewModel vm) {
    if (_berakhir != null && _hpht != null && _berakhir!.isBefore(_hpht!)) {
      return 'Tanggal berakhir tidak boleh sebelum HPHT.';
    }
    return vm.kesalahanUntuk('tanggal_berakhir');
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  Widget _baris(double lebar, Widget kiri, Widget kanan) {
    if (lebar < 640) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          kiri,
          const SizedBox(height: AppSpacing.s4),
          kanan,
        ],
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
  }

  Widget _kepala(bool kunci) {
    final tema = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Kembali ke detail',
          icon: const Icon(Icons.arrow_back),
          onPressed: kunci ? null : _batal,
        ),
        const SizedBox(width: AppSpacing.s2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Ubah Kehamilan', style: tema.textTheme.headlineMedium),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                'Perbarui HPHT, urutan kehamilan, atau tanggal persalinan. Kolom bertanda * wajib diisi.',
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

  Widget _isiHalaman(KehamilanViewModel vm) {
    // Memuat pertama kali
    if (!_formSiap && vm.sedangMemuat) {
      return const _KerangkaForm();
    }

    // Gagal memuat (404 / jaringan / server)
    if (!_formSiap) {
      final bool hilang = _idAngka == null || (vm.error?.tidakDitemukan ?? false);
      return _PesanTengah(
        ikon: hilang ? Icons.search_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Data tidak ditemukan' : 'Data tidak dapat dimuat',
        pesan: hilang
            ? 'Data kehamilan ini mungkin sudah dihapus.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        aksi: hilang
            ? OutlinedButton.icon(
                onPressed: () => context.go(AppRoutes.adminKehamilan),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke daftar'),
              )
            : FilledButton.icon(
                onPressed: _muat,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
      );
    }

    return _kartuForm(vm);
  }

  Widget _kartuForm(KehamilanViewModel vm) {
    final tema = Theme.of(context);
    final bool kunci = vm.sedangMenyimpan;
    final KehamilanModel asli = _asli!;
    final String namaPasien = vm.namaPasienDari(asli.pasienId);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        boxShadow: AppShadows.sm,
      ),
      child: Form(
        key: _kunciForm,
        child: LayoutBuilder(
          builder: (context, ukuran) {
            final double lebar = ukuran.maxWidth;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Data pasien', style: tema.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s4),

                // Pasien: hanya baca (tidak dapat diganti)
                TextFormField(
                  key: ValueKey('pasien-${asli.id}'),
                  initialValue: namaPasien,
                  enabled: false,
                  decoration: const InputDecoration(
                    labelText: 'Pasien',
                    helperText: 'Pasien tidak dapat diganti karena sudah terikat pada data kunjungan.',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: AppSpacing.s6),
                const Divider(),
                const SizedBox(height: AppSpacing.s6),

                Text('Data kehamilan', style: tema.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.s4),
                _baris(
                  lebar,
                  TextFormField(
                    controller: _kontrolHpht,
                    readOnly: true,
                    enabled: !kunci,
                    onTap: _pilihHpht,
                    validator: (_) => _cekHpht(vm),
                    decoration: const InputDecoration(
                      labelText: 'HPHT (hari pertama haid terakhir) *',
                      hintText: 'Pilih tanggal',
                      prefixIcon: Icon(Icons.event_outlined),
                    ),
                  ),
                  TextFormField(
                    controller: _kontrolKe,
                    enabled: !kunci,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => _saatBerubah(),
                    validator: (teks) => _cekKe(vm, teks),
                    decoration: InputDecoration(
                      labelText: 'Kehamilan ke- *',
                      helperText: 'Hamil yang ke berapa (gravida).',
                      prefixIcon: IconButton(
                        tooltip: 'Kurangi',
                        icon: const Icon(Icons.remove),
                        onPressed: kunci ? null : () => _ubahKe(-1),
                      ),
                      suffixIcon: IconButton(
                        tooltip: 'Tambah',
                        icon: const Icon(Icons.add),
                        onPressed: kunci ? null : () => _ubahKe(1),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                _baris(
                  lebar,
                  TextFormField(
                    controller: _kontrolBerakhir,
                    readOnly: true,
                    enabled: !kunci,
                    onTap: _pilihBerakhir,
                    validator: (_) => _cekBerakhir(vm),
                    decoration: InputDecoration(
                      labelText: 'Tanggal persalinan / berakhir',
                      hintText: 'Kosongkan bila masih hamil',
                      helperText: 'Opsional.',
                      prefixIcon: const Icon(Icons.flag_outlined),
                      suffixIcon: _berakhir == null
                          ? null
                          : IconButton(
                              tooltip: 'Hapus tanggal',
                              icon: const Icon(Icons.close),
                              onPressed: kunci ? null : _hapusBerakhir,
                            ),
                    ),
                  ),
                  _PratinjauHpl(hpht: _hpht, berakhir: _berakhir),
                ),
                const SizedBox(height: AppSpacing.s8),

                _BarisTombol(
                  lebar: lebar,
                  sedangMenyimpan: kunci,
                  adaPerubahan: _berubah,
                  onBatal: _batal,
                  onSimpan: _simpan,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final KehamilanViewModel vm = context.watch<KehamilanViewModel>();

    return PopScope(
      canPop: !_berubah,
      onPopInvokedWithResult: (sudahKeluar, _) {
        if (!sudahKeluar) {
          _batal();
        }
      },
      child: SingleChildScrollView(
        child: AppContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kepala(vm.sedangMenyimpan),
              const SizedBox(height: AppSpacing.s6),
              _isiHalaman(vm),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// PRATINJAU HPL
// =============================================================================

class _PratinjauHpl extends StatelessWidget {
  final DateTime? hpht;
  final DateTime? berakhir;

  const _PratinjauHpl({required this.hpht, required this.berakhir});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    const String judul = 'Perkiraan lahir (HPL)';
    String isi = 'Pilih HPHT untuk melihat perkiraan.';

    if (hpht != null) {
      isi = _tanggal(_hpl(hpht!));
      if (berakhir == null) {
        final int hari = _hariIni().difference(hpht!).inDays;
        if (hari >= 0) {
          isi = '$isi  (usia ${hari ~/ 7} mgg ${hari % 7} hr)';
        }
      }
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s4,
        vertical: AppSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: skema.primaryContainer,
        borderRadius: AppRadius.lgAll,
      ),
      child: Semantics(
        container: true,
        label: '$judul: $isi',
        excludeSemantics: true,
        child: Row(
          children: [
            Icon(Icons.cake_outlined, color: skema.onPrimaryContainer),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    judul,
                    style: TextStyle(fontSize: 12, color: skema.onPrimaryContainer),
                  ),
                  Text(
                    isi,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: skema.onPrimaryContainer,
                    ),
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
// TOMBOL SIMPAN / BATAL
// =============================================================================

class _BarisTombol extends StatelessWidget {
  final double lebar;
  final bool sedangMenyimpan;
  final bool adaPerubahan;
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.lebar,
    required this.sedangMenyimpan,
    required this.adaPerubahan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final Widget batal = OutlinedButton(
      onPressed: sedangMenyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    // Simpan baru aktif setelah ada yang diubah.
    final Widget simpan = Tooltip(
      message: adaPerubahan ? '' : 'Belum ada perubahan',
      child: FilledButton.icon(
        onPressed: (sedangMenyimpan || !adaPerubahan) ? null : onSimpan,
        icon: sedangMenyimpan
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
        label: Text(sedangMenyimpan ? 'Menyimpan...' : 'Simpan perubahan'),
      ),
    );

    if (lebar < 640) {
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
  }
}

// =============================================================================
// STATE: MEMUAT & ERROR
// =============================================================================

class _KerangkaForm extends StatelessWidget {
  const _KerangkaForm();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final Color warna = tema.colorScheme.surfaceContainerHighest;

    Widget balok(double tinggi) {
      return Container(
        height: tinggi,
        decoration: BoxDecoration(color: warna, borderRadius: AppRadius.lgAll),
      );
    }

    return Semantics(
      label: 'Memuat data kehamilan',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s6),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: tema.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              balok(20),
              const SizedBox(height: AppSpacing.s4),
              balok(48),
              const SizedBox(height: AppSpacing.s8),
              balok(20),
              const SizedBox(height: AppSpacing.s4),
              Row(
                children: [
                  Expanded(child: balok(48)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: balok(48)),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              Row(
                children: [
                  Expanded(child: balok(48)),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(child: balok(48)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PesanTengah extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String pesan;
  final Widget aksi;

  const _PesanTengah({
    required this.ikon,
    required this.judul,
    required this.pesan,
    required this.aksi,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s6,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: tema.colorScheme.outlineVariant),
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
              const SizedBox(height: AppSpacing.s6),
              aksi,
            ],
          ),
        ),
      ),
    );
  }
}