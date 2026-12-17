-- La asistencia la marcan todos menos la jefa de módulo (ella solo la ve).
-- El ingeniero puede registrar tiempos: pausas y unidades por talla.
drop policy if exists asistencia_crear on public.asistencia;
drop policy if exists asistencia_cambiar on public.asistencia;
create policy asistencia_crear on public.asistencia for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero','operativo'));
create policy asistencia_cambiar on public.asistencia for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero','operativo')) with check (mi_rol() in ('admin','supervisor','ingeniero','operativo'));

drop policy if exists pausas_crear on public.pausas;
drop policy if exists pausas_cambiar on public.pausas;
create policy pausas_crear on public.pausas for insert to authenticated with check (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
create policy pausas_cambiar on public.pausas for update to authenticated using (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));

drop policy if exists rtallas_crear on public.registro_tallas;
drop policy if exists rtallas_cambiar on public.registro_tallas;
create policy rtallas_crear on public.registro_tallas for insert to authenticated with check (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
create policy rtallas_cambiar on public.registro_tallas for update to authenticated using (exists (select 1 from public.registros r where r.id = registro_id and (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and r.centro = mi_modulo()))));
