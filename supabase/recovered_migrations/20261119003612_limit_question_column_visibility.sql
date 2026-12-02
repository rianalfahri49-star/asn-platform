revoke select on table public.questions from anon, authenticated;
grant select (id, category, topic, question, options, explanation, is_published, is_premium, created_at, updated_at)
on table public.questions to anon, authenticated;
