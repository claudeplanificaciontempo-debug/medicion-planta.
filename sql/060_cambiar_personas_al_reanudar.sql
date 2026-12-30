-- Al reanudar una W después de una pausa, la jefa vuelve a escoger quiénes siguen (pedido de Planificación, 30-dic).
-- Si cambian las personas, el tiempo de la W se parte: el tramo de antes se cierra ahora (con su pausa adentro, sin
-- marcar la W como terminada) y desde ahora sigue un tramo nuevo con las personas elegidas. Las unidades ya anotadas
-- se quedan en el tramo de antes.
create or replace function public.cambiar_personas_w(p_reg bigint, p_personas bigint[])
returns bigint language plpgsql security definer set search_path = public as $$
declare r registros; v_rol text := public.mi_rol(); v_hoy date := (now() at time zone 'America/Guayaquil')::date;
  v_ahora time := date_trunc('minute', (now() at time zone 'America/Guayaquil'))::time; v_nuevo bigint; v_n int;
begin
  if v_rol is null or v_rol not in ('admin','supervisor','ingeniero','operativo','jefa') then raise exception 'No tienes permiso para esto.'; end if;
  v_n := coalesce(array_length(p_personas, 1), 0);
  if v_n = 0 then raise exception 'Marca al menos una persona.'; end if;
  select * into r from registros where id = p_reg for update;
  if not found or r.anulado or r.hora_fin is not null then raise exception 'Ese tiempo ya está cerrado.'; end if;
  if v_rol = 'jefa' and r.centro is distinct from public.mi_modulo() then raise exception 'Ese tiempo es de otro módulo.'; end if;
  if r.fecha <> v_hoy then raise exception 'Ese tiempo es de otro día: usa Seguir hoy.'; end if;
  if v_ahora <= r.hora_inicio then raise exception 'La W empezó hace menos de un minuto; espera un momento.'; end if;
  perform set_config('app.seguir_w', '1', true);
  update pausas set fin = now() where registro_id = r.id and fin is null;
  update registros set hora_fin = v_ahora, termino = false where id = r.id;
  insert into registros (task_id, centro, fecha, hora_inicio, hora_fin, minutos_pausa, personas, unidades, minutos_perdidos, minutos_ausentismo, anulado, termino, notas, por)
  values (r.task_id, r.centro, v_hoy, v_ahora, null, 0, v_n, 0, 0, 0, false, false, 'Sigue con otras personas desde las ' || to_char(v_ahora, 'HH24:MI'), auth.uid())
  returning id into v_nuevo;
  insert into registro_personas (registro_id, persona_id) select v_nuevo, x from unnest(p_personas) x;
  perform set_config('app.seguir_w', '0', true);
  perform public.recalcular_reparto(r.centro, v_hoy);
  return v_nuevo;
end $$;
grant execute on function public.cambiar_personas_w(bigint, bigint[]) to authenticated;
