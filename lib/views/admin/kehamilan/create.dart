import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/kehamilan_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// KONTRAK DENGAN VIEW MODEL & MODEL
// =============================================================================
// KehamilanViewModel (extends BaseViewModel)
//   Future<bool> simpan(Map<String, dynamic> data)
//        data: pasien_id (int), hpht ('yyyy-MM-dd'), kehamilan_ke (int),
//              tanggal_berakhir ('yyyy-MM-dd', hanya dikirim bila diisi)
//        true = berhasil. Bila gagal, error dibaca lewat:
//        sedangMenyimpan, pesanError, error, kesalahanUntuk('kolom'), bersihkanError()
//   List<PasienModel> daftarPasien         hasil pencarian pasien
//   Future<void> cariPasien(String kata)   isi daftarPasien (kata kosong = terbaru)
//   Future<PasienModel?> ambilPasien(int id)   untuk ?pasien_id= dari rute
//
// PasienModel : int id, String nama (+ DateTime? tanggalLahir bila ada)
// =============================================================================

/// Halaman tambah kehamilan (peran Admin).
///
/// Rute: /admin/kehamilan/create  atau  /admin/kehamilan/create?pasien_id=5
class AdminKehamilanCreate extends StatelessWidget {
  final String? pasienId;

  const AdminKehamilanCreate({super.key, this.pasienId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => KehamilanViewModel(),
      child: _IsiForm(pasienId: pasienId),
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

/// Format untuk API: 2026-03-05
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
// FORM
// =============================================================================

class _IsiForm extends StatefulWidget {
  final String? pasienId;

  const _IsiForm({required this.pasienId});

  @override
  State<_IsiForm> createState() => _IsiFormState();
}

class _IsiFormState extends State<_IsiForm> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _kontrolPasien = TextEditingController();
  final TextEditingController _kontrolHpht = TextEditingController();
  final TextEditingController _kontrolBerakhir = TextEditingController();
  final TextEditingController _kontrolKe = TextEditingController(text: '1');

  int? _idPasien;
  DateTime? _hpht;
  DateTime? _berakhir;
  bool _berubah = false; // ada isian yang belum disimpan

  @override
  void initState() {
    super.initState();
    _idPasien = int.tryParse(widget.pasienId ?? '');

    // Pasien sudah dipilih dari rute (?pasien_id=): ambil namanya.
    if (_idPasien != null) {
      _kontrolPasien.text = 'Pasien #$_idPasien';
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final PasienModel? p =
            await context.read<KehamilanViewModel>().ambilPasien(_idPasien!);
        if (mounted && p != null) {
          setState(() => _kontrolPasien.text = p.nama);
        }
      });
    }
  }

  @override
  void dispose() {
    _kontrolPasien.dispose();
    _kontrolHpht.dispose();
    _kontrolBerakhir.dispose();
    _kontrolKe.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  /// Kembali ke daftar (tetap membawa filter pasien bila ada).
  void _kembali() {
    context.go(AppRoutes.toAdminKehamilan(pasienId: widget.pasienId));
  }

  Future<void> _batal() async {
    if (_berubah) {
      final bool yakin = await Notifier.konfirmasi(
        context,
        judul: 'Buang perubahan?',
        pesan: 'Isian yang belum disimpan akan hilang.',
        teksYa: 'Buang',
        teksTidak: 'Lanjut mengisi',
        warnaYa: AppColors.danger,
      );
      if (!yakin || !mounted) {
        return;
      }
    }
    _kembali();
  }

  void _tandaiBerubah() {
    context.read<KehamilanViewModel>().bersihkanError();
    if (!_berubah) {
      setState(() => _berubah = true);
    }
  }

  Future<void> _pilihPasien() async {
    final PasienModel? p = await showDialog<PasienModel>(
      context: context,
      builder: (_) => _DialogPilihPasien(vm: context.read<KehamilanViewModel>()),
    );
    if (p == null || !mounted) {
      return;
    }
    setState(() {
      _idPasien = p.id;
      _kontrolPasien.text = p.nama;
    });
    _tandaiBerubah();
  }

  Future<void> _pilihHpht() async {
    final DateTime hariIni = _hariIni();
    final DateTime? hasil = await showDatePicker(
      context: context,
      helpText: 'Pilih HPHT',
      initialDate: _hpht ?? hariIni,
      firstDate: DateTime(hariIni.year - 2),
      lastDate: hariIni,
    );
    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _hpht = hasil;
      _kontrolHpht.text = _tanggal(hasil);
    });
    _tandaiBerubah();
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
    _tandaiBerubah();
  }

  void _hapusBerakhir() {
    setState(() {
      _berakhir = null;
      _kontrolBerakhir.clear();
    });
    _tandaiBerubah();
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
    _tandaiBerubah();
  }

  Future<void> _simpan() async {
    final KehamilanViewModel vm = context.read<KehamilanViewModel>();

    if (!(_kunciForm.currentState?.validate() ?? false)) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      return;
    }

    final Map<String, dynamic> data = {
      'pasien_id': _idPasien,
      'hpht': _tanggalApi(_hpht!),
      'kehamilan_ke': int.parse(_kontrolKe.text),
    };
    if (_berakhir != null) {
      data['tanggal_berakhir'] = _tanggalApi(_berakhir!);
    }

    final bool berhasil = await vm.simpan(data);
    if (!mounted) {
      return;
    }

    if (berhasil) {
      Notifier.sukses(context, 'Data kehamilan berhasil disimpan.');
      _kembali();
      return;
    }

    // Gagal: kesalahan per kolom (422) tampil di bawah kolomnya.
    if (vm.error != null && vm.error!.validasiGagal) {
      _kunciForm.currentState?.validate();
      Notifier.gagal(context, 'Data belum benar. Periksa isian yang ditandai merah.');
    } else {
      Notifier.gagal(context, vm.pesanError ?? 'Gagal menyimpan data.');
    }
  }

  // ---------------------------------------------------------------------------
  // VALIDASI (sisi aplikasi; kesalahan server ditambahkan di belakangnya)
  // ---------------------------------------------------------------------------

  String? _cekPasien(KehamilanViewModel vm) {
    if (_idPasien == null) {
      return 'Pilih pasien terlebih dahulu.';
    }
    return vm.kesalahanUntuk('pasien_id');
  }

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

  Widget _kolomPasien(KehamilanViewModel vm, bool kunci) {
    return TextFormField(
      controller: _kontrolPasien,
      readOnly: true,
      enabled: !kunci,
      onTap: _pilihPasien,
      validator: (_) => _cekPasien(vm),
      decoration: const InputDecoration(
        labelText: 'Pasien *',
        hintText: 'Ketuk untuk memilih pasien',
        helperText: 'Cari berdasarkan nama pasien.',
        prefixIcon: Icon(Icons.person_search_outlined),
        suffixIcon: Icon(Icons.arrow_drop_down),
      ),
    );
  }

  Widget _kolomHpht(KehamilanViewModel vm, bool kunci) {
    return TextFormField(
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
    );
  }

  Widget _kolomKe(KehamilanViewModel vm, bool kunci) {
    return TextFormField(
      controller: _kontrolKe,
      enabled: !kunci,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (_) => _tandaiBerubah(),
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
    );
  }

  Widget _kolomBerakhir(KehamilanViewModel vm, bool kunci) {
    return TextFormField(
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
    );
  }

  /// Dua kolom di layar lebar, satu kolom di layar sempit.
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

  @override
  Widget build(BuildContext context) {
    final KehamilanViewModel vm = context.watch<KehamilanViewModel>();
    final tema = Theme.of(context);
    final bool kunci = vm.sedangMenyimpan;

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
              // ---- Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    tooltip: 'Kembali ke daftar',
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
                          child: Text('Tambah Kehamilan',
                              style: tema.textTheme.headlineMedium),
                        ),
                        const SizedBox(height: AppSpacing.s1),
                        Text(
                          'Catat HPHT dan urutan kehamilan pasien. Kolom bertanda * wajib diisi.',
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s6),

              // ---- Kartu form (selebar penuh)
              Container(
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
                          _kolomPasien(vm, kunci),
                          const SizedBox(height: AppSpacing.s6),
                          const Divider(),
                          const SizedBox(height: AppSpacing.s6),

                          Text('Data kehamilan', style: tema.textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.s4),
                          _baris(lebar, _kolomHpht(vm, kunci), _kolomKe(vm, kunci)),
                          const SizedBox(height: AppSpacing.s4),
                          _baris(
                            lebar,
                            _kolomBerakhir(vm, kunci),
                            _PratinjauHpl(hpht: _hpht, berakhir: _berakhir),
                          ),
                          const SizedBox(height: AppSpacing.s8),

                          // ---- Tombol: rata kanan di layar lebar, bertumpuk di layar sempit
                          _BarisTombol(
                            lebar: lebar,
                            sedangMenyimpan: kunci,
                            onBatal: _batal,
                            onSimpan: _simpan,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// PRATINJAU HPL (umpan balik langsung saat HPHT dipilih)
// =============================================================================

class _PratinjauHpl extends StatelessWidget {
  final DateTime? hpht;
  final DateTime? berakhir;

  const _PratinjauHpl({required this.hpht, required this.berakhir});

  @override
  Widget build(BuildContext context) {
    final skema = Theme.of(context).colorScheme;

    String judul = 'Perkiraan lahir (HPL)';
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
  final VoidCallback onBatal;
  final VoidCallback onSimpan;

  const _BarisTombol({
    required this.lebar,
    required this.sedangMenyimpan,
    required this.onBatal,
    required this.onSimpan,
  });

  @override
  Widget build(BuildContext context) {
    final Widget batal = OutlinedButton(
      onPressed: sedangMenyimpan ? null : onBatal,
      child: const Text('Batal'),
    );

    final Widget simpan = FilledButton.icon(
      onPressed: sedangMenyimpan ? null : onSimpan,
      icon: sedangMenyimpan
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.save_outlined),
      label: Text(sedangMenyimpan ? 'Menyimpan...' : 'Simpan'),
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
// DIALOG PILIH PASIEN (cari + daftar)
// =============================================================================

class _DialogPilihPasien extends StatefulWidget {
  final KehamilanViewModel vm;

  const _DialogPilihPasien({required this.vm});

  @override
  State<_DialogPilihPasien> createState() => _DialogPilihPasienState();
}

class _DialogPilihPasienState extends State<_DialogPilihPasien> {
  Timer? _tunda;
  bool _sudahCari = false;

  @override
  void initState() {
    super.initState();
    _cari('');
  }

  @override
  void dispose() {
    _tunda?.cancel();
    super.dispose();
  }

  Future<void> _cari(String kata) async {
    await widget.vm.cariPasien(kata.trim());
    if (mounted) {
      setState(() => _sudahCari = true);
    }
  }

  void _saatMengetik(String kata) {
    _tunda?.cancel();
    _tunda = Timer(const Duration(milliseconds: 400), () => _cari(kata));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Pilih pasien', style: tema.textTheme.titleMedium),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s2),
              TextField(
                autofocus: true,
                onChanged: _saatMengetik,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Cari nama pasien...',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              Flexible(
                child: AnimatedBuilder(
                  animation: widget.vm,
                  builder: (context, _) {
                    if (!_sudahCari || widget.vm.sedangMemuat) {
                      return const Padding(
                        padding: EdgeInsets.all(AppSpacing.s8),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final List<PasienModel> daftar = widget.vm.daftarPasien;
                    if (daftar.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.s8),
                        child: Text(
                          'Pasien tidak ditemukan. Coba kata kunci lain.',
                          textAlign: TextAlign.center,
                          style: tema.textTheme.bodyMedium?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      itemCount: daftar.length,
                      itemBuilder: (context, i) {
                        final PasienModel p = daftar[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: tema.colorScheme.primaryContainer,
                            foregroundColor: tema.colorScheme.onPrimaryContainer,
                            child: const Icon(Icons.person_outline),
                          ),
                          title: Text(p.nama, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('ID pasien: ${p.id}'),
                          onTap: () => Navigator.of(context).pop(p),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}