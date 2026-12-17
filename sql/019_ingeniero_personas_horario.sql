-- 019: los ingenieros también manejan Personas por módulo y el horario por centro (pedido del 17-dic).
drop policy if exists personas_crear on public.personas;
create policy personas_crear on public.personas for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists personas_cambiar on public.personas;
create policy personas_cambiar on public.personas for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero')) with check (mi_rol() in ('admin','supervisor','ingeniero'));

-- Horario por centro: solo esas dos columnas, sin abrir el resto de centros al ingeniero.
create or replace function public.guardar_horario_centro(p_id bigint, p_entrada text, p_salida text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if mi_rol() not in ('admin','supervisor','ingeniero') then raise exception 'No tienes permiso para cambiar horarios'; end if;
  update public.centros set hora_entrada = nullif(p_entrada, ''), hora_salida = nullif(p_salida, '') where id = p_id;
  if not found then raise exception 'Centro no encontrado'; end if;
end $$;
revoke all on function public.guardar_horario_centro(bigint, text, text) from public, anon;
grant execute on function public.guardar_horario_centro(bigint, text, text) to authenticated;
