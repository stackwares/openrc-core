import 'package:flutter_riverpod/legacy.dart';
import 'package:openrc/services/rc_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether Home, Revenue and the detail screens show sandbox and Test Store
/// purchases instead of live sales. Off by default; the choice is stored on
/// this device only.
final sandboxDataProvider = StateNotifierProvider<SandboxDataNotifier, bool>((
  ref,
) {
  return SandboxDataNotifier(ref.read(rcApiServiceProvider));
});

class SandboxDataNotifier extends StateNotifier<bool> {
  static const prefsKey = 'show_sandbox_data';

  final RcApiService _api;

  SandboxDataNotifier(this._api, {bool initial = false}) : super(initial) {
    _api.showSandbox = initial;
    if (!initial) _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(prefsKey) ?? false;
    if (!mounted || !saved) return;
    _api.showSandbox = true;
    state = true;
  }

  Future<void> set(bool value) async {
    _api.showSandbox = value;
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, value);
  }
}
