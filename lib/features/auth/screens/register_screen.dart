import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/wavy_header.dart';
import '../services/auth_service.dart';

/// `Passenger / 02 Register` screen with `EN | አማ | AO` language selector cards.
class RegisterScreen extends StatefulWidget {
  final AuthService? authService;
  final LocaleController localeController;
  final ValueChanged<AuthSession> onAuthenticated;

  const RegisterScreen({
    super.key,
    required this.authService,
    required this.localeController,
    required this.onAuthenticated,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.localeController.strings;
    FocusScope.of(context).unfocus();

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (name.length < 2) {
      setState(() => _errorMessage = s.requiredNameError);
      return;
    }
    if (!AuthService.isValidEthiopianPhone(phone)) {
      setState(() => _errorMessage = s.invalidPhoneError);
      return;
    }
    if (password.length < 8) {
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
      final session = await service.register(
        name: name,
        phone: phone,
        password: password,
        preferredLang: widget.localeController.locale.code,
      );
      if (!mounted) return;
      widget.onAuthenticated(session);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final locale = widget.localeController.locale;
        final s = widget.localeController.strings;

        return Scaffold(
          backgroundColor: AppTheme.surface,
          body: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        WavyHeroHeader(
                          headline: s.signUpTitle,
                          activeLocale: locale,
                          onLocaleChanged: widget.localeController.setLocale,
                        ),
                        Expanded(
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    s.heyWelcome,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryTeal,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  if (_errorMessage != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.dangerBg,
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.radiusControl,
                                        ),
                                        border: Border.all(
                                          color: AppTheme.dangerInk
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          color: AppTheme.dangerInk,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  _RegisterUnderlineField(
                                    label: s.fullName,
                                    icon: Icons.person_outline_rounded,
                                    hint: s.fullNameHint,
                                    controller: _nameCtrl,
                                    textInputAction: TextInputAction.next,
                                  ),
                                  const SizedBox(height: 18),
                                  _RegisterPhoneField(
                                    label: s.phoneNumber,
                                    controller: _phoneCtrl,
                                  ),
                                  const SizedBox(height: 18),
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
                                    onChanged: widget.localeController.setLocale,
                                  ),
                                  const SizedBox(height: 18),
                                  _RegisterUnderlineField(
                                    label: s.password,
                                    icon: Icons.lock_outline_rounded,
                                    hint: s.passwordMinHint,
                                    controller: _passwordCtrl,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _submit(),
                                    trailing: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppTheme.inkSecondary,
                                        size: 20,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword = !_obscurePassword,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  const SizedBox(height: 24),
                                  PrimaryButton(
                                    label: s.createAccount,
                                    isLoading: _isLoading,
                                    onPressed: _submit,
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        s.alreadyHaveAccount,
                                        style: const TextStyle(
                                          color: AppTheme.inkSecondary,
                                          fontSize: 14,
                                        ),
                                      ),
                                      MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        child: GestureDetector(
                                          onTap: () => Navigator.of(context).maybePop(),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4),
                                            child: Text(
                                              s.signInTitle,
                                              style: const TextStyle(
                                                color: AppTheme.primaryTeal,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                decoration: TextDecoration.underline,
                                                decorationColor: AppTheme.primaryTeal,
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
                          ),
                        ),
                      ],
                    ),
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

/// Reusable 3-card `EN | አማ | AO` language selector matching `02 Register`
/// (also reused on `Profile` in `FE-143`).
class LanguageSelectorCards extends StatelessWidget {
  final AppLocale activeLocale;
  final ValueChanged<AppLocale> onChanged;

  const LanguageSelectorCards({
    super.key,
    required this.activeLocale,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(AppLocale.values.length, (i) {
        final item = AppLocale.values[i];
        final isSelected = item == activeLocale;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              right: i < AppLocale.values.length - 1 ? 8 : 0,
            ),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: item.englishName,
              child: InkWell(
                onTap: () => onChanged(item),
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                  decoration: BoxDecoration(
                    color: isSelected ? AppTheme.tealSoft : AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryTeal
                          : AppTheme.borderSlate,
                      width: isSelected ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.shortNative,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? AppTheme.primaryTeal
                              : AppTheme.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.englishName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? AppTheme.primaryTeal
                              : AppTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _RegisterUnderlineField extends StatelessWidget {
  final String label;
  final IconData icon;
  final String hint;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  const _RegisterUnderlineField({
    required this.label,
    required this.icon,
    required this.hint,
    required this.controller,
    this.obscureText = false,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.trailing,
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
                  obscureText: obscureText,
                  textInputAction: textInputAction,
                  onSubmitted: onSubmitted,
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
              ?trailing,
            ],
          ),
        ),
      ],
    );
  }
}

class _RegisterPhoneField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _RegisterPhoneField({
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
              const Icon(Icons.phone_outlined, color: AppTheme.primaryTeal, size: 20),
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
