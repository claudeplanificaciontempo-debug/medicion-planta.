-- El reparto también descuenta las ausencias: una persona que salió no cuenta en esos minutos.
-- Y se recalcula cuando cambian pausas o ausencias, no solo los registros.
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
         from ausencias where centro = p_centro and fecha = p_fecha),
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

create or replace function public.t_reparto_pausas() returns trigger language plpgsql security definer set search_path to 'public' as $f$
declare c text; f date;
begin
  select centro, fecha into c, f from registros where id = coalesce(new.registro_id, old.registro_id);
  if c is not null then perform recalcular_reparto(c, f); end if;
  return null;
end $f$;
drop trigger if exists pausas_reparto on pausas;
create trigger pausas_reparto after insert or update or delete on pausas for each row execute function t_reparto_pausas();

create or replace function public.t_reparto_ausencias() returns trigger language plpgsql security definer set search_path to 'public' as $f$
begin
  perform recalcular_reparto(coalesce(new.centro, old.centro), coalesce(new.fecha, old.fecha));
  if tg_op = 'UPDATE' and (old.centro, old.fecha) is distinct from (new.centro, new.fecha) then perform recalcular_reparto(old.centro, old.fecha); end if;
  return null;
end $f$;
drop trigger if exists ausencias_reparto on ausencias;
create trigger ausencias_reparto after insert or update or delete on ausencias for each row execute function t_reparto_ausencias();
