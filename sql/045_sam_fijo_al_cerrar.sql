-- 045: lo de un día cerrado no cambia. Al cerrar un tiempo se guarda el SAM que tenía en ese momento (sam_usado);
-- si después cambia el SAM, solo cuenta para los tiempos que se cierren desde entonces.
create or replace function public.fijar_sam_al_cerrar() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.hora_fin is null then
    if tg_op = 'UPDATE' and old.hora_fin is not null then new.sam_usado := null; end if;  -- se vuelve a abrir: se fija de nuevo al cerrar
    return new;
  end if;
  if new.sam_usado is null and (tg_op = 'INSERT' or old.hora_fin is null) then
    select s.sam into new.sam_usado
      from pedidos p left join centros c on c.nombre = new.centro
      join sam s on s.estilo = p.estilo and s.centro = coalesce(c.grupo_sam, new.centro)
     where p.task_id = new.task_id;
  end if;
  return new;
end $$;
drop trigger if exists registros_fijar_sam on public.registros;
create trigger registros_fijar_sam before insert or update of hora_fin on public.registros
  for each row execute function public.fijar_sam_al_cerrar();

-- Los tiempos ya cerrados quedan con el SAM que había cuando se cerraron: el de hoy, salvo que el SAM cambiara
-- después del cierre (entonces el valor de antes de ese cambio, según el registro de cambios).
update registros r set sam_usado = x.sam
from (
  select r2.id,
    coalesce(
      (select nullif(c.antes, '')::numeric from cambios c
        where c.tipo = 'sam' and c.clave = p.estilo || '|' || coalesce(ce.grupo_sam, r2.centro)
          and c.en > ((r2.fecha + r2.hora_fin) at time zone 'America/Guayaquil') and c.antes ~ '^[0-9.]+$'
        order by c.en limit 1),
      s.sam) sam
  from registros r2 join pedidos p on p.task_id = r2.task_id
  left join centros ce on ce.nombre = r2.centro
  left join sam s on s.estilo = p.estilo and s.centro = coalesce(ce.grupo_sam, r2.centro)
  where r2.hora_fin is not null and r2.sam_usado is null and not r2.anulado
) x
where r.id = x.id and x.sam is not null;
