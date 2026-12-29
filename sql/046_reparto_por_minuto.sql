-- El reparto de personas se hace minuto a minuto y sin los minutos en pausa:
-- en cada minuto, cada persona se reparte solo entre las W que corren (no pausadas) en ese minuto.
-- Así la suma de minutos disponibles de un módulo nunca pasa de personas × (jornada − pausas).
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
  k as (select a.rid, rp.persona_id pid, a.m from act a join registro_personas rp on rp.registro_id = a.rid),
  n as (select pid, m, count(*) c from k group by pid, m),
  pes as (select k.rid, sum(1.0 / n.c) peso from k join n using (pid, m) group by k.rid),
  na as (select rid, count(*) mact from act group by rid),
  ef as (select rs.id, round(pes.peso / nullif(na.mact, 0), 3) v from rs join pes on pes.rid = rs.id join na on na.rid = rs.id)
  update registros r set personas_ef = case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end
  from ef where r.id = ef.id and r.hora_fin is not null and r.personas_ef is distinct from (case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end);
end $function$;
