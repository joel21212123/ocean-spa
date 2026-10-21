// Centraliza la configuración pública de Supabase.
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://egdyxfewvixvtgytdlhd.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_BZT9HiRFnrnlvwDpD8ERSg_UWV1GD86',
  );
}
