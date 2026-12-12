import 'package:supabase_flutter/supabase_flutter.dart';

abstract final class Backend {
  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static const projectUrl = 'https://fgspbfjjxpjryicoqwsw.supabase.co';
  static const authRedirectUrl = 'com.gazinizx.wafflecim://auth-callback';

  static const publishableKey =
      'sb_publishable_WVq8vNuywDxQc33Yx1TMWw_2vNVnxff';

  static Future<void> initialize() async {
    if (_initialized) return;
    await Supabase.initialize(
      url: projectUrl,
      publishableKey: publishableKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;
}
