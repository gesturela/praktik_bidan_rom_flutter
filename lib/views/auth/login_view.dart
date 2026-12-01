import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app_theme.dart';
import '../../view_models/auth/auth_view_model.dart';

/// Halaman login. Memakai Scaffold sendiri (tanpa layout peran).
///
/// Alur: pengguna mengisi form -> AuthViewModel.login() -> jika berhasil,
/// router otomatis memindahkan ke dashboard sesuai peran (tidak perlu
/// navigasi manual di sini).
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _sandiController = TextEditingController();
  final FocusNode _sandiFocus = FocusNode();

  bool _sembunyikanSandi = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _sandiController.dispose();
    _sandiFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // AKSI
  // ---------------------------------------------------------------------------

  Future<void> _masuk() async {
    final bool formValid = _formKey.currentState!.validate();
    if (formValid == false) {
      return;
    }

    FocusScope.of(context).unfocus(); // tutup keyboard

    // Jika berhasil, router yang memindahkan halaman.
    // Jika gagal, pesan error tampil lewat AuthViewModel.
    await context.read<AuthViewModel>().login(
          _usernameController.text.trim(),
          _sandiController.text,
        );
  }

  /// Saat pengguna mulai mengetik lagi, pesan error lama dihapus.
  void _saatMengetik(String _) {
    final auth = context.read<AuthViewModel>();
    if (auth.adaError) {
      auth.bersihkanError();
    }
  }

  // ---------------------------------------------------------------------------
  // TAMPILAN
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final tema = Theme.of(context);
    final bool sedangMasuk = auth.sedangMenyimpan;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s6),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ---- Judul
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: tema.colorScheme.primaryContainer,
                            foregroundColor: tema.colorScheme.onPrimaryContainer,
                            child: const Icon(
                              Icons.local_hospital_outlined,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s4),
                          Text(
                            'Praktik Bidan Rom',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.s1),
                          Text(
                            'Masuk untuk melanjutkan',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodyMedium?.copyWith(
                              color: tema.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s6),

                          // ---- Info: sesi berakhir
                          if (auth.sesiBerakhir) ...[
                            _KotakPesan(
                              ikon: Icons.info_outline,
                              warna: AppColors.info,
                              pesan:
                                  'Sesi Anda berakhir. Silakan masuk kembali.',
                            ),
                            const SizedBox(height: AppSpacing.s4),
                          ],

                          // ---- Username
                          TextFormField(
                            controller: _usernameController,
                            enabled: !sedangMasuk,
                            autofocus: true,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(50),
                            ],
                            decoration: InputDecoration(
                              labelText: 'Username',
                              prefixIcon: const Icon(Icons.person_outline),
                              errorText: auth.kesalahanUntuk('username'),
                            ),
                            onChanged: _saatMengetik,
                            onFieldSubmitted: (_) {
                              _sandiFocus.requestFocus();
                            },
                            validator: (nilai) {
                              if (nilai == null || nilai.trim().isEmpty) {
                                return 'Username wajib diisi';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.s4),

                          // ---- Kata sandi
                          TextFormField(
                            controller: _sandiController,
                            focusNode: _sandiFocus,
                            enabled: !sedangMasuk,
                            obscureText: _sembunyikanSandi,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            decoration: InputDecoration(
                              labelText: 'Kata sandi',
                              prefixIcon: const Icon(Icons.lock_outline),
                              errorText: auth.kesalahanUntuk('kata_sandi'),
                              suffixIcon: IconButton(
                                tooltip: _sembunyikanSandi
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                icon: Icon(
                                  _sembunyikanSandi
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _sembunyikanSandi = !_sembunyikanSandi;
                                  });
                                },
                              ),
                            ),
                            onChanged: _saatMengetik,
                            onFieldSubmitted: (_) => _masuk(),
                            validator: (nilai) {
                              if (nilai == null || nilai.isEmpty) {
                                return 'Kata sandi wajib diisi';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.s4),

                          // ---- Error dari server (salah sandi, akun nonaktif, dll.)
                          // Validasi per kolom (422) sudah tampil di bawah kolomnya.
                          if (auth.adaError && auth.error!.validasiGagal == false) ...[
                            _KotakPesan(
                              ikon: Icons.error_outline,
                              warna: AppColors.danger,
                              pesan: auth.pesanError!,
                            ),
                            const SizedBox(height: AppSpacing.s4),
                          ],

                          // ---- Tombol masuk
                          FilledButton(
                            onPressed: sedangMasuk ? null : _masuk,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: sedangMasuk
                                ? SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: tema.colorScheme.onPrimary,
                                    ),
                                  )
                                : const Text('Masuk'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KOTAK PESAN (info / error) di dalam form
// =============================================================================

class _KotakPesan extends StatelessWidget {
  final IconData ikon;
  final Color warna;
  final String pesan;

  const _KotakPesan({
    required this.ikon,
    required this.warna,
    required this.pesan,
  });

  @override
  Widget build(BuildContext context) {
    // liveRegion: pembaca layar otomatis membacakan pesan saat muncul.
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.s3),
        decoration: BoxDecoration(
          color: warna.withValues(alpha: 0.08),
          border: Border.all(color: warna),
          borderRadius: AppRadius.lgAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ikon, color: warna, size: 20),
            const SizedBox(width: AppSpacing.s2),
            Expanded(child: Text(pesan)),
          ],
        ),
      ),
    );
  }
}