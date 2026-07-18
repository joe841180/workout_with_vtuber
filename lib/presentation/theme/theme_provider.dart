import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'app_theme.dart';

/// The selected theme id, persisted to SharedPreferences. On first launch it
/// defaults to light/dark based on the system brightness.
class SelectedThemeNotifier extends Notifier<String> {
  static const _key = 'selected_theme_id';

  @override
  String build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final stored = prefs.getString(_key);
    if (stored != null && themeRegistry.any((t) => t.id == stored)) {
      return stored;
    }
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    return brightness == Brightness.dark
        ? kDefaultThemeIdDark
        : kDefaultThemeIdLight;
  }

  /// Select a theme. Locked (pending) themes are ignored.
  Future<void> select(String id) async {
    if (themeById(id).locked) return;
    await ref.read(sharedPreferencesProvider).setString(_key, id);
    state = id;
  }
}

final selectedThemeIdProvider =
    NotifierProvider<SelectedThemeNotifier, String>(SelectedThemeNotifier.new);

/// The resolved current theme definition.
final currentThemeProvider = Provider<AppThemeDef>(
  (ref) => themeById(ref.watch(selectedThemeIdProvider)),
);
