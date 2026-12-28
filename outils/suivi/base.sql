-- Base des statistiques d'essai (scripts/suivi.gd, data/suivi.json), sur Supabase.
-- Le jeu n'a que deux droits, par ces deux fonctions : noter sa partie, effacer ce qu'un joueur a envoyé.
-- Il ne peut rien lire. La table se lit avec le compte du propriétaire seulement.
create table public.parties (
  id uuid primary key,
  joueur uuid not null,
  cree timestamptz not null default now(),
  vu timestamptz not null default now(),
  fiche jsonb not null
);
create index parties_joueur on public.parties (joueur);
create index parties_vu on public.parties (vu);
alter table public.parties enable row level security;
revoke all on public.parties from anon, authenticated;

create function public.noter_partie(p_id uuid, p_joueur uuid, p_fiche jsonb) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if p_id is null or p_joueur is null or jsonb_typeof(p_fiche) is distinct from 'object' or length(p_fiche::text) > 60000 then
    raise exception 'fiche refusée';
  end if;
  delete from public.parties where vu < now() - interval '1 year';
  -- garde-fou : la base gratuite ne se remplit pas si quelqu'un s'amuse à l'inonder
  if not exists (select 1 from public.parties where id = p_id) and (select count(*) from public.parties) >= 20000 then
    raise exception 'base pleine';
  end if;
  insert into public.parties as p (id, joueur, fiche) values (p_id, p_joueur, p_fiche)
  on conflict (id) do update set fiche = excluded.fiche, vu = now()
  where p.joueur = excluded.joueur;
end $$;

create function public.oublier_joueur(p_joueur uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.parties where joueur = p_joueur;
$$;

revoke all on function public.noter_partie(uuid, uuid, jsonb), public.oublier_joueur(uuid) from public, authenticated;
grant execute on function public.noter_partie(uuid, uuid, jsonb), public.oublier_joueur(uuid) to anon;
