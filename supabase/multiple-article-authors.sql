begin;

alter table public.articles
  add column if not exists author_credits jsonb not null default '[]'::jsonb;

grant select (author_credits) on public.articles to anon, authenticated;

create or replace function public.sync_article_author_credits()
returns trigger language plpgsql set search_path = '' as $$
declare
  credit jsonb;
  names text[] := '{}';
  slugs text[] := '{}';
  total integer;
begin
  if jsonb_typeof(new.author_credits) is distinct from 'array' then
    raise exception 'Author credits must be an array.';
  end if;
  if jsonb_array_length(new.author_credits) = 0 then return new; end if;
  for credit in select value from jsonb_array_elements(new.author_credits) loop
    if jsonb_typeof(credit->'name') is distinct from 'string'
       or jsonb_typeof(credit->'slug') is distinct from 'string'
       or btrim(credit->>'name') = ''
       or (credit->>'slug') !~ '^[a-z0-9-]+$' then
      raise exception 'Each author needs a name and a valid profile slug.';
    end if;
    if (credit->>'slug') = any(slugs) then raise exception 'Each author can appear only once.'; end if;
    names := array_append(names, credit->>'name');
    slugs := array_append(slugs, credit->>'slug');
  end loop;
  total := cardinality(names);
  new.author := case when total = 1 then names[1]
    else array_to_string(names[1:total-1], ', ')
      || case when total > 2 then ', and ' else ' and ' end || names[total] end;
  new.author_slug := slugs[1];
  return new;
end;
$$;

drop trigger if exists sync_article_author_credits on public.articles;
create trigger sync_article_author_credits
  before insert or update on public.articles
  for each row execute function public.sync_article_author_credits();

create or replace function public.sync_credited_author_name()
returns trigger language plpgsql set search_path = '' as $$
begin
  update public.articles as article
  set author_credits = (
    select jsonb_agg(
      case when credit->>'slug' = new.slug
        then jsonb_set(credit, '{name}', to_jsonb(new.name))
        else credit end order by credit_order)
    from jsonb_array_elements(article.author_credits) with ordinality as credits(credit, credit_order)
  )
  where article.author_credits @> jsonb_build_array(jsonb_build_object('slug', new.slug));
  return new;
end;
$$;

drop trigger if exists sync_credited_author_name on public.authors;
create trigger sync_credited_author_name
  after update of name on public.authors
  for each row when (old.name is distinct from new.name)
  execute function public.sync_credited_author_name();

notify pgrst, 'reload schema';
commit;

