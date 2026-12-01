import 'package:flutter/material.dart';

import '../../../app_theme.dart';
import '../../../view_models/admin/pengguna_view_model.dart';
import '../../partials/notifier.dart';
import 'create.dart';

/// Halaman ubah pengguna.
/// Berisi: form data diri & peran, kartu status akun, dan kartu reset kata sandi.
class AdminPenggunaEdit extends StatefulWidget {
  final String id;
  const AdminPenggunaEdit({super.key, required this.id});

  @override
  State<AdminPenggunaEdit> createState() => _AdminPenggunaEditState();
}

class _AdminPenggunaEditState extends State<AdminPenggunaEdit> {
  final PenggunaViewModel _vm = PenggunaViewModel();

  @override
  void initState() {
    super.initState();
    _vm.muatDetail(widget.id);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _simpan(Map<String, dynamic> data) async {
    final bool ok = await _vm.ubah(widget.id, data);
    if (!mounted) return;

    if (ok) {
      Notifier.sukses(context, 'Data pengguna berhasil diperbarui.');
      kembaliAtauKeDaftar(context, true);
      return;
    }
    if (_vm.error?.validasiGagal != true) {
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal memperbarui pengguna.');
    }
  }

  Future<void> _ubahStatus(bool aktifBaru) async {
    final nama = _vm.detail?.nama ?? 'pengguna ini';
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(aktifBaru ? 'Aktifkan akun?' : 'Nonaktifkan akun?'),
        content: Text(
          aktifBaru
              ? '$nama akan dapat login kembali.'
              : '$nama tidak akan bisa login sampai akunnya diaktifkan lagi.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(aktifBaru ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;

    final bool ok = await _vm.setAktif(widget.id, aktifBaru);
    if (!mounted) return;
    if (ok) {
      Notifier.sukses(context, aktifBaru ? 'Akun diaktifkan.' : 'Akun dinonaktifkan.');
    } else {
      Notifier.gagal(context, _vm.pesanError ?? 'Gagal mengubah status akun.');
    }
  }

  Future<void> _resetSandi() async {
    final bool? berhasil = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DialogResetSandi(vm: _vm, id: widget.id),
    );
    if (berhasil == true && mounted) {
      Notifier.sukses(context, 'Kata sandi berhasil direset.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: AppContainer(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final pengguna = _vm.detail;

            Widget isi;
            if (pengguna == null && _vm.sedangMemuat) {
              isi = const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.s12),
                child: Center(child: CircularProgressIndicator()),
              );
            } else if (pengguna == null) {
              isi = _KeadaanGagal(
                pesan: _vm.pesanError ?? 'Data pengguna tidak dapat dimuat.',
                onCobaLagi: () => _vm.muatDetail(widget.id),
              );
            } else {
              isi = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PenggunaForm(
                    key: ValueKey('form-${pengguna.id}'),
                    vm: _vm,
                    awal: pengguna,
                    labelSimpan: 'Simpan perubahan',
                    onSimpan: _simpan,
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  _KartuStatus(
                    aktif: pengguna.aktif,
                    sibuk: _vm.sedangMenyimpan,
                    onUbah: _ubahStatus,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  _KartuResetSandi(
                    sibuk: _vm.sedangMenyimpan,
                    onReset: _resetSandi,
                  ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PenggunaPageHeader(
                  judul: 'Ubah Pengguna',
                  subjudul: pengguna == null ? null : '@${pengguna.username}',
                  tampilkanKembali: true,
                ),
                const SizedBox(height: AppSpacing.s6),
                isi,
              ],
            );
          },
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------

class _KartuStatus extends StatelessWidget {
  final bool aktif;
  final bool sibuk;
  final ValueChanged<bool> onUbah;

  const _KartuStatus({required this.aktif, required this.sibuk, required this.onUbah});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Row(
          children: [
            Icon(Icons.toggle_on_outlined, color: tema.colorScheme.primary),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Status akun', style: tema.textTheme.titleMedium),
                      const SizedBox(width: AppSpacing.s2),
                      PenggunaStatusBadge(aktif: aktif),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    'Berlaku langsung, tidak perlu menekan "Simpan perubahan".',
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(
              value: aktif,
              onChanged: sibuk ? null : onUbah,
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuResetSandi extends StatelessWidget {
  final bool sibuk;
  final VoidCallback onReset;

  const _KartuResetSandi({required this.sibuk, required this.onReset});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Row(
          children: [
            Icon(Icons.lock_reset, color: tema.colorScheme.primary),
            const SizedBox(width: AppSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reset kata sandi', style: tema.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    'Buat kata sandi baru jika pengguna lupa. Sampaikan kata sandi baru secara langsung.',
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.s3),
            OutlinedButton(
              onPressed: sibuk ? null : onReset,
              child: const Text('Reset'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeadaanGagal extends StatelessWidget {
  final String pesan;
  final VoidCallback onCobaLagi;

  const _KeadaanGagal({required this.pesan, required this.onCobaLagi});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s8),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.danger),
            const SizedBox(height: AppSpacing.s3),
            Text(pesan, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.s4),
            FilledButton.icon(
              onPressed: onCobaLagi,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DIALOG RESET KATA SANDI
// -----------------------------------------------------------------------------

class _DialogResetSandi extends StatefulWidget {
  final PenggunaViewModel vm;
  final String id;

  const _DialogResetSandi({required this.vm, required this.id});

  @override
  State<_DialogResetSandi> createState() => _DialogResetSandiState();
}

class _DialogResetSandiState extends State<_DialogResetSandi> {
  final GlobalKey<FormState> _kunci = GlobalKey<FormState>();
  final TextEditingController _baru = TextEditingController();
  final TextEditingController _ulang = TextEditingController();
  bool _lihat = false;
  bool _mengirim = false;
  String? _pesanServer;

  @override
  void dispose() {
    _baru.dispose();
    _ulang.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!(_kunci.currentState?.validate() ?? false)) return;

    setState(() {
      _mengirim = true;
      _pesanServer = null;
    });

    final bool ok = await widget.vm.resetPassword(widget.id, _baru.text);
    if (!mounted) return;

    if (ok) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _mengirim = false;
      _pesanServer = widget.vm.kesalahanUntuk('kata_sandi') ??
          widget.vm.pesanError ??
          'Gagal mereset kata sandi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset kata sandi'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _kunci,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _baru,
                enabled: !_mengirim,
                obscureText: !_lihat,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Kata sandi baru',
                  helperText: 'Minimal 8 karakter',
                  suffixIcon: IconButton(
                    tooltip: _lihat ? 'Sembunyikan' : 'Tampilkan',
                    onPressed: () => setState(() => _lihat = !_lihat),
                    icon: Icon(_lihat ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  ),
                ),
                validator: (v) {
                  if ((v ?? '').length < 8) return 'Kata sandi minimal 8 karakter.';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.s3),
              TextFormField(
                controller: _ulang,
                enabled: !_mengirim,
                obscureText: !_lihat,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _kirim(),
                decoration: const InputDecoration(labelText: 'Ulangi kata sandi baru'),
                validator: (v) => v != _baru.text ? 'Konfirmasi tidak sama.' : null,
              ),
              if (_pesanServer != null) ...[
                const SizedBox(height: AppSpacing.s3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                    const SizedBox(width: AppSpacing.s2),
                    Expanded(
                      child: Text(
                        _pesanServer!,
                        style: const TextStyle(color: AppColors.danger, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _mengirim ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _mengirim ? null : _kirim,
          child: _mengirim
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Reset'),
        ),
      ],
    );
  }
}