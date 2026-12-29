-- Salidas fijas: personas que todos los días salen a una hora (por ejemplo, horario reducido) entre dos fechas.
-- Cuentan como ausencia desde esa hora, igual que una ausencia registrada. El motivo solo lo ve quien administra.
create table if not exists public.salidas_fijas (
  id bigint generated always as identity primary key,
  persona_id bigint not null references public.personas(id),
  centro text not null,
  sale time not null,
  vuelve time,
  desde date not null,
  hasta date not null,
  motivo text,
  por uuid default auth.uid(),
  en timestamptz not null default now()
);
alter table public.salidas_fijas enable row level security;
create policy salidas_fijas_ver on public.salidas_fijas for select using (mi_rol() = any (array['admin','gerencia','supervisor','ingeniero','operativo','jefa']));
create policy salidas_fijas_crear on public.salidas_fijas for insert with check (mi_rol() = any (array['admin','supervisor']));
create policy salidas_fijas_cambiar on public.salidas_fijas for update using (mi_rol() = any (array['admin','supervisor'])) with check (mi_rol() = any (array['admin','supervisor']));
create policy salidas_fijas_borrar on public.salidas_fijas for delete using (mi_rol() = any (array['admin','supervisor']));
-- el motivo no se puede leer desde la app (solo se guarda); las demás columnas sí
revoke select on public.salidas_fijas from anon, authenticated;
grant select (id, persona_id, centro, sale, vuelve, desde, hasta, por, en) on public.salidas_fijas to authenticated;

-- Ausencias del día: las registradas más las salidas fijas de ese día (si ese día no tiene ya una ausencia de esa persona).
-- El motivo de la salida fija no se muestra aquí; dice solo "Salida fija".
create or replace view public.v_ausencias with (security_invoker = true) as
  select a.id, a.fecha, a.centro, a.persona_id, a.sale, a.vuelve, a.motivo, a.nota, false as fija from public.ausencias a
  union all
  select -s.id, d::date, s.centro, s.persona_id, s.sale, s.vuelve, 'Salida fija', 'Salida fija', true
  from public.salidas_fijas s, generate_series(s.desde, s.hasta, interval '1 day') d
  where not exists (select 1 from public.ausencias a where a.persona_id = s.persona_id and a.fecha = d::date);
grant select on public.v_ausencias to authenticated;

create or replace function public.recalcular_reparto(p_centro text, p_fecha date)
 returns void language plpgsql security definer set search_path to 'public' as $function$
declare ahora_min int := extract(hour from (now() at time zone 'America/Guayaquil'))::int * 60 + extract(minute from (now() at time zone 'America/Guayaquil'))::int;
begin
  with rs as (
    select r.id, extract(epoch from r.hora_inicio)::int / 60 ini,
           coalesce(extract(epoch from r.hora_fin)::int / 60, case when p_fecha = (now() at time zone 'America/Guayaquil')::date then ahora_min else 1440 end) fin
    from registros r where r.centro = p_centro and r.fecha = p_fecha and not r.anulado),
  -- pausas redondeadas al minuto (una pausa de segundos no quita minutos); si termina otro día, hasta el fin del tiempo
  pz as (select z.registro_id rid,
           round(extract(epoch from (z.inicio at time zone 'America/Guayaquil')::time) / 60)::int pi,
           case when z.fin is null or (z.fin at time zone 'America/Guayaquil')::date > p_fecha then rs.fin
                else round(extract(epoch from (z.fin at time zone 'America/Guayaquil')::time) / 60)::int end pf
         from pausas z join rs on rs.id = z.registro_id),
  act as (select rs.id rid, g.m from rs, generate_series(rs.ini, rs.fin - 1) g(m)
          where not exists (select 1 from pz where pz.rid = rs.id and g.m >= pz.pi and g.m < pz.pf)),
  au as (select persona_id pid, extract(epoch from sale)::int / 60 si, coalesce(extract(epoch from vuelve)::int / 60, 1440) vi
         from v_ausencias where centro = p_centro and fecha = p_fecha),
  -- una persona que salió (ausencia) no cuenta en esos minutos
  k as (select a.rid, rp.persona_id pid, a.m from act a join registro_personas rp on rp.registro_id = a.rid
        where not exists (select 1 from au where au.pid = rp.persona_id and a.m >= au.si and a.m < au.vi)),
  n as (select pid, m, count(*) c from k group by pid, m),
  pes as (select k.rid, sum(1.0 / n.c) peso from k join n using (pid, m) group by k.rid),
  na as (select rid, count(*) mact from act group by rid),
  ef as (select rs.id, round(pes.peso / nullif(na.mact, 0), 3) v from rs join pes on pes.rid = rs.id join na on na.rid = rs.id)
  update registros r set personas_ef = case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end
  from ef where r.id = ef.id and r.hora_fin is not null and r.personas_ef is distinct from (case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end);
end $function$;


create or replace function public.t_reparto_salidas() returns trigger language plpgsql security definer set search_path to 'public' as $g$
declare d date; c text;
begin
  for c, d in select distinct r.centro, r.fecha from registros r
    where r.fecha between least(coalesce(new.desde, old.desde), coalesce(old.desde, new.desde)) and greatest(coalesce(new.hasta, old.hasta), coalesce(old.hasta, new.hasta))
      and r.centro in (coalesce(new.centro, old.centro), coalesce(old.centro, new.centro)) and not r.anulado
  loop perform recalcular_reparto(c, d); end loop;
  return null;
end $g$;
drop trigger if exists salidas_fijas_reparto on salidas_fijas;
create trigger salidas_fijas_reparto after insert or update or delete on salidas_fijas for each row execute function t_reparto_salidas();
