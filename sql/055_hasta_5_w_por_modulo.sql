-- 055: un módulo puede tener hasta 5 W corriendo a la vez (pedido de Planificación, 29-dic; antes 4).
create or replace function public.modulo_max_w() returns trigger language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.hora_fin is not null or coalesce(new.anulado, false) then return new; end if;
  if not exists (select 1 from centros c where c.nombre = new.centro and c.es_modulo) and new.centro !~ '^MODULO \d+' then return new; end if;
  select count(*) into n from registros r where r.centro = new.centro and r.fecha = new.fecha and r.hora_fin is null and not r.anulado;
  if n >= 5 then raise exception 'Este módulo ya tiene 5 W corriendo. Cierre una con Marcar como hecho antes de iniciar otra.'; end if;
  return new;
end $$;
