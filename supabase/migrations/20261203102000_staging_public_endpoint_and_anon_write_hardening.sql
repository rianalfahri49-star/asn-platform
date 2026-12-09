-- Preserve the explicitly opt-in public leaderboard, but pin its search path.
alter function public.get_leaderboard() set search_path = '';

-- Anonymous visitors may read public learning materials and allowlisted questions,
-- but may not mutate admin-managed content or read participant profiles.
revoke insert, update, delete, truncate, references, trigger on table public.learning_materials from anon;
revoke all on table public.profiles from anon;
