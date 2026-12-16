import 'package:flutter/foundation.dart';

import '../storage/local_cache.dart';
import 'app_strings.dart';

/// Reactive controller holding the active [AppLocale] (`EN | AM | AO`).
class LocaleController extends ChangeNotifier {
  AppLocale _locale;
  final LocalCache? _cache;

  LocaleController({
    AppLocale initialLocale = AppLocale.en,
    LocalCache? cache,
  })  : _locale = initialLocale,
        _cache = cache;

  factory LocaleController.fromCache(LocalCache cache) {
    return LocaleController(
      initialLocale: AppLocale.fromCode(cache.getPreferredLang()),
      cache: cache,
    );
  }

  AppLocale get locale => _locale;

  AppStrings get strings => AppStrings(_locale);

  Future<void> setLocale(AppLocale next) async {
    if (_locale == next) return;
    _locale = next;
    notifyListeners();
    await _cache?.setPreferredLang(next.code);
  }

  Future<void> cycleLocale() {
    switch (_locale) {
      case AppLocale.en:
        return setLocale(AppLocale.am);
      case AppLocale.am:
        return setLocale(AppLocale.ao);
      case AppLocale.ao:
        return setLocale(AppLocale.en);
    }
  }
}
