-- 043: el balanceo (y cada rebalanceo) de una W en un módulo queda guardado: cuántos operarios,
-- quién va en cada puesto y las operaciones que se movieron a mano. Se lee el último.
create table if not exists public.w_balanceo (
  id bigint generated always as identity primary key,
  task_id text not null,
  centro text not null,
  operarios integer not null,
  asig jsonb not null default '{}'::jsonb,
  mov jsonb not null default '{}'::jsonb,
  nota text,
  por uuid default auth.uid(),
  por_nombre text,
  creado timestamptz not null default now()
);
create index if not exists w_balanceo_tc on public.w_balanceo (task_id, centro, creado desc);
alter table public.w_balanceo enable row level security;
drop policy if exists w_balanceo_leer on public.w_balanceo;
create policy w_balanceo_leer on public.w_balanceo for select to authenticated using (true);
drop policy if exists w_balanceo_crear on public.w_balanceo;
create policy w_balanceo_crear on public.w_balanceo for insert to authenticated with check (
  public.mi_rol() = any (array['admin','supervisor','ingeniero']) or (public.mi_rol() = 'jefa' and centro = public.mi_modulo()));
