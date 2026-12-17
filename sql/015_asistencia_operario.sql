-- El operario también puede marcar asistencia desde Registrar
drop policy if exists asistencia_crear on public.asistencia;
drop policy if exists asistencia_cambiar on public.asistencia;
create policy asistencia_crear on public.asistencia for insert to authenticated with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
create policy asistencia_cambiar on public.asistencia for update to authenticated using (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
