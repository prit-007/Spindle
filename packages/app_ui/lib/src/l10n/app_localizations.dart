import 'package:flutter/widgets.dart';

/// Localizations for the Music Player app.
///
/// English is the default and fully reviewed locale. Hindi (`hi`) and
/// Gujarati (`gu`) are machine-assisted initial drafts marked
/// `TODO(review)` and are not shipped in release builds until reviewed.
final class AppLocalizations {
  const AppLocalizations(this.localeName);

  static final AppLocalizations _en = AppLocalizations('en');
  static final AppLocalizations _hi = AppLocalizations('hi');
  static final AppLocalizations _gu = AppLocalizations('gu');

  static final Map<String, AppLocalizations> _localizedValues =
      <String, AppLocalizations>{'en': _en, 'hi': _hi, 'gu': _gu};

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// The list of supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('gu'),
  ];

  // English strings
  String get appTitle => 'Music Player';
  String get navHome => 'Home';
  String get navLibrary => 'Library';
  String get navSearch => 'Search';
  String get navSettings => 'Settings';
  String get navRadio => 'Radio';
  String get navPlugins => 'Plugins';
  String get offlineLocalOnly => 'Offline. Showing local music.';
  String get privacyTurnOffAll => 'Turn off all network features';
  String get reduceMotion => 'Reduce motion';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (supported) => supported.languageCode == locale.languageCode,
  );

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations._localizedValues[locale.languageCode] ??
        AppLocalizations._en;
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
