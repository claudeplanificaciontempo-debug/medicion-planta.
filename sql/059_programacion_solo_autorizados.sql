-- Programación (30-dic): solo la ve y la cambia Planificación (admin) y quien tenga ve_programa (por ahora, un supervisor).
alter table public.perfiles add column if not exists ve_programa boolean not null default false;
create or replace function public.mi_ve_programa() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select p.rol = 'admin' or p.ve_programa from public.perfiles p where p.id = auth.uid()), false)
$$;
drop policy if exists programa_ajustes_leer on public.programa_ajustes;
create policy programa_ajustes_leer on public.programa_ajustes for select to authenticated using (public.mi_ve_programa());
drop policy if exists programa_ajustes_crear on public.programa_ajustes;
create policy programa_ajustes_crear on public.programa_ajustes for insert to authenticated with check (public.mi_ve_programa());
drop policy if exists programa_ajustes_cambiar on public.programa_ajustes;
create policy programa_ajustes_cambiar on public.programa_ajustes for update to authenticated using (public.mi_ve_programa()) with check (public.mi_ve_programa());
drop policy if exists programa_ajustes_borrar on public.programa_ajustes;
create policy programa_ajustes_borrar on public.programa_ajustes for delete to authenticated using (public.mi_ve_programa());
