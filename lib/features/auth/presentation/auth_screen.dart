import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/entry_state.dart';
import '../../../app/theme/aervia_theme.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/buttons.dart';
import '../../../core/design/destination_landscape.dart';
import '../../../core/design/fields.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/feedback.dart';
import '../domain/session_repository.dart';

enum AuthPage { login, register, forgot, reset }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen(this.page, {super.key});
  final AuthPage page;
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final form = GlobalKey<FormState>(),
      email = TextEditingController(),
      name = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController(),
      phone = TextEditingController(),
      code = TextEditingController();
  bool byPhone = false, resendReady = false, showLoginForm = false;
  int resendSeconds = 0;
  String? challenge;
  Timer? resendTimer;
  String? normalizedPhone() {
    final digits = phone.text.trim().replaceAll(RegExp(r'[ ()-]'), '');
    final value = digits.startsWith('08')
        ? digits.replaceFirst('0', '+62')
        : digits;
    return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value) ? value : null;
  }

  void chooseMethod(bool usePhone) {
    FocusManager.instance.primaryFocus?.unfocus();
    resendTimer?.cancel();
    setState(() {
      byPhone = usePhone;
      challenge = null;
      resendReady = false;
      success = false;
      message = null;
      code.clear();
    });
  }

  bool busy = false, success = false;
  String? message;
  @override
  void dispose() {
    resendTimer?.cancel();
    for (final c in [email, name, password, confirm, phone, code]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get newPassword =>
      widget.page == AuthPage.register || widget.page == AuthPage.reset;
  Future<void> submit({bool resend = false}) async {
    if (busy ||
        (resend && !resendReady) ||
        (!resend && !form.currentState!.validate())) {
      return;
    }
    final account = ref.read(entryProvider).account;
    if (account == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      message = null;
      success = false;
    });
    try {
      final address = email.text.trim();
      String? notice;
      if (byPhone) {
        final number = challenge ?? normalizedPhone()!;
        if (challenge == null || resend) {
          await account.requestPhoneCode(
            number,
            registrationName: widget.page == AuthPage.register
                ? name.text.trim()
                : null,
          );
          if (!mounted) return;
          setState(() {
            challenge = number;
            resendSeconds = 60;
            resendReady = false;
            code.clear();
          });
          resendTimer?.cancel();
          resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (mounted) {
              setState(() {
                resendSeconds = (60 - timer.tick).clamp(0, 60);
                resendReady = resendSeconds == 0;
              });
            }
            if (resendReady) timer.cancel();
          });
        } else {
          await account.verifyPhoneCode(number, code.text.trim());
        }
        return;
      }
      switch (widget.page) {
        case AuthPage.login:
          await account.signIn(address, password.text);
        case AuthPage.register:
          if (await account.register(
            name.text.trim(),
            address,
            password.text,
          )) {
            notice =
                'Periksa email untuk mengonfirmasi pendaftaran, lalu masuk.';
          }
        case AuthPage.forgot:
          await account.requestReset(address);
          notice = 'Jika alamat ini terdaftar, petunjuk pemulihan akan dikirim melalui email.';
        case AuthPage.reset:
          await account.changePassword(password.text);
      }
      if (mounted && notice != null) {
        password.clear();
        confirm.clear();
        setState(() {
          success = true;
          message = notice;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => message = e is AccountFailure
              ? e.message
              : 'Koneksi belum tersedia. Coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = ref.watch(entryProvider);
    final login = widget.page == AuthPage.login;
    if (login && !showLoginForm) {
      return _Welcome(
        onMethod: (phone) {
          chooseMethod(phone);
          setState(() => showLoginForm = true);
        },
        googleBusy: busy,
        googleError: message,
        onGoogle: entry.account?.googleAvailable == true
            ? () async {
                if (busy) return;
                setState(() {
                  busy = true;
                  message = null;
                });
                try {
                  await entry.account!.startGoogle();
                } catch (e) {
                  if (mounted) {
                    setState(
                      () => message = e is AccountFailure
                          ? e.message
                          : 'Google tidak dapat dibuka. Silakan coba lagi.',
                    );
                  }
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              }
            : null,
        onRegister: () => context.push('/register'),
        enterDemo: entry.demo ? entry.enterDemo : null,
      );
    }
    final title = switch (widget.page) {
      AuthPage.login =>
        byPhone ? 'Masuk dengan nomor HP' : 'Masuk dengan email',
      AuthPage.register => 'Buat akun',
      AuthPage.forgot => 'Lupa kata sandi?',
      AuthPage.reset => 'Kata sandi baru',
    };
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            padding: EdgeInsets.zero,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Stack(
                children: [
                  DestinationLandscape(
                    height: MediaQuery.viewInsetsOf(context).bottom > 0
                        ? 72
                        : 132,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Aervia',
                          style: context.type.titleLarge!.copyWith(
                            color: Aviation.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 18,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(GeometryTokens.sheet),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                ),
                child: Form(
                  key: form,
                  child: AutofillGroup(
                    child: DesignColumn(
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: context.type.headlineMedium,
                          ),
                        ),
                        Text(
                          entry.demo
                              ? 'Akses akun belum tersedia di versi pratinjau ini.'
                              : switch (widget.page) {
                                  AuthPage.login =>
                                    'Masuk untuk merencanakan perjalananmu.',
                                  AuthPage.register =>
                                    byPhone
                                        ? 'Daftar dengan nomor ponsel yang bisa menerima SMS.'
                                        : 'Gunakan email yang bisa kamu akses.',
                                  AuthPage.forgot => 'Kami akan mengirim tautan pemulihan ke emailmu.',
                                  AuthPage.reset =>
                                    'Gunakan minimal 8 karakter.',
                                },
                          style: context.type.bodyMedium!.copyWith(
                            color: context.ink.muted,
                          ),
                        ),
                        if (login || widget.page == AuthPage.register)
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final usePhone in [false, true])
                                ChoiceChip(
                                  avatar: Icon(
                                    usePhone
                                        ? Icons.phone_iphone_rounded
                                        : Icons.alternate_email,
                                    size: 18,
                                  ),
                                  label: Text(usePhone ? 'Nomor HP' : 'Email'),
                                  selected: byPhone == usePhone,
                                  onSelected: busy
                                      ? null
                                      : (_) {
                                          if (byPhone != usePhone) {
                                            chooseMethod(usePhone);
                                          }
                                        },
                                ),
                            ],
                          ),
                        if (entry.demo) ...[
                          Text(
                            byPhone
                                ? 'Verifikasi SMS tersedia saat layanan akun terhubung.'
                                : 'Masuk dan daftar dengan email tersedia saat layanan akun terhubung.',
                            style: context.type.bodySmall?.copyWith(
                              color: context.ink.muted,
                            ),
                          ),
                          AerviaButton(
                            'Masuk ke demo lokal',
                            onPressed: entry.enterDemo,
                            icon: Icons.arrow_forward_rounded,
                          ),
                        ] else if (!success) ...[
                          if (widget.page == AuthPage.register &&
                              challenge == null)
                            AerviaField(
                              label: 'Nama lengkap',
                              controller: name,
                              enabled: !busy,
                              autofillHints: const [AutofillHints.name],
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Masukkan nama lengkap.'
                                  : null,
                            ),
                          if (byPhone && challenge == null)
                            AerviaField(
                              key: const ValueKey('account-phone'),
                              label: 'Nomor ponsel',
                              controller: phone,
                              enabled: !busy,
                              keyboardType: TextInputType.phone,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              validator: (_) => normalizedPhone() == null
                                  ? 'Gunakan 08… atau nomor dengan kode negara (+62…).'
                                  : null,
                            ),
                          if (byPhone && challenge != null) ...[
                            Text('Masukkan kode SMS untuk $challenge.'),
                            AerviaField(
                              key: const ValueKey('account-code'),
                              label: 'Kode SMS',
                              controller: code,
                              enabled: !busy,
                              keyboardType: TextInputType.number,
                              autofillHints: const [AutofillHints.oneTimeCode],
                              validator: (v) =>
                                  RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
                                  ? null
                                  : 'Masukkan 6 digit kode SMS.',
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => chooseMethod(true),
                                  child: const Text('Ubah nomor'),
                                ),
                                TextButton(
                                  onPressed: busy || !resendReady
                                      ? null
                                      : () => submit(resend: true),
                                  child: Text(
                                    resendReady
                                        ? 'Kirim ulang kode'
                                        : 'Kirim ulang dalam $resendSeconds dtk',
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (!byPhone && widget.page != AuthPage.reset)
                            AerviaField(
                              label: 'Email',
                              controller: email,
                              enabled: !busy,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              validator: (v) =>
                                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                      .hasMatch(v?.trim() ?? '')
                                  ? null
                                  : 'Masukkan alamat email yang valid.',
                            ),
                          if (!byPhone && widget.page != AuthPage.forgot)
                            AerviaField(
                              label: 'Kata sandi',
                              kind: FieldKind.password,
                              controller: password,
                              enabled: !busy,
                              autofillHints: [
                                newPassword
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Masukkan kata sandi.'
                                  : newPassword && v.length < 8
                                  ? 'Gunakan minimal 8 karakter.'
                                  : null,
                            ),
                          if (!byPhone && newPassword)
                            AerviaField(
                              label: 'Konfirmasi kata sandi',
                              kind: FieldKind.password,
                              controller: confirm,
                              enabled: !busy,
                              validator: (v) =>
                                  v != password.text || v == null || v.isEmpty
                                  ? 'Kata sandi belum cocok.'
                                  : null,
                            ),
                          if (login && !byPhone)
                            Align(
                              alignment: Alignment.centerRight,
                              child: AerviaButton(
                                'Lupa kata sandi?',
                                kind: ButtonKind.text,
                                onPressed: busy
                                    ? null
                                    : () => context.push('/forgot'),
                              ),
                            ),
                          AerviaButton(
                            byPhone
                                ? (challenge == null
                                      ? 'Kirim kode SMS'
                                      : 'Verifikasi kode')
                                : switch (widget.page) {
                                    AuthPage.login => 'Masuk',
                                    AuthPage.register => 'Daftar',
                                    AuthPage.forgot => 'Kirim tautan',
                                    AuthPage.reset => 'Simpan kata sandi',
                                  },
                            onPressed: submit,
                            loading: busy,
                          ),
                        ],
                        if (message != null)
                          Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: success
                                    ? context.ink.tint
                                    : context.colors.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    success
                                        ? Icons.mark_email_read_outlined
                                        : Icons.error_outline,
                                    size: 20,
                                    color: success
                                        ? context.ink.info
                                        : context.colors.onErrorContainer,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      message!,
                                      style: context.type.bodyMedium!.copyWith(
                                        color: success
                                            ? context.colors.onSurface
                                            : context.colors.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (login)
                          TextButton.icon(
                            onPressed: busy
                                ? null
                                : () => setState(() => showLoginForm = false),
                            icon: const Icon(Icons.west),
                            label: const Text('Pilihan masuk'),
                          ),
                        if (login)
                          AerviaButton(
                            'Buat akun',
                            kind: ButtonKind.outlined,
                            onPressed: busy
                                ? null
                                : () => context.push('/register'),
                          )
                        else if (widget.page != AuthPage.reset)
                          AerviaButton(
                            'Kembali masuk',
                            kind: ButtonKind.text,
                            onPressed: busy ? null : () => context.go('/login'),
                          ),
                        if (widget.page == AuthPage.reset)
                          AerviaButton(
                            'Keluar',
                            kind: ButtonKind.text,
                            onPressed: busy
                                ? null
                                : () async {
                                    try {
                                      await entry.leave();
                                    } catch (_) {
                                      if (mounted) {
                                        setState(
                                          () => message =
                                              'Gagal keluar. Coba lagi.',
                                        );
                                      }
                                    }
                                  },
                          ),
                      ],
                    ),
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

class _Welcome extends StatelessWidget {
  const _Welcome({
    this.onGoogle,
    required this.googleBusy,
    this.googleError,
    required this.onMethod,
    required this.onRegister,
    required this.enterDemo,
  });
  final VoidCallback? onGoogle;
  final String? googleError;
  final bool googleBusy;
  final ValueChanged<bool> onMethod;
  final VoidCallback onRegister;
  final VoidCallback? enterDemo;
  @override
  Widget build(BuildContext context) {
    final surface = context.colors.surface;
    return Scaffold(
      backgroundColor: surface,
      body: ContentWidth(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height:
                        MediaQuery.sizeOf(context).height *
                        (MediaQuery.textScalerOf(context).scale(1) > 1.4
                            ? .23
                            : .46),
                    child: Image.asset(
                      'assets/editorial/wing.jpg',
                      fit: BoxFit.cover,
                      alignment: const Alignment(-.4, .1),
                      excludeFromSemantics: true,
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .76, 1],
                          colors: [
                            const Color(0x4410213b),
                            Colors.transparent,
                            surface,
                          ],
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Aervia',
                        style: context.type.headlineSmall!.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Selamat datang',
                        style: context.type.labelLarge!.copyWith(
                          color: context.ink.info,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Siap untuk terbang?',
                        style: context.type.headlineLarge!.copyWith(
                          fontSize:
                              MediaQuery.sizeOf(context).width <= 360 &&
                                  MediaQuery.textScalerOf(context).scale(1) >
                                      1.4
                              ? context.type.headlineMedium!.fontSize
                              : null,
                          letterSpacing: -1.6,
                          fontWeight: FontWeight.w700,
                          height: 1.14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Masuk untuk merencanakan penerbangan dan menyimpan tiketmu.',
                        style: context.type.bodyMedium!.copyWith(
                          color: context.ink.muted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      AerviaButton(
                        'Lanjut dengan email',
                        icon: Icons.alternate_email,
                        onPressed: () => onMethod(false),
                      ),
                      const SizedBox(height: 8),
                      AerviaButton(
                        'Lanjut dengan nomor HP',
                        kind: ButtonKind.outlined,
                        icon: Icons.phone_iphone,
                        onPressed: () => onMethod(true),
                      ),
                      const SizedBox(height: 8),
                      AerviaButton(
                        onGoogle == null
                            ? 'Google · Belum tersedia'
                            : 'Lanjut dengan Google',
                        loading: googleBusy,
                        kind: ButtonKind.outlined,
                        icon: Icons.account_circle_outlined,
                        onPressed:
                            onGoogle ??
                            () => showAerviaSheet<void>(
                              context,
                              title: 'Masuk dengan Google',
                              builder: (sheet) => DesignColumn(
                                gap: 16,
                                children: [
                                  const Text(
                                    'Google belum tersedia di Aervia. Kamu bisa memilih metode masuk lain.',
                                  ),
                                  AerviaButton(
                                    'Kembali ke pilihan masuk',
                                    onPressed: () => Navigator.pop(sheet),
                                  ),
                                ],
                              ),
                            ),
                      ),
                      if (googleError != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            googleError!,
                            style: TextStyle(color: context.colors.error),
                          ),
                        ),
                      const Spacer(),
                      TextButton(
                        onPressed: onRegister,
                        child: const Text('Buat akun'),
                      ),
                      if (enterDemo != null)
                        TextButton(
                          onPressed: enterDemo,
                          child: const Text('Masuk ke demo lokal'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
