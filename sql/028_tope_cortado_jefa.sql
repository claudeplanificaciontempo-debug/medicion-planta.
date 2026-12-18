-- 028: la jefa de módulo no puede registrar en una talla más de lo cortado
-- (lo cortado lo pone ingeniería o supervisión en pedido_tallas.cortado).
-- Solo frena cuando sube la cantidad; bajar para corregir siempre se deja.
create or replace function public.tope_cortado_jefa() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_task text; v_cort integer; v_otros integer;
begin
  if public.mi_rol() <> 'jefa' then return new; end if;
  if tg_op = 'UPDATE' and coalesce(new.unidades,0) <= coalesce(old.unidades,0) then return new; end if;
  select r.task_id into v_task from registros r where r.id = new.registro_id;
  select pt.cortado into v_cort from pedido_tallas pt where pt.task_id = v_task and pt.talla = new.talla;
  if v_cort is null then return new; end if;
  select coalesce(sum(rt.unidades),0) into v_otros
    from registro_tallas rt join registros r on r.id = rt.registro_id
    join centros c on c.nombre = r.centro and c.es_modulo
   where r.task_id = v_task and rt.talla = new.talla and not r.anulado and rt.registro_id <> new.registro_id;
  if v_otros + coalesce(new.unidades,0) > v_cort then
    raise exception 'Talla %: pasa lo cortado (% cortadas, % ya hechas). Pide a ingeniería o supervisión que revisen el corte.', new.talla, v_cort, v_otros using errcode = 'P0001';
  end if;
  return new;
end $$;
drop trigger if exists registro_tallas_tope_jefa on public.registro_tallas;
create trigger registro_tallas_tope_jefa before insert or update on public.registro_tallas
  for each row execute function public.tope_cortado_jefa();
