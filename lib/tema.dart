import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Escuro por padrão. A escolha fica guardada no aparelho.
class ControleTema extends ValueNotifier<ThemeMode> {
  ControleTema(this._prefs)
    : super(
        _prefs.getString(_chave) == 'claro' ? ThemeMode.light : ThemeMode.dark,
      );

  static const _chave = 'tema';
  final SharedPreferences _prefs;

  bool get escuro => value == ThemeMode.dark;

  Future<void> alternar() async {
    value = escuro ? ThemeMode.light : ThemeMode.dark;
    await _prefs.setString(_chave, escuro ? 'escuro' : 'claro');
  }
}

const _escuro = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFF2C230),
  onPrimary: Color(0xFF3B2F00),
  primaryContainer: Color(0xFF574500),
  onPrimaryContainer: Color(0xFFFFE08A),
  secondary: Color(0xFFBFC7CF),
  onSecondary: Color(0xFF2A3036),
  secondaryContainer: Color(0xFF574500),
  onSecondaryContainer: Color(0xFFFFE08A),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF5C1A16),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF121416),
  onSurface: Color(0xFFE4E6E9),
  onSurfaceVariant: Color(0xFFB3BAC2),
  surfaceContainerLow: Color(0xFF1B1E21),
  surfaceContainer: Color(0xFF22262A),
  surfaceContainerHigh: Color(0xFF272B30),
  surfaceContainerHighest: Color(0xFF2C3136),
  outline: Color(0xFF7F8891),
  outlineVariant: Color(0xFF3B4147),
);

const _claro = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF725C00),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFFFE08A),
  onPrimaryContainer: Color(0xFF231B00),
  secondary: Color(0xFF545C64),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFFFE08A),
  onSecondaryContainer: Color(0xFF231B00),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFF9DEDC),
  onErrorContainer: Color(0xFF410E0B),
  surface: Color(0xFFFAFAF8),
  onSurface: Color(0xFF1A1C1E),
  onSurfaceVariant: Color(0xFF454B51),
  surfaceContainerLow: Color(0xFFF2F3F3),
  surfaceContainer: Color(0xFFEAECED),
  surfaceContainerHigh: Color(0xFFE5E8E9),
  surfaceContainerHighest: Color(0xFFE0E3E5),
  outline: Color(0xFF6B7279),
  outlineVariant: Color(0xFFC7CCD1),
);

ThemeData criarTema(Brightness b) {
  final c = b == Brightness.dark ? _escuro : _claro;
  return ThemeData(
    colorScheme: c,
    scaffoldBackgroundColor: c.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: c.surface,
      foregroundColor: c.onSurface,
      scrolledUnderElevation: 0,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceContainerHighest,
    ),
  );
}
