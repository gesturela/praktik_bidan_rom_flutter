import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app_theme.dart';
import '../../../models/pasien_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pasien_view_model.dart';
import '../../partials/notifier.dart';

/// Halaman ubah data pasien (Admin).  Rute: AppRoutes.adminPasienEdit
///
/// Tata letak sama dengan create.dart (CRUD_DESIGN.md bagian 4A), ditambah:
///   - memuat data pasien lebih dulu (skeleton -> form terisi)
///   - state "tidak ditemukan" / gagal memuat dengan tombol Coba Lagi
///   - mendeteksi perubahan: konfirmasi saat keluar, info bila tidak ada perubahan
///   - tombol "Kembalikan Data Awal"
///
/// Kontrak yang dibutuhkan dari [PasienViewModel] (extends BaseViewModel):
///   PasienModel? pasien                               // hasil muatDetail
///   Future<void>  muatDetail(String id)               // memakai jalankan()
///   Future<bool>  ubah(String id, Map<String, dynamic> data)   // memakai kirim()
///   bool sedangMemuat, sedangMenyimpan, sibuk, adaError
///   ApiException? error, String? pesanError
///
/// Kontrak yang dibutuhkan dari [PasienModel]:
///   int id, String nama, DateTime tanggalLahir, String alamat,
///   String noHpPribadi, String namaKontakDarurat,
///   String hubunganKontakDarurat, String noHpKontakDarurat
class AdminPasienEdit extends StatelessWidget {
  final String id; // dari path /admin/pasien/:id/edit

  const AdminPasienEdit({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PasienViewModel>(
      create: (_) => PasienViewModel(),
      child: _FormUbahPasien(id: id),
    );
  }
}

// =============================================================================
// KONSTANTA & FUNGSI BANTU
// =============================================================================

const List<String> _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// Pilihan cepat untuk hubungan kontak darurat (isian tetap boleh bebas).
const List<String> _pilihanHubungan = [
  'Suami',
  'Ibu',
  'Ayah',
  'Orang tua',
  'Kakak',
  'Adik',
];

/// Urutan kolom (juga urutan fokus saat ada kesalahan).
const List<String> _urutanKolom = [
  'nama',
  'tanggal_lahir',
  'alamat',
  'no_hp_pribadi',
  'nama_kontak_darurat',
  'hubungan_kontak_darurat',
  'no_hp_kontak_darurat',
];

/// 12 Maret 1995
String _teksTanggal(DateTime t) {
  return '${t.day} ${_namaBulan[t.month - 1]} ${t.year}';
}

/// 1995-03-12 (format yang diterima API)
String _tanggalApi(DateTime t) {
  final String b = t.month.toString().padLeft(2, '0');
  final String h = t.day.toString().padLeft(2, '0');
  return '${t.year}-$b-$h';
}

/// Satu elemen grid: [penuh] = true membuatnya selebar satu baris penuh.
class _Sel {
  final Widget isi;
  final bool penuh;

  const _Sel(this.isi, {this.penuh = false});
}

// =============================================================================
// HALAMAN
// =============================================================================

class _FormUbahPasien extends StatefulWidget {
  final String id;

  const _FormUbahPasien({required this.id});

  @override
  State<_FormUbahPasien> createState() => _FormUbahPasienState();
}

class _FormUbahPasienState extends State<_FormUbahPasien> {
  final GlobalKey<FormState> _kunciForm = GlobalKey<FormState>();

  final TextEditingController _nama = TextEditingController();
  final TextEditingController _tanggalTeks = TextEditingController();
  final TextEditingController _alamat = TextEditingController();
  final TextEditingController _hp = TextEditingController();
  final TextEditingController _kontakNama = TextEditingController();
  final TextEditingController _hubungan = TextEditingController();
  final TextEditingController _kontakHp = TextEditingController();

  DateTime? _tanggalLahir;

  final Map<String, GlobalKey<FormFieldState<String>>> _kunci = {
    for (final String k in _urutanKolom) k: GlobalKey<FormFieldState<String>>(),
  };
  final Map<String, FocusNode> _fokus = {
    for (final String k in _urutanKolom) k: FocusNode(),
  };

  /// Kesalahan dari server (422), per kolom. Dihapus saat kolom diubah.
  final Map<String, String> _galatServer = {};

  /// Nilai awal (dari server) untuk mendeteksi perubahan & mengembalikan data.
  Map<String, String> _awal = {};

  /// Form sudah diisi dari data server?
  bool _terisi = false;

  /// true setelah berhasil disimpan, agar tidak muncul konfirmasi keluar.
  bool _selesai = false;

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
    for (final c in [_nama, _tanggalTeks, _alamat, _hp, _kontakNama, _hubungan, _kontakHp]) {
      c.dispose();
    }
    for (final f in _fokus.values) {
      f.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // DATA
  // ---------------------------------------------------------------------------

  Future<void> _muat() async {
    _terisi = false;
    await context.read<PasienViewModel>().muatDetail(widget.id);
  }

  /// Nilai semua kolom saat ini, dalam bentuk yang dikirim ke API.
  Map<String, String> _nilaiSekarang() {
    return {
      'nama': _nama.text.trim(),
      'tanggal_lahir': _tanggalLahir == null ? '' : _tanggalApi(_tanggalLahir!),
      'alamat': _alamat.text.trim(),
      'no_hp_pribadi': _hp.text.trim(),
      'nama_kontak_darurat': _kontakNama.text.trim(),
      'hubungan_kontak_darurat': _hubungan.text.trim(),
      'no_hp_kontak_darurat': _kontakHp.text.trim(),
    };
  }

  /// Mengisi seluruh kolom dari data pasien dan mencatatnya sebagai nilai awal.
  void _isiDari(PasienModel p) {
    _nama.text = p.nama;
    _tanggalLahir = p.tanggalLahir;
    _tanggalTeks.text = _teksTanggal(p.tanggalLahir);
    _alamat.text = p.alamat;
    _hp.text = p.noHpPribadi;
    _kontakNama.text = p.namaKontakDarurat;
    _hubungan.text = p.hubunganKontakDarurat;
    _kontakHp.text = p.noHpKontakDarurat;

    _awal = _nilaiSekarang();
    _terisi = true;
  }

  /// Ada kolom yang berbeda dari data awal?
  bool get _kotor {
    if (!_terisi) {
      return false;
    }
    final Map<String, String> sekarang = _nilaiSekarang();
    for (final String k in _urutanKolom) {
      if (sekarang[k] != _awal[k]) {
        return true;
      }
    }
    return false;
  }

  void _kembalikan() {
    final PasienModel? p = context.read<PasienViewModel>().pasien;
    if (p == null) {
      return;
    }
    context.read<PasienViewModel>().bersihkanError();
    setState(() {
      _galatServer.clear();
      _isiDari(p);
    });
  }

  // ---------------------------------------------------------------------------
  // VALIDASI
  // ---------------------------------------------------------------------------

  /// Kesalahan lokal didahulukan; bila lolos, tampilkan kesalahan server.
  String? _gabung(String kolom, String? lokal) {
    return lokal ?? _galatServer[kolom];
  }

  String? _wajib(String? nilai, String nama, {int? maks}) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return '$nama wajib diisi.';
    }
    if (maks != null && teks.length > maks) {
      return '$nama maksimal $maks karakter.';
    }
    return null;
  }

  String? _validasiHp(String? nilai, String nama) {
    final String teks = (nilai ?? '').trim();
    if (teks.isEmpty) {
      return '$nama wajib diisi.';
    }
    final int jumlahAngka = teks.replaceAll(RegExp(r'[^0-9]'), '').length;
    if (jumlahAngka < 8 || jumlahAngka > 15) {
      return '$nama harus 8–15 angka. Contoh: 081234567890';
    }
    return null;
  }

  void _saatBerubah(String kolom) {
    _galatServer.remove(kolom);
    context.read<PasienViewModel>().bersihkanError();
    setState(() {}); // memperbarui status "ada perubahan"
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _pilihTanggal() async {
    final DateTime sekarang = DateTime.now();
    final DateTime? hasil = await showDatePicker(
      context: context,
      initialDate: _tanggalLahir ?? DateTime(sekarang.year - 25, 1, 1),
      firstDate: DateTime(1900),
      lastDate: sekarang,
      helpText: 'Pilih tanggal lahir',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (hasil == null || !mounted) {
      return;
    }
    setState(() {
      _tanggalLahir = hasil;
      _tanggalTeks.text = _teksTanggal(hasil);
      _galatServer.remove('tanggal_lahir');
    });
    _kunci['tanggal_lahir']!.currentState?.validate();
  }

  /// Fokus ke kolom pertama yang berisi kesalahan.
  void _fokusKeKolomSalah() {
    for (final String k in _urutanKolom) {
      final GlobalKey<FormFieldState<String>> kunci = _kunci[k]!;
      if (kunci.currentState?.hasError == true) {
        _fokus[k]!.requestFocus();
        final BuildContext? ctx = kunci.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 250),
            alignment: 0.2,
          );
        }
        return;
      }
    }
  }

  Future<void> _simpan() async {
    final PasienViewModel vm = context.read<PasienViewModel>();
    if (vm.sibuk) {
      return;
    }
    FocusScope.of(context).unfocus();

    final bool valid = _kunciForm.currentState?.validate() ?? false;
    if (!valid) {
      Notifier.peringatan(context, 'Periksa kembali isian yang ditandai merah.');
      _fokusKeKolomSalah();
      return;
    }

    if (!_kotor) {
      Notifier.info(context, 'Tidak ada perubahan yang perlu disimpan.');
      return;
    }

    final String nama = _nama.text.trim();
    final bool berhasil = await vm.ubah(widget.id, _nilaiSekarang());
    if (!mounted) {
      return;
    }

    if (berhasil) {
      _selesai = true;
      Notifier.sukses(context, 'Data pasien "$nama" berhasil diperbarui.');
      context.go(AppRoutes.toAdminPasienShow(widget.id));
      return;
    }

    // Gagal: 422 -> tandai kolom terkait; selain itu -> toast error.
    final error = vm.error;
    if (error != null && error.validasiGagal) {
      setState(() {
        _galatServer.clear();
        error.kesalahanField.forEach((kolom, daftar) {
          if (daftar.isNotEmpty) {
            _galatServer[kolom] = daftar.first;
          }
        });
      });
      _kunciForm.currentState?.validate();
      Notifier.peringatan(context, 'Data belum diterima. Periksa kolom yang ditandai.');
      _fokusKeKolomSalah();
    } else if (error != null && error.tidakDitemukan) {
      Notifier.gagal(context, 'Data pasien sudah tidak ada. Muat ulang daftar pasien.');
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
    context.go(AppRoutes.adminPasien);
  }

  // ---------------------------------------------------------------------------
  // KOMPONEN KOLOM
  // ---------------------------------------------------------------------------

  Widget _isian({
    required String kolom,
    required TextEditingController kontrol,
    required String label,
    required String? Function(String?) validasi,
    IconData? ikon,
    String? petunjuk,
    String? bantuan,
    TextInputType jenis = TextInputType.text,
    TextCapitalization huruf = TextCapitalization.none,
    List<TextInputFormatter>? format,
    Iterable<String>? autofill,
    int baris = 1,
    bool terakhir = false,
    bool hanyaBaca = false,
    VoidCallback? saatTap,
    Widget? akhiran,
  }) {
    final bool sibuk = context.watch<PasienViewModel>().sibuk;

    return TextFormField(
      key: _kunci[kolom],
      controller: kontrol,
      focusNode: _fokus[kolom],
      enabled: !sibuk,
      readOnly: hanyaBaca,
      onTap: saatTap,
      keyboardType: baris > 1 ? TextInputType.multiline : jenis,
      textCapitalization: huruf,
      textInputAction: terakhir
          ? TextInputAction.done
          : (baris > 1 ? TextInputAction.newline : TextInputAction.next),
      minLines: baris,
      maxLines: baris,
      inputFormatters: format,
      autofillHints: autofill,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (v) => _gabung(kolom, validasi(v)),
      onChanged: (_) => _saatBerubah(kolom),
      onFieldSubmitted: terakhir ? (_) => _simpan() : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: petunjuk,
        helperText: bantuan,
        helperMaxLines: 2,
        prefixIcon: ikon == null ? null : Icon(ikon),
        suffixIcon: akhiran,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final PasienViewModel vm = context.watch<PasienViewModel>();
    final PasienModel? pasien = vm.pasien;

    // Isi form satu kali setelah data tiba (controller tidak memerlukan setState).
    if (pasien != null && !_terisi) {
      _isiDari(pasien);
    }

    Widget isi;
    if (pasien == null && vm.sedangMemuat) {
      isi = const _KerangkaForm();
    } else if (pasien == null) {
      final bool hilang = vm.error != null && vm.error!.tidakDitemukan;
      isi = _KeadaanGagal(
        ikon: hilang ? Icons.person_off_outlined : Icons.cloud_off_outlined,
        judul: hilang ? 'Pasien tidak ditemukan' : 'Data gagal dimuat',
        pesan: hilang
            ? 'Data pasien ini mungkin sudah dihapus. Kembali ke daftar untuk memilih pasien lain.'
            : (vm.pesanError ?? 'Terjadi kesalahan. Silakan coba lagi.'),
        // 404: percobaan ulang tidak berguna, tawarkan kembali ke daftar saja.
        saatCobaLagi: hilang ? null : _muat,
        saatKembali: () => context.go(AppRoutes.adminPasien),
      );
    } else {
      isi = _bangunForm(context, vm, pasien);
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
                nama: pasien?.nama,
                id: widget.id,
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

  Widget _bangunForm(BuildContext context, PasienViewModel vm, PasienModel pasien) {
    final tema = Theme.of(context);
    final bool sempit = context.isMobile;
    final TextStyle? gayaPetunjuk = tema.textTheme.bodySmall;

    final List<TextInputFormatter> formatHp = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s]')),
      LengthLimitingTextInputFormatter(20),
    ];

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
              // ===== Bagian 1: Data pasien
              const _JudulBagian(
                ikon: Icons.person_outline,
                judul: 'Data Pasien',
                keterangan: 'Identitas dasar pasien.',
              ),
              const SizedBox(height: AppSpacing.s4),
              _GridForm(
                sel: [
                  _Sel(_isian(
                    kolom: 'nama',
                    kontrol: _nama,
                    label: 'Nama Lengkap *',
                    petunjuk: 'Contoh: Siti Aminah',
                    ikon: Icons.badge_outlined,
                    huruf: TextCapitalization.words,
                    autofill: const [AutofillHints.name],
                    format: [LengthLimitingTextInputFormatter(100)],
                    validasi: (v) => _wajib(v, 'Nama', maks: 100),
                  )),
                  _Sel(_isian(
                    kolom: 'tanggal_lahir',
                    kontrol: _tanggalTeks,
                    label: 'Tanggal Lahir *',
                    petunjuk: 'Pilih tanggal',
                    ikon: Icons.cake_outlined,
                    hanyaBaca: true,
                    saatTap: _pilihTanggal,
                    akhiran: IconButton(
                      tooltip: 'Buka kalender',
                      icon: const Icon(Icons.calendar_month_outlined),
                      onPressed: vm.sibuk ? null : _pilihTanggal,
                    ),
                    validasi: (_) =>
                        _tanggalLahir == null ? 'Tanggal lahir wajib diisi.' : null,
                  )),
                  _Sel(
                    _isian(
                      kolom: 'alamat',
                      kontrol: _alamat,
                      label: 'Alamat *',
                      petunjuk: 'Jalan, RT/RW, kelurahan, kecamatan',
                      ikon: Icons.location_on_outlined,
                      baris: 3,
                      huruf: TextCapitalization.sentences,
                      autofill: const [AutofillHints.fullStreetAddress],
                      validasi: (v) => _wajib(v, 'Alamat'),
                    ),
                    penuh: true,
                  ),
                  _Sel(_isian(
                    kolom: 'no_hp_pribadi',
                    kontrol: _hp,
                    label: 'No. HP Pasien *',
                    petunjuk: '081234567890',
                    bantuan: 'Hanya angka, boleh diawali +.',
                    ikon: Icons.phone_outlined,
                    jenis: TextInputType.phone,
                    format: formatHp,
                    autofill: const [AutofillHints.telephoneNumber],
                    validasi: (v) => _validasiHp(v, 'No. HP'),
                  )),
                ],
              ),

              const SizedBox(height: AppSpacing.s6),
              const Divider(),
              const SizedBox(height: AppSpacing.s6),

              // ===== Bagian 2: Kontak darurat
              const _JudulBagian(
                ikon: Icons.contact_emergency_outlined,
                judul: 'Kontak Darurat',
                keterangan: 'Orang yang dapat dihubungi bila terjadi keadaan darurat.',
              ),
              const SizedBox(height: AppSpacing.s4),
              _GridForm(
                sel: [
                  _Sel(_isian(
                    kolom: 'nama_kontak_darurat',
                    kontrol: _kontakNama,
                    label: 'Nama Kontak Darurat *',
                    petunjuk: 'Contoh: Budi Santoso',
                    ikon: Icons.person_outline,
                    huruf: TextCapitalization.words,
                    format: [LengthLimitingTextInputFormatter(100)],
                    validasi: (v) => _wajib(v, 'Nama kontak', maks: 100),
                  )),
                  _Sel(Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _isian(
                        kolom: 'hubungan_kontak_darurat',
                        kontrol: _hubungan,
                        label: 'Hubungan dengan Pasien *',
                        petunjuk: 'Contoh: Suami',
                        ikon: Icons.family_restroom_outlined,
                        huruf: TextCapitalization.sentences,
                        format: [LengthLimitingTextInputFormatter(50)],
                        validasi: (v) => _wajib(v, 'Hubungan', maks: 50),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      Text('Pilihan cepat:', style: gayaPetunjuk),
                      const SizedBox(height: AppSpacing.s1),
                      Wrap(
                        spacing: AppSpacing.s2,
                        children: [
                          for (final String p in _pilihanHubungan)
                            ChoiceChip(
                              label: Text(p),
                              selected: _hubungan.text.trim() == p,
                              onSelected: vm.sibuk
                                  ? null
                                  : (_) {
                                      _hubungan.text = p;
                                      _saatBerubah('hubungan_kontak_darurat');
                                      _kunci['hubungan_kontak_darurat']!
                                          .currentState
                                          ?.validate();
                                    },
                            ),
                        ],
                      ),
                    ],
                  )),
                  _Sel(_isian(
                    kolom: 'no_hp_kontak_darurat',
                    kontrol: _kontakHp,
                    label: 'No. HP Kontak Darurat *',
                    petunjuk: '081234567890',
                    bantuan: 'Hanya angka, boleh diawali +.',
                    ikon: Icons.phone_in_talk_outlined,
                    jenis: TextInputType.phone,
                    format: formatHp,
                    terakhir: true,
                    validasi: (v) => _validasiHp(v, 'No. HP kontak'),
                  )),
                ],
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
  final String? nama;
  final String id;
  final bool nonaktif;
  final VoidCallback saatKembali;

  const _Kepala({
    required this.nama,
    required this.id,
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
          tooltip: 'Kembali ke daftar pasien',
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
                child: Text('Ubah Data Pasien', style: tema.textTheme.headlineSmall),
              ),
              const SizedBox(height: AppSpacing.s1),
              Text(
                nama == null
                    ? 'Perbarui data pasien. Kolom bertanda * wajib diisi.'
                    : 'Memperbarui data $nama (ID $id). Kolom bertanda * wajib diisi.',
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
      label: 'Memuat data pasien',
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
                    _Sel(_batang(tinggi: 88), penuh: true),
                    _Sel(_kolom()),
                  ],
                ),
                const SizedBox(height: AppSpacing.s8),
                _batang(lebar: 140, tinggi: 18),
                const SizedBox(height: AppSpacing.s4),
                _GridForm(
                  sel: [
                    _Sel(_kolom()),
                    _Sel(_kolom()),
                    _Sel(_kolom()),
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