-- 044: una W que quedó corriendo de otro día porque no se terminó: se cierra ese día a la hora de fin de la jornada
-- (lo trabajado queda guardado) y la misma W sigue hoy, con las mismas personas, desde la hora que se indique.
create or replace function public.cierre_jefa_hora_actual() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  ahora timestamp := now() at time zone 'America/Guayaquil';
begin
  if current_setting('app.seguir_w', true) = '1' then return new; end if;
  if coalesce(public.mi_rol(), '') <> 'jefa' or new.hora_fin is null then return new; end if;
  if tg_op = 'UPDATE' and old.hora_fin is not distinct from new.hora_fin then return new; end if;
  if new.fecha <> ahora::date then
    raise exception 'Este tiempo es de otro día. Pida a un supervisor o a ingeniería que lo cierre con la hora real.';
  end if;
  if abs(extract(epoch from (new.hora_fin - ahora::time))) > 600 then
    raise exception 'La hora de fin debe ser la de ahora. Vuelva a cerrar el tiempo.';
  end if;
  return new;
end $$;

create or replace function public.seguir_w_hoy(p_reg bigint, p_fin time, p_inicio time) returns bigint
language plpgsql security definer set search_path = public as $$
declare r registros; v_rol text := public.mi_rol(); v_hoy date := (now() at time zone 'America/Guayaquil')::date;
  v_ahora time := (now() at time zone 'America/Guayaquil')::time; v_nuevo bigint;
begin
  if v_rol is null or v_rol not in ('admin','supervisor','ingeniero','operativo','jefa') then raise exception 'No tienes permiso para esto.'; end if;
  select * into r from registros where id = p_reg for update;
  if not found or r.anulado or r.hora_fin is not null then raise exception 'Ese tiempo ya está cerrado.'; end if;
  if v_rol = 'jefa' and r.centro is distinct from public.mi_modulo() then raise exception 'Ese tiempo es de otro módulo.'; end if;
  if r.fecha >= v_hoy then raise exception 'Ese tiempo es de hoy: sigue corriendo, no hace falta pasarlo.'; end if;
  if p_fin <= r.hora_inicio then raise exception 'La hora de fin tiene que ser después de las %.', to_char(r.hora_inicio, 'HH24:MI'); end if;
  if p_inicio > v_ahora then raise exception 'La hora de inicio de hoy no puede ser más tarde que ahora.'; end if;
  perform set_config('app.seguir_w', '1', true);
  -- pausas que quedaron abiertas: terminan a la hora de fin de ese día
  update pausas set fin = ((r.fecha + p_fin) at time zone 'America/Guayaquil') where registro_id = r.id and fin is null;
  update registros set hora_fin = p_fin, termino = false where id = r.id;
  insert into registros (task_id, centro, fecha, hora_inicio, hora_fin, minutos_pausa, personas, unidades, minutos_perdidos, minutos_ausentismo, anulado, termino, notas, por)
  values (r.task_id, r.centro, v_hoy, p_inicio, null, 0, r.personas, 0, 0, 0, false, false, 'Sigue del ' || to_char(r.fecha, 'DD-MM'), auth.uid())
  returning id into v_nuevo;
  insert into registro_personas (registro_id, persona_id) select v_nuevo, persona_id from registro_personas where registro_id = r.id;
  perform set_config('app.seguir_w', '0', true);
  return v_nuevo;
end $$;
revoke execute on function public.seguir_w_hoy(bigint, time, time) from anon, public;
grant execute on function public.seguir_w_hoy(bigint, time, time) to authenticated;
