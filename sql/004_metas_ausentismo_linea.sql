-- 16-dic-2026: meta diaria de Ingeniería por módulo, ausentismo separado del tiempo improductivo,
-- y línea de prenda (categoría padre de Odoo) en la vista de registros.

alter table public.registros add column if not exists minutos_ausentismo integer not null default 0 check (minutos_ausentismo >= 0);

create table if not exists public.metas (
  fecha date not null,
  centro text not null,
  unidades integer check (unidades >= 0),
  eficiencia numeric check (eficiencia > 0 and eficiencia <= 200),
  nota text,
  carga_id bigint references public.cargas(id) on delete set null,
  por uuid default auth.uid(),
  actualizado timestamptz not null default now(),
  primary key (fecha, centro)
);
alter table public.metas enable row level security;
create policy metas_ver on public.metas for select to authenticated using (public.mi_rol() in ('admin','gerencia','operativo'));
create policy metas_crear on public.metas for insert to authenticated with check (public.mi_rol() in ('admin','operativo'));
create policy metas_cambiar on public.metas for update to authenticated using (public.mi_rol() in ('admin','operativo')) with check (public.mi_rol() in ('admin','operativo'));
create policy metas_borrar on public.metas for delete to authenticated using (public.mi_rol() = 'admin');
create or replace function public.anotar_historial() returns trigger language plpgsql security definer set search_path = public as $$
declare j jsonb;
begin
  j := case when tg_op='DELETE' then to_jsonb(old) else to_jsonb(new) end;
  insert into public.historial(tabla, fila, accion, antes, despues)
  values (tg_table_name,
          coalesce(j->>'id', j->>'task_id', (j->>'estilo')||'|'||(j->>'centro'), (j->>'fecha')||'|'||(j->>'centro')),
          tg_op,
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('UPDATE','INSERT') then to_jsonb(new) end);
  return null;
end $$;

create trigger h_metas after insert or update or delete on public.metas for each row execute function public.anotar_historial();

alter table public.cargas drop constraint if exists cargas_tipo_check;
alter table public.cargas add constraint cargas_tipo_check check (tipo in ('tareas','ots','sam','plan','fotos','metas'));

drop view if exists public.v_registros;
create view public.v_registros with (security_invoker = true) as
select r.id, r.task_id, r.centro, r.fecha, r.hora_inicio, r.hora_fin, r.minutos_pausa, r.personas, r.unidades,
  r.minutos_perdidos, r.motivo_perdida, r.minutos_ausentismo, r.notas, r.sam_usado, r.anulado, r.motivo_anulacion,
  r.anulado_por, r.por, r.creado,
  p.estilo, p.cliente, p.w, p.oc, p.fecha_entrega, p.categoria, p.categoria_padre,
  c.grupo_sam, c.es_modulo,
  coalesce(r.sam_usado, s.sam) as sam,
  greatest(extract(epoch from r.hora_fin - r.hora_inicio) / 60 - r.minutos_pausa, 0) as minutos_trabajados,
  r.personas * greatest(extract(epoch from r.hora_fin - r.hora_inicio) / 60 - r.minutos_pausa, 0) as minutos_disponibles,
  r.unidades * coalesce(r.sam_usado, s.sam) as minutos_producidos
from public.registros r
join public.pedidos p on p.task_id = r.task_id
left join public.centros c on c.nombre = r.centro
left join public.sam s on s.estilo = p.estilo and s.centro = coalesce(c.grupo_sam, r.centro)
where not r.anulado;
