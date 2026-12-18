-- Si una persona está en varias W a la vez, su tiempo se reparte en partes iguales entre ellas.
alter table registros add column if not exists personas_ef numeric;

create or replace function recalcular_reparto(p_centro text, p_fecha date) returns void language plpgsql security definer set search_path = public as $$
declare ahora_min int := extract(hour from (now() at time zone 'America/Guayaquil'))::int * 60 + extract(minute from (now() at time zone 'America/Guayaquil'))::int;
begin
  with rs as (
    select r.id, extract(epoch from r.hora_inicio)::int / 60 ini,
           coalesce(extract(epoch from r.hora_fin)::int / 60, case when p_fecha = (now() at time zone 'America/Guayaquil')::date then ahora_min else 1440 end) fin
    from registros r where r.centro = p_centro and r.fecha = p_fecha and not r.anulado),
  pm as (select rp.registro_id rid, rp.persona_id pid, rs.ini, rs.fin from registro_personas rp join rs on rs.id = rp.registro_id),
  minutos as (select pm.rid, pm.pid, g.m from pm, generate_series(pm.ini, pm.fin - 1) g(m)),
  k as (select mi.rid, mi.pid, mi.m, (select count(*) from pm o where o.pid = mi.pid and mi.m >= o.ini and mi.m < o.fin) n from minutos mi),
  pes as (select rid, sum(1.0 / n) peso_min from k group by rid),
  ef as (select rs.id, round(pes.peso_min / nullif(rs.fin - rs.ini, 0), 3) v from rs join pes on pes.rid = rs.id)
  update registros r set personas_ef = case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end
  from ef where r.id = ef.id and r.hora_fin is not null and r.personas_ef is distinct from (case when ef.v is null or abs(ef.v - r.personas) < 0.001 then null else ef.v end);
end $$;

create or replace function t_reparto_registros() returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform recalcular_reparto(coalesce(new.centro, old.centro), coalesce(new.fecha, old.fecha));
  return null;
end $$;
drop trigger if exists registros_reparto on registros;
create trigger registros_reparto after insert or update of hora_fin, hora_inicio, personas, anulado on registros for each row execute function t_reparto_registros();

create or replace function t_reparto_personas() returns trigger language plpgsql security definer set search_path = public as $$
declare c text; f date;
begin
  select centro, fecha into c, f from registros where id = coalesce(new.registro_id, old.registro_id);
  if c is not null then perform recalcular_reparto(c, f); end if;
  return null;
end $$;
drop trigger if exists registro_personas_reparto on registro_personas;
create trigger registro_personas_reparto after insert or delete on registro_personas for each row execute function t_reparto_personas();

create or replace view v_registros with (security_invoker = true) as
 SELECT r.id, r.task_id, r.centro, r.fecha, r.hora_inicio, r.hora_fin, r.minutos_pausa, r.personas, r.unidades, r.minutos_perdidos, r.motivo_perdida, r.minutos_ausentismo, r.notas, r.sam_usado, r.anulado, r.motivo_anulacion, r.anulado_por, r.por, r.creado,
    p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria, p.categoria_padre, c.grupo_sam, c.es_modulo,
    COALESCE(r.sam_usado, s.sam) AS sam,
    GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_trabajados,
    COALESCE(r.personas_ef, r.personas) * GREATEST(EXTRACT(epoch FROM r.hora_fin - r.hora_inicio) / 60::numeric - r.minutos_pausa::numeric, 0::numeric) AS minutos_disponibles,
    r.unidades::numeric * COALESCE(r.sam_usado, s.sam) AS minutos_producidos,
    r.termino, p.foto_path, r.personas_ef
   FROM registros r
     JOIN pedidos p ON p.task_id = r.task_id
     LEFT JOIN centros c ON c.nombre = r.centro
     LEFT JOIN sam s ON s.estilo = p.estilo AND s.centro = COALESCE(c.grupo_sam, r.centro)
  WHERE NOT r.anulado AND r.hora_fin IS NOT NULL;

select recalcular_reparto(centro, fecha) from (select distinct centro, fecha from registros r where exists (select 1 from registro_personas rp where rp.registro_id = r.id)) x;
