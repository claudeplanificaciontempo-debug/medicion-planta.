-- Ingenieros y supervisores leen las hojas de operaciones para balancear módulos (solo lectura)
drop policy if exists ing_operaciones_leer on public.ing_operaciones;
create policy ing_operaciones_leer on public.ing_operaciones for select to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists ing_referencias_leer on public.ing_referencias;
create policy ing_referencias_leer on public.ing_referencias for select to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists ing_ref_ops_leer on public.ing_ref_ops;
create policy ing_ref_ops_leer on public.ing_ref_ops for select to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists ing_config_leer on public.ing_config;
create policy ing_config_leer on public.ing_config for select to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero']));
