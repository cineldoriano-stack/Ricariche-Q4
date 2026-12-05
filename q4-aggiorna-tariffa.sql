begin;

create or replace function public.aggiorna_tariffa_q4(
  p_id uuid, p_dal date, p_al date, p_prezzo numeric
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  aggiornate integer;
begin
  if not exists (
    select 1 from public.utenti_q4 where user_id = (select auth.uid())
  ) then
    raise exception 'Account non autorizzato' using errcode = '42501';
  end if;

  if p_prezzo is null or not (p_prezzo >= 0 and p_prezzo < 1000000)
     or p_prezzo <> round(p_prezzo, 6) then
    raise exception 'Prezzo non valido' using errcode = '22023';
  end if;

  -- Usa lo stesso lock della registrazione dei rimborsi.
  perform pg_catalog.pg_advisory_xact_lock(5134, 20261119);
  if p_id is not null and p_dal is null and p_al is null then
    update public.ricariche_q4 set prezzo_kwh = p_prezzo where id = p_id;
  elsif p_id is null and p_dal is not null and p_al is not null and p_dal <= p_al then
    update public.ricariche_q4 set prezzo_kwh = p_prezzo where data between p_dal and p_al;
  else
    raise exception 'Selezione non valida' using errcode = '22023';
  end if;
  get diagnostics aggiornate = row_count;
  return aggiornate;
end;
$$;

revoke all on function public.aggiorna_tariffa_q4(uuid,date,date,numeric) from public, anon, authenticated;
grant execute on function public.aggiorna_tariffa_q4(uuid,date,date,numeric) to authenticated;
notify pgrst, 'reload schema';

commit;
