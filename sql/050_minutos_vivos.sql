-- Minutos-persona de los tiempos abiertos de un día, con el mismo reparto que los cerrados:
-- minuto a minuto, sin pausas ni ausencias, y cada persona repartida entre las W en que está en ese minuto.
-- Así "Hoy" en Reportes y la TV cuentan igual que cuando el tiempo se cierre.
create or replace function public.minutos_vivos(p_fecha date)
 returns table (registro_id bigint, minutos_persona numeric, minutos_activos int)
 language sql stable security definer set search_path to 'public' as $f$
  with ahora as (select (extract(hour from (now() at time zone 'America/Guayaquil')) * 60 + extract(minute from (now() at time zone 'America/Guayaquil')))::int m),
  rs as (
    select r.id, r.centro, extract(epoch from r.hora_inicio)::int / 60 ini,
           coalesce(extract(epoch from r.hora_fin)::int / 60, case when p_fecha = (now() at time zone 'America/Guayaquil')::date then (select m from ahora) else 1440 end) fin,
           r.hora_fin is null abierto
    from registros r where r.fecha = p_fecha and not r.anulado),
  pz as (select z.registro_id rid,
           round(extract(epoch from (z.inicio at time zone 'America/Guayaquil')::time) / 60)::int pi,
           case when z.fin is null or (z.fin at time zone 'America/Guayaquil')::date > p_fecha then rs.fin
                else round(extract(epoch from (z.fin at time zone 'America/Guayaquil')::time) / 60)::int end pf
         from pausas z join rs on rs.id = z.registro_id),
  act as (select rs.id rid, rs.centro, g.m from rs, generate_series(rs.ini, rs.fin - 1) g(m)
          where not exists (select 1 from pz where pz.rid = rs.id and g.m >= pz.pi and g.m < pz.pf)),
  au as (select persona_id pid, centro, extract(epoch from sale)::int / 60 si, coalesce(extract(epoch from vuelve)::int / 60, 1440) vi
         from v_ausencias where fecha = p_fecha),
  k as (select a.rid, rp.persona_id pid, a.m from act a join registro_personas rp on rp.registro_id = a.rid
        where not exists (select 1 from au where au.pid = rp.persona_id and au.centro = a.centro and a.m >= au.si and a.m < au.vi)),
  n as (select pid, m, count(*) c from k group by pid, m),
  pes as (select k.rid, sum(1.0 / n.c) peso from k join n using (pid, m) group by k.rid),
  na as (select rid, count(*)::int mact from act group by rid)
  select rs.id, coalesce(pes.peso, 0), coalesce(na.mact, 0) from rs left join pes on pes.rid = rs.id left join na on na.rid = rs.id
  where rs.abierto and exists (select 1 from registro_personas rp where rp.registro_id = rs.id);
$f$;
grant execute on function public.minutos_vivos(date) to authenticated;
