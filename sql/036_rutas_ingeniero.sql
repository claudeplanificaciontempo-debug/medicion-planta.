-- Ingenieros también corrigen la ruta del pedido (agregar o anular procesos)
drop policy if exists rutas_crear on public.rutas;
create policy rutas_crear on public.rutas for insert to authenticated with check (public.mi_rol() = any (array['admin','supervisor','ingeniero','operativo']));
drop policy if exists rutas_cambiar on public.rutas;
create policy rutas_cambiar on public.rutas for update to authenticated using (public.mi_rol() = any (array['admin','supervisor','ingeniero','operativo'])) with check (public.mi_rol() = any (array['admin','supervisor','ingeniero','operativo']));
