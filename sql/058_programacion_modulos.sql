-- Programación de módulos (pedido de Planificación, 30-dic): ajustes a mano sobre la propuesta automática.
-- Cada W puede llevar un módulo elegido, una prioridad y quedar fija. Lo demás se calcula en la pantalla.
create table if not exists public.programa_ajustes (
  task_id text primary key,
  modulo text,
  prioridad integer,
  fijo boolean not null default false,
  nota text,
  por uuid default auth.uid(),
  actualizado timestamptz not null default now()
);
alter table public.programa_ajustes enable row level security;
drop policy if exists programa_ajustes_leer on public.programa_ajustes;
create policy programa_ajustes_leer on public.programa_ajustes for select to authenticated using (true);
drop policy if exists programa_ajustes_crear on public.programa_ajustes;
create policy programa_ajustes_crear on public.programa_ajustes for insert to authenticated with check (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists programa_ajustes_cambiar on public.programa_ajustes;
create policy programa_ajustes_cambiar on public.programa_ajustes for update to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero'])) with check (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists programa_ajustes_borrar on public.programa_ajustes;
create policy programa_ajustes_borrar on public.programa_ajustes for delete to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
