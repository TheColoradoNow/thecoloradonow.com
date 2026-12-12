grant select (author_credits) on public.articles to anon, authenticated;
notify pgrst, 'reload schema';
