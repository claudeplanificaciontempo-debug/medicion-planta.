-- 012: órdenes de trabajo de cada día con estado, y validación de lo cerrado en Odoo antes de sumar al reporte
alter table public.ots add column if not exists estado text;

-- Cada OT cerrada se valida una sola vez: la clave es W|centro|momento de cierre (milisegundos)
alter table public.registros add column if not exists ot_clave text;
create unique index if not exists registros_ot_clave_ux on public.registros (ot_clave) where ot_clave is not null;

-- Los supervisores también suben órdenes de trabajo
create or replace function public.reemplazar_ots(p_ws text[]) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.mi_rol() not in ('admin','supervisor') then raise exception 'sin permiso'; end if;
  delete from public.ots where w = any(p_ws);
end $$;
revoke execute on function public.reemplazar_ots(text[]) from anon, public;
grant execute on function public.reemplazar_ots(text[]) to authenticated;

-- Fase de la W (viene en el export de órdenes de trabajo) y fecha en que se movió
alter table public.ots add column if not exists fase text;
alter table public.pedidos add column if not exists fase_desde timestamptz;
create or replace function public.mover_fases(p jsonb) returns integer
language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if public.mi_rol() not in ('admin','supervisor') then raise exception 'sin permiso'; end if;
  update public.pedidos d set etapa = x.fase, fase_desde = now(), actualizado = now()
  from jsonb_to_recordset(p) as x(w text, fase text)
  where d.w = x.w and x.fase is not null and x.fase <> '' and d.etapa is distinct from x.fase;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.mover_fases(jsonb) from anon, public;
grant execute on function public.mover_fases(jsonb) to authenticated;
