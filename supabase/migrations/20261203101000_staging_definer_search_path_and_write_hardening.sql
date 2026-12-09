-- Follow-up hardening for remaining public-schema definer/trigger helpers.
alter function public.get_exam_review(uuid) set search_path = '';
alter function public.apply_payment_notification(text, text, jsonb) set search_path = '';
alter function public.handle_new_user() set search_path = '';
alter function public.record_exam_daily_activity() set search_path = '';
alter function public.set_updated_at() set search_path = '';

revoke all on function public.set_updated_at() from public, anon, authenticated;

revoke insert, update, delete, truncate, references, trigger on table public.questions from anon;
revoke insert, update, delete, truncate, references, trigger on table public.payment_orders from anon, authenticated;
revoke select on table public.user_subscriptions from anon;
