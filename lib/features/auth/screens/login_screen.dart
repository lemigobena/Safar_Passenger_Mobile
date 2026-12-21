import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/wavy_header.dart';
import '../services/auth_service.dart';
import '../widgets/login_lockout_view.dart';
import 'register_screen.dart';

/// Unified `01 Login` ↔ `02 Register` auth screen that smoothly morphs
/// between Sign in and Sign up in place while keeping the wavy `#0F5C53`
/// hero header, brand bar, and language switcher anchored.
class LoginScreen extends StatefulWidget {
  final AuthService? authService;
  final LocaleController localeController;
  final ValueChanged<AuthSession> onAuthenticated;
  final String? initialPhone;
  final VoidCallback? onDialUssd;
  final DateTime? initialLockedUntil;
  final bool initialSignUp;

  const LoginScreen({
    super.key,
    required this.authService,
    required this.localeController,
    required this.onAuthenticated,
    this.initialPhone,
    this.onDialUssd,
    this.initialLockedUntil,
    this.initialSignUp = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late bool _isSignUp;
  final TextEditingController _nameCtrl = TextEditingController();
  late final TextEditingController _phoneCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;
  bool _isLoading = false;
  String? _errorMessage;
  int _localFailedAttempts = 0;
  DateTime? _lockedUntil;

  static const Duration _morphDuration = Duration(milliseconds: 420);
  static const Curve _morphCurve = Curves.easeInOutCubic;

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.initialSignUp;
    final savedPhone =
        widget.initialPhone ?? widget.authService?.cache?.getRememberedPhone();
    _phoneCtrl = TextEditingController(
      text: AuthService.toLocalDigits(savedPhone),
    );
    _lockedUntil = widget.initialLockedUntil;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _toggleMode(bool toSignUp) {
    if (_isSignUp == toSignUp || _isLoading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSignUp = toSignUp;
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    final s = widget.localeController.strings;
    FocusScope.of(context).unfocus();

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (_isSignUp && name.length < 2) {
      setState(() => _errorMessage = s.requiredNameError);
      return;
    }
    if (!AuthService.isValidEthiopianPhone(phone)) {
      setState(() => _errorMessage = s.invalidPhoneError);
      return;
    }
    if (_isSignUp ? password.length < 8 : password.isEmpty) {
      setState(() => _errorMessage = s.invalidPasswordError);
      return;
    }

    final service = widget.authService;
    if (service == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final session = _isSignUp
          ? await service.register(
              name: name,
              phone: phone,
              password: password,
              preferredLang: widget.localeController.locale.code,
            )
          : await service.login(
              phone: phone,
              password: password,
              rememberMe: _rememberMe,
            );
      _localFailedAttempts = 0;
      if (!mounted) return;
      widget.onAuthenticated(session);
    } on LockoutException catch (e) {
      final rawLockedUntil = e.details?['lockedUntil'] as String?;
      final parsedUntil =
          rawLockedUntil != null ? DateTime.tryParse(rawLockedUntil) : null;
      final fallbackUntil = DateTime.now().add(
        e.retryAfter ?? AppConfig.loginLockoutDuration,
      );
      if (!mounted) return;
      setState(() {
        _lockedUntil = parsedUntil ?? fallbackUntil;
        _errorMessage = null;
      });
    } on UnauthorizedException catch (e) {
      _localFailedAttempts += 1;
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showOtpPlaceholder() {
    final s = widget.localeController.strings;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.recoverViaSmsOtp,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'SMS OTP password recovery is coming soon once the Auth service enables OTP verification. Contact station support or dial *842# if you need immediate trip assistance.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.inkSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: s.close,
                variant: SafarButtonVariant.outlined,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _morphSlot({required bool visible, required Widget child}) {
    return AnimatedSize(
      duration: _morphDuration,
      curve: _morphCurve,
      alignment: Alignment.topCenter,
      child: visible
          ? TweenAnimationBuilder<double>(
              key: const ValueKey('slot-on'),
              duration: _morphDuration,
              curve: _morphCurve,
              tween: Tween<double>(begin: 0, end: 1),
              builder: (_, value, c) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, (1 - value) * -10),
                  child: c,
                ),
              ),
              child: child,
            )
          : const SizedBox.shrink(key: ValueKey('slot-off')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final locale = widget.localeController.locale;
        final s = widget.localeController.strings;

        final lockedUntil = _lockedUntil;
        if (lockedUntil != null && lockedUntil.isAfter(DateTime.now())) {
          return LoginLockoutView(
            lockedUntil: lockedUntil,
            failedAttempts: _localFailedAttempts >= AppConfig.maxLoginAttempts
                ? _localFailedAttempts
                : AppConfig.maxLoginAttempts,
            activeLocale: locale,
            onLocaleChanged: widget.localeController.setLocale,
            onLockoutExpired: () => setState(() => _lockedUntil = null),
            onRecoverOtp: _showOtpPlaceholder,
          );
        }

        return Scaffold(
          backgroundColor: AppTheme.surface,
          body: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Stationary wavy hero header — only the headline morphs!
                          WavyHeroHeader(
                            headline: _isSignUp ? s.signUpTitle : s.signInTitle,
                            activeLocale: locale,
                            onLocaleChanged: widget.localeController.setLocale,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedSwitcher(
                                  duration: _morphDuration,
                                  switchInCurve: _morphCurve,
                                  switchOutCurve: _morphCurve,
                                  transitionBuilder: (child, anim) =>
                                      FadeTransition(
                                    opacity: anim,
                                    child: SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.25),
                                        end: Offset.zero,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  ),
                                  child: Text(
                                    _isSignUp ? s.heyWelcome : s.welcomeBack,
                                    key: ValueKey(
                                      _isSignUp ? 'welcome-up' : 'welcome-in',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryTeal,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                if (_errorMessage != null) ...[
                                  _AuthErrorBanner(message: _errorMessage!),
                                  const SizedBox(height: 16),
                                ],
                                _morphSlot(
                                  visible: _isSignUp,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 18),
                                    child: _UnderlineTextField(
                                      label: s.fullName,
                                      icon: Icons.person_outline_rounded,
                                      hint: s.fullNameHint,
                                      controller: _nameCtrl,
                                    ),
                                  ),
                                ),
                                _UnderlinePhoneField(
                                  label: s.phoneNumber,
                                  controller: _phoneCtrl,
                                ),
                                _morphSlot(
                                  visible: _isSignUp,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 18),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.appLanguage,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.inkSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        LanguageSelectorCards(
                                          activeLocale: locale,
                                          onChanged:
                                              widget.localeController.setLocale,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                _UnderlinePasswordField(
                                  label: s.password,
                                  hint: _isSignUp
                                      ? s.passwordMinHint
                                      : s.enterPasswordHint,
                                  controller: _passwordCtrl,
                                  obscureText: _obscurePassword,
                                  onToggleObscure: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  onSubmitted: (_) => _submit(),
                                ),
                                _morphSlot(
                                  visible: !_isSignUp,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 8,
                                      children: [
                                        MouseRegion(
                                          cursor: SystemMouseCursors.click,
                                          child: InkWell(
                                            onTap: () => setState(
                                              () => _rememberMe = !_rememberMe,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child: Checkbox(
                                                    value: _rememberMe,
                                                    onChanged: (v) => setState(
                                                      () => _rememberMe =
                                                          v ?? true,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  s.rememberMe,
                                                  style: const TextStyle(
                                                    color:
                                                        AppTheme.inkSecondary,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        MouseRegion(
                                          cursor: SystemMouseCursors.click,
                                          child: TextButton(
                                            onPressed: _showOtpPlaceholder,
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 4,
                                              ),
                                            ),
                                            child: Text(
                                              s.otpReset,
                                              style: const TextStyle(
                                                color: AppTheme.primaryTeal,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PrimaryButton(
                                  label: _isSignUp
                                      ? s.createAccount
                                      : s.signInTitle,
                                  isLoading: _isLoading,
                                  onPressed: _submit,
                                ),
                                const SizedBox(height: 16),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      _isSignUp
                                          ? s.alreadyHaveAccount
                                          : s.noAccount,
                                      style: const TextStyle(
                                        color: AppTheme.inkSecondary,
                                        fontSize: 14,
                                      ),
                                    ),
                                    MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () => _toggleMode(!_isSignUp),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                            horizontal: 2,
                                          ),
                                          child: Text(
                                            _isSignUp
                                                ? s.signInTitle
                                                : s.signUpLink,
                                            style: const TextStyle(
                                              color: AppTheme.primaryTeal,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                              decoration:
                                                  TextDecoration.underline,
                                              decorationColor:
                                                  AppTheme.primaryTeal,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _morphSlot(
                            visible: !_isSignUp,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              decoration: const BoxDecoration(
                                color: AppTheme.canvasBg,
                                border: Border(
                                  top: BorderSide(color: AppTheme.borderSlate),
                                ),
                              ),
                              child: SafeArea(
                                top: false,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: InkWell(
                                    onTap: widget.onDialUssd,
                                    child: Text.rich(
                                      TextSpan(
                                        style: const TextStyle(
                                          color: AppTheme.inkSecondary,
                                          fontSize: 13.5,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: s.noInternetFooterPrefix,
                                          ),
                                          const TextSpan(
                                            text: AppConfig.ussdCode,
                                            style: TextStyle(
                                              color: AppTheme.primaryTeal,
                                              fontWeight: FontWeight.w800,
                                              decoration:
                                                  TextDecoration.underline,
                                              decorationColor:
                                                  AppTheme.primaryTeal,
                                            ),
                                          ),
                                          TextSpan(
                                            text: s.noInternetFooterSuffix,
                                          ),
                                        ],
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  final String message;

  const _AuthErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.dangerBg,
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
        border: Border.all(color: AppTheme.dangerInk.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.dangerInk,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.dangerInk,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnderlineTextField extends StatelessWidget {
  final String label;
  final IconData icon;
  final String hint;
  final TextEditingController controller;

  const _UnderlineTextField({
    required this.label,
    required this.icon,
    required this.hint,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: AppTheme.heightAuthInput,
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppTheme.borderSlate, width: 1.2),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.primaryTeal, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UnderlinePhoneField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _UnderlinePhoneField({
    required this.label,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: AppTheme.heightAuthInput,
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppTheme.borderSlate, width: 1.2),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.phone_outlined,
                color: AppTheme.primaryTeal,
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                '+251',
                style: AppTheme.tabular(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkPrimary,
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 1,
                height: 22,
                color: AppTheme.borderSlate,
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d\s+\-()]')),
                  ],
                  style: AppTheme.tabular(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: '911 234 567',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UnderlinePasswordField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final VoidCallback onToggleObscure;
  final ValueChanged<String>? onSubmitted;

  const _UnderlinePasswordField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.obscureText,
    required this.onToggleObscure,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: AppTheme.heightAuthInput,
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppTheme.borderSlate, width: 1.2),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                color: AppTheme.primaryTeal,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscureText,
                  textInputAction: TextInputAction.done,
                  onSubmitted: onSubmitted,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.inkPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              IconButton(
                tooltip: obscureText ? 'Show password' : 'Hide password',
                icon: Icon(
                  obscureText
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AppTheme.inkSecondary,
                  size: 20,
                ),
                onPressed: onToggleObscure,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
