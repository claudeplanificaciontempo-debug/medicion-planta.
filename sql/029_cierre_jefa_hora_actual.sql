-- Las jefas de módulo no ponen la hora de fin a mano: al cerrar, la hora es la de ese momento y el día es hoy.
-- Si un tiempo quedó abierto de otro día, lo cierra un supervisor, ingeniería u otro rol con la hora real.
create or replace function public.cierre_jefa_hora_actual() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  ahora timestamp := now() at time zone 'America/Guayaquil';
begin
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

drop trigger if exists registros_cierre_jefa on public.registros;
create trigger registros_cierre_jefa before insert or update of hora_fin on public.registros
for each row execute function public.cierre_jefa_hora_actual();
