-- Plan semanal: el plan llega por semana (W + módulo, sin fecha).
-- Se guarda con fecha = lunes de la semana y periodo = 'semana'.
alter table public.plan add column if not exists periodo text not null default 'dia';
alter table public.plan drop constraint if exists plan_periodo_ck;
alter table public.plan add constraint plan_periodo_ck check (periodo in ('dia','semana'));
create index if not exists plan_fecha_periodo_idx on public.plan (fecha, periodo);

-- Plan por días: solo admin y supervisor suben archivos.
create or replace function public.reemplazar_plan(p_fechas date[])
returns void language plpgsql security definer set search_path = public as $$
begin
  if public.mi_rol() not in ('admin','supervisor') then raise exception 'sin permiso'; end if;
  delete from public.plan where fecha = any(p_fechas) and periodo = 'dia';
end $$;

-- Plan de una semana: borra el plan semanal de ese lunes antes de subir el nuevo.
create or replace function public.reemplazar_plan_semana(p_lunes date)
returns void language plpgsql security definer set search_path = public as $$
begin
  if public.mi_rol() not in ('admin','supervisor') then raise exception 'sin permiso'; end if;
  if extract(isodow from p_lunes) <> 1 then raise exception 'la fecha debe ser lunes'; end if;
  delete from public.plan where fecha = p_lunes and periodo = 'semana';
end $$;

revoke all on function public.reemplazar_plan_semana(date) from public, anon;
grant execute on function public.reemplazar_plan_semana(date) to authenticated;
