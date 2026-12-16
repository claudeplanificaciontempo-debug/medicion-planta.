-- 006: registro parcial del día (termino) y metas diarias, semanales o mensuales
alter table public.registros add column if not exists termino boolean not null default false;

alter table public.metas add column if not exists periodo text not null default 'dia';
alter table public.metas drop constraint if exists metas_periodo_check;
alter table public.metas add constraint metas_periodo_check check (periodo in ('dia', 'semana', 'mes'));
alter table public.metas drop constraint if exists metas_pkey;
alter table public.metas add constraint metas_pkey primary key (fecha, centro, periodo);

create or replace view public.v_registros with (security_invoker = true) as
select r.id, r.task_id, r.centro, r.fecha, r.hora_inicio, r.hora_fin, r.minutos_pausa, r.personas, r.unidades,
       r.minutos_perdidos, r.motivo_perdida, r.minutos_ausentismo, r.notas, r.sam_usado, r.anulado, r.motivo_anulacion,
       r.anulado_por, r.por, r.creado,
       p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria, p.categoria_padre,
       c.grupo_sam, c.es_modulo,
       coalesce(r.sam_usado, s.sam) as sam,
       greatest(extract(epoch from (r.hora_fin - r.hora_inicio)) / 60 - r.minutos_pausa, 0) as minutos_trabajados,
       r.personas * greatest(extract(epoch from (r.hora_fin - r.hora_inicio)) / 60 - r.minutos_pausa, 0) as minutos_disponibles,
       r.unidades::numeric * coalesce(r.sam_usado, s.sam) as minutos_producidos,
       r.termino, p.foto_path
from public.registros r
join public.pedidos p on p.task_id = r.task_id
left join public.centros c on c.nombre = r.centro
left join public.sam s on s.estilo = p.estilo and s.centro = coalesce(c.grupo_sam, r.centro)
where not r.anulado;
