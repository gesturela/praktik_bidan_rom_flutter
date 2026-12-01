import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app_theme.dart';
import '../../../models/pengguna_model.dart';
import '../../../routes/app_routes.dart';
import '../../../view_models/admin/pengguna_view_model.dart';
import '../../partials/notifier.dart';

// =============================================================================
// BAGIAN BERSAMA (dipakai index, show, edit)
// =============================================================================

/// Pilihan peran. Sesuai isi tabel `peran` (id 1-4).
class OpsiPeran {
  final int id;
  final String nama;
  final String keterangan;
  const OpsiPeran(this.id, this.nama, this.keterangan);
}

const List<OpsiPeran> opsiPeranPengguna = [
  OpsiPeran(1, 'Admin', 'Kelola pengguna, data master, dan pengawasan data transaksional.'),
  OpsiPeran(2, 'Bidan', 'Pemeriksaan, diagnosa, dan resep.'),
  OpsiPeran(3, 'Staf', 'Pendaftaran, kasir, antrian, stok dan pembelian obat.'),
  OpsiPeran(4, 'Owner', 'Memantau ringkasan keuangan dan laporan operasional.'),
];

OpsiPeran? cariOpsiPeran(int? id) {
  for (final o in opsiPeranPengguna) {
    if (o.id == id) {
      return o;
    }
  }
  return null;
}

/// Kembali ke halaman sebelumnya; jika halaman dibuka langsung, ke daftar.
void kembaliAtauKeDaftar(BuildContext context, [bool? hasil]) {
  if (context.canPop()) {
    context.pop(hasil);
  } else {
    context.go(AppRoutes.adminPengguna);
  }
}

/// Judul halaman + tombol aksi. Di layar kecil, tombol turun ke bawah judul.
class PenggunaPageHeader extends StatelessWidget {
  final String judul;
  final String? subjudul;
  final bool tampilkanKembali;
  final List<Widget> aksi;

  const PenggunaPageHeader({
    super.key,
    required this.judul,
    this.subjudul,
    this.tampilkanKembali = false,
    this.aksi = const [],
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    final Widget judulBlok = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tampilkanKembali) ...[
          IconButton(
            tooltip: 'Kembali',
            onPressed: () => kembaliAtauKeDaftar(context),
            icon: const Icon(Icons.arrow_back),
          ),
          const SizedBox(width: AppSpacing.s2),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: tema.textTheme.headlineMedium),
              if (subjudul != null) ...[
                const SizedBox(height: AppSpacing.s1),
                Text(subjudul!, style: tema.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    );

    if (aksi.isEmpty) {
      return judulBlok;
    }

    final Widget aksiBlok = Wrap(
      spacing: AppSpacing.s2,
      runSpacing: AppSpacing.s2,
      children: aksi,
    );

    if (context.isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          judulBlok,
          const SizedBox(height: AppSpacing.s3),
          aksiBlok,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: judulBlok),
        const SizedBox(width: AppSpacing.s4),
        aksiBlok,
      ],
    );
  }
}

/// Lencana peran (warna berbeda per peran, ikut dibaca oleh teks agar tidak
/// bergantung pada warna saja).
class PenggunaPeranBadge extends StatelessWidget {
  final int? peranId;
  const PenggunaPeranBadge({super.key, required this.peranId});

  Color _warna() {
    switch (peranId) {
      case 1:
        return AppColors.pink[700]!;
      case 2:
        return AppColors.info;
      case 3:
        return AppColors.warning;
      case 4:
        return AppColors.success;
      default:
        return AppColors.slate[500]!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final warna = _warna();
    final nama = cariOpsiPeran(peranId)?.nama ?? 'Tidak dikenal';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3, vertical: 2),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        nama,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warna),
      ),
    );
  }
}

/// Lencana status akun: titik warna + teks.
class PenggunaStatusBadge extends StatelessWidget {
  final bool aktif;
  const PenggunaStatusBadge({super.key, required this.aktif});

  @override
  Widget build(BuildContext context) {
    final warna = aktif ? AppColors.success : AppColors.slate[500]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s3, vertical: 2),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            aktif ? 'Aktif' : 'Nonaktif',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: warna),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// FORM (dipakai create & edit)
// =============================================================================

/// Form pengguna. [awal] null = mode tambah (ada kolom kata sandi & status),
/// terisi = mode ubah (kata sandi & status diatur terpisah di halaman edit).
class PenggunaForm extends StatefulWidget {
  final PenggunaViewModel vm;
  final PenggunaModel? awal;
  final String labelSimpan;
  final Future<void> Function(Map<String, dynamic> data) onSimpan;

  const PenggunaForm({
    super.key,
    required this.vm,
    required this.onSimpan,
    required this.labelSimpan,
    this.awal,
  });

  @override
  State<PenggunaForm> createState() => _PenggunaFormState();
}

class _PenggunaFormState extends State<PenggunaForm> {
  final GlobalKey<FormState> _kunci = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _username;
  late final TextEditingController _noHp;
  final TextEditingController _sandi = TextEditingController();
  final TextEditingController _konfirmasi = TextEditingController();

  int? _peranId;
  bool _aktif = true;
  bool _lihatSandi = false;

  bool get _modeUbah => widget.awal != null;

  @override
  void initState() {
    super.initState();
    final awal = widget.awal;
    _nama = TextEditingController(text: awal?.nama ?? '');
    _username = TextEditingController(text: awal?.username ?? '');
    _noHp = TextEditingController(text: awal?.noHp ?? '');
    _peranId = awal?.peranId;
  }

  @override
  void dispose() {
    _nama.dispose();
    _username.dispose();
    _noHp.dispose();
    _sandi.dispose();
    _konfirmasi.dispose();
    super.dispose();
  }

  // ---------------------------- validasi ------------------------------------

  String? _cekNama(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Nama wajib diisi.';
    if (t.length < 3) return 'Nama minimal 3 karakter.';
    return null;
  }

  String? _cekUsername(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Username wajib diisi.';
    if (t.length < 4) return 'Username minimal 4 karakter.';
    if (!RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(t)) {
      return 'Hanya huruf, angka, titik, dan garis bawah.';
    }
    return null;
  }

  String? _cekNoHp(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null; // opsional
    final angka = t.replaceAll(RegExp(r'[^0-9]'), '');
    if (!RegExp(r'^\+?[0-9]+$').hasMatch(t) || angka.length < 8 || angka.length > 15) {
      return 'Nomor HP harus 8-15 digit.';
    }
    return null;
  }

  String? _cekSandi(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'Kata sandi wajib diisi.';
    if (t.length < 8) return 'Kata sandi minimal 8 karakter.';
    return null;
  }

  String? _cekKonfirmasi(String? v) {
    if ((v ?? '').isEmpty) return 'Ulangi kata sandi.';
    if (v != _sandi.text) return 'Konfirmasi tidak sama dengan kata sandi.';
    return null;
  }

  // ------------------------------ aksi --------------------------------------

  Future<void> _simpan() async {
    FocusScope.of(context).unfocus();
    if (!(_kunci.currentState?.validate() ?? false)) {
      return;
    }

    final noHp = _noHp.text.trim();
    final Map<String, dynamic> data = {
      'nama': _nama.text.trim(),
      'username': _username.text.trim(),
      'peran_id': _peranId,
      'no_hp': noHp.isEmpty ? null : noHp,
    };
    if (!_modeUbah) {
      data['kata_sandi'] = _sandi.text;
      data['aktif'] = _aktif;
    }
    await widget.onSimpan(data);
  }

  void _hapusErrorServer() => widget.vm.bersihkanError();

  // ------------------------------ tampilan ----------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final bool sibuk = widget.vm.sedangMenyimpan;
        final peran = cariOpsiPeran(_peranId);

        return Form(
          key: _kunci,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Bagian(
                judul: 'Identitas',
                ikon: Icons.person_outline,
                anak: [
                  _dua(
                    context,
                    TextFormField(
                      controller: _nama,
                      enabled: !sibuk,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [LengthLimitingTextInputFormatter(100)],
                      onChanged: (_) => _hapusErrorServer(),
                      decoration: InputDecoration(
                        labelText: 'Nama lengkap *',
                        hintText: 'Contoh: Siti Aminah',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        errorText: widget.vm.kesalahanUntuk('nama'),
                      ),
                      validator: _cekNama,
                    ),
                    TextFormField(
                      controller: _noHp,
                      enabled: !sibuk,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      onChanged: (_) => _hapusErrorServer(),
                      decoration: InputDecoration(
                        labelText: 'Nomor HP',
                        hintText: '08xxxxxxxxxx',
                        helperText: 'Opsional',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        errorText: widget.vm.kesalahanUntuk('no_hp'),
                      ),
                      validator: _cekNoHp,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s4),
              _Bagian(
                judul: 'Akun & peran',
                ikon: Icons.manage_accounts_outlined,
                anak: [
                  _dua(
                    context,
                    TextFormField(
                      controller: _username,
                      enabled: !sibuk,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      inputFormatters: [LengthLimitingTextInputFormatter(50)],
                      onChanged: (_) => _hapusErrorServer(),
                      decoration: InputDecoration(
                        labelText: 'Username *',
                        hintText: 'Dipakai untuk login',
                        prefixIcon: const Icon(Icons.alternate_email),
                        errorText: widget.vm.kesalahanUntuk('username'),
                      ),
                      validator: _cekUsername,
                    ),
                    DropdownButtonFormField<int>(
                      value: _peranId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Peran *',
                        prefixIcon: const Icon(Icons.shield_outlined),
                        errorText: widget.vm.kesalahanUntuk('peran_id'),
                      ),
                      items: [
                        for (final o in opsiPeranPengguna)
                          DropdownMenuItem(value: o.id, child: Text(o.nama)),
                      ],
                      onChanged: sibuk
                          ? null
                          : (v) {
                              _hapusErrorServer();
                              setState(() => _peranId = v);
                            },
                      validator: (v) => v == null ? 'Peran wajib dipilih.' : null,
                    ),
                  ),
                  if (peran != null) ...[
                    const SizedBox(height: AppSpacing.s3),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s3),
                      decoration: BoxDecoration(
                        color: AppColors.pink[50],
                        borderRadius: AppRadius.lgAll,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, size: 18, color: AppColors.pink[700]),
                          const SizedBox(width: AppSpacing.s2),
                          Expanded(
                            child: Text(
                              peran.keterangan,
                              style: TextStyle(fontSize: 13, color: AppColors.pink[900]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (!_modeUbah) ...[
                    const SizedBox(height: AppSpacing.s2),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Akun aktif'),
                      subtitle: const Text('Akun nonaktif tidak dapat login.'),
                      value: _aktif,
                      onChanged: sibuk ? null : (v) => setState(() => _aktif = v),
                    ),
                  ],
                ],
              ),
              if (!_modeUbah) ...[
                const SizedBox(height: AppSpacing.s4),
                _Bagian(
                  judul: 'Keamanan',
                  ikon: Icons.lock_outline,
                  anak: [
                    _dua(
                      context,
                      TextFormField(
                        controller: _sandi,
                        enabled: !sibuk,
                        obscureText: !_lihatSandi,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => _hapusErrorServer(),
                        decoration: InputDecoration(
                          labelText: 'Kata sandi *',
                          helperText: 'Minimal 8 karakter',
                          prefixIcon: const Icon(Icons.key_outlined),
                          suffixIcon: IconButton(
                            tooltip: _lihatSandi ? 'Sembunyikan' : 'Tampilkan',
                            onPressed: () => setState(() => _lihatSandi = !_lihatSandi),
                            icon: Icon(
                              _lihatSandi ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            ),
                          ),
                          errorText: widget.vm.kesalahanUntuk('kata_sandi'),
                        ),
                        validator: _cekSandi,
                      ),
                      TextFormField(
                        controller: _konfirmasi,
                        enabled: !sibuk,
                        obscureText: !_lihatSandi,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _simpan(),
                        decoration: const InputDecoration(
                          labelText: 'Ulangi kata sandi *',
                          prefixIcon: Icon(Icons.key_outlined),
                        ),
                        validator: _cekKonfirmasi,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.s6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: sibuk ? null : () => kembaliAtauKeDaftar(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: AppSpacing.s3),
                  FilledButton.icon(
                    onPressed: sibuk ? null : _simpan,
                    icon: sibuk
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(sibuk ? 'Menyimpan...' : widget.labelSimpan),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Dua kolom di layar lebar, satu kolom di layar sempit.
  Widget _dua(BuildContext context, Widget kiri, Widget kanan) {
    if (context.isMobile) {
      return Column(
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
  }
}

/// Kartu pengelompok field dengan judul dan ikon.
class _Bagian extends StatelessWidget {
  final String judul;
  final IconData ikon;
  final List<Widget> anak;

  const _Bagian({required this.judul, required this.ikon, required this.anak});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(ikon, size: 20, color: tema.colorScheme.primary),
                const SizedBox(width: AppSpacing.s2),
                Text(judul, style: tema.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            ...anak,
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// HALAMAN: TAMBAH PENGGUNA
// =============================================================================

class AdminPenggunaCreate extends StatefulWidget {
  const AdminPenggunaCreate({super.key});

  @override
  State<AdminPenggunaCreate> createState() => _AdminPenggunaCreateState();
}

class _AdminPenggunaCreateState extends State<AdminPenggunaCreate> {
  final PenggunaViewModel _vm = PenggunaViewModel();

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _simpan(Map<String, dynamic> data) async {
    final bool ok = await _vm.tambah(data);
    if (!mounted) return;

    if (ok) {
      Notifier.sukses(context, 'Pengguna berhasil ditambahkan.');
      kembaliAtauKeDaftar(context, true);
      return;
    }
    // Kesalahan validasi (422) sudah tampil di bawah kolomnya masing-masing.
    if (_vm.error?.validasiGagal != true) {
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal menyimpan pengguna.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AppContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PenggunaPageHeader(
              judul: 'Tambah Pengguna',
              subjudul: 'Buat akun baru untuk admin, bidan, staf, atau pemilik klinik.',
              tampilkanKembali: true,
            ),
            const SizedBox(height: AppSpacing.s6),
            PenggunaForm(
              vm: _vm,
              labelSimpan: 'Simpan',
              onSimpan: _simpan,
            ),
          ],
        ),
      ),
    );
  }
}