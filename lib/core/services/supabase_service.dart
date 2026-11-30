import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static const String supabaseUrl = 'https://yimfiqlwypmuijssbxvr.supabase.co';
  static const String supabasePublishableKey =
      'sb_publishable_zCLJN67hQJx6aJoOZqrQWw_OOXaFveD';

  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> init() async {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }
}
