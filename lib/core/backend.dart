import 'package:supabase_flutter/supabase_flutter.dart';

abstract final class Backend {
  static const projectUrl = 'https://fgspbfjjxpjryicoqwsw.supabase.co';
  static const publishableKey =
      'sb_publishable_WVq8vNuywDxQc33Yx1TMWw_2vNVnxff';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: projectUrl,
      publishableKey: publishableKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}
