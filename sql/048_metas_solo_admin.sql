-- Las metas solo las cambia el administrador (pedido de Planificación, 29-dic). Los demás roles solo las ven.
drop policy if exists metas_crear on public.metas;
drop policy if exists metas_cambiar on public.metas;
create policy metas_crear on public.metas for insert with check (mi_rol() = 'admin');
create policy metas_cambiar on public.metas for update using (mi_rol() = 'admin') with check (mi_rol() = 'admin');
