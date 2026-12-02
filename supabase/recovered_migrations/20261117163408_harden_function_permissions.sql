
-- Harden trigger and payment functions; keep the opt-in public leaderboard available.
alter function public.set_updated_at() set search_path = public;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.apply_payment_notification(text, text, jsonb) from public, anon, authenticated;
