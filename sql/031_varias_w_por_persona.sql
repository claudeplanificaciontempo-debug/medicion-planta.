-- Un módulo puede tener hasta 4 W corriendo a la vez y una persona puede estar en varias.
drop trigger if exists registro_personas_una_w on registro_personas;

create or replace function modulo_max_w() returns trigger language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.hora_fin is not null or coalesce(new.anulado, false) then return new; end if;
  if not exists (select 1 from centros c where c.nombre = new.centro and c.es_modulo) and new.centro !~ '^MODULO \d+' then return new; end if;
  select count(*) into n from registros r where r.centro = new.centro and r.fecha = new.fecha and r.hora_fin is null and not r.anulado;
  if n >= 4 then raise exception 'Este módulo ya tiene 4 W corriendo. Cierre una con Marcar como hecho antes de iniciar otra.'; end if;
  return new;
end $$;

drop trigger if exists registros_modulo_max_w on registros;
create trigger registros_modulo_max_w before insert on registros for each row execute function modulo_max_w();
