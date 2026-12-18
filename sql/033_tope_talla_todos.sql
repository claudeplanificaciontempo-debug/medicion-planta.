-- 033: nadie registra en una talla más de lo cortado por ingeniería
-- (o de lo pedido si aún no hay corte). Para pasarse, solo admin,
-- supervisor o ingeniero, y con el motivo escrito (motivo_exceso).
-- Bajar o dejar igual una cantidad ya guardada siempre se permite.
alter table public.registro_tallas add column if not exists motivo_exceso text;

create or replace function public.tope_cortado_jefa() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_task text; v_base integer; v_cort integer; v_ped integer; v_otros integer; v_rol text := public.mi_rol();
begin
  if tg_op = 'UPDATE' and coalesce(new.unidades,0) <= coalesce(old.unidades,0) then return new; end if;
  select r.task_id into v_task from registros r where r.id = new.registro_id;
  select pt.cortado, pt.pedido into v_cort, v_ped from pedido_tallas pt where pt.task_id = v_task and pt.talla = new.talla;
  v_base := coalesce(v_cort, v_ped);
  if v_base is null and new.talla = 'Total' then
    select p.cantidad::integer into v_base from pedidos p where p.task_id = v_task;
  end if;
  if v_base is null then return new; end if;
  select coalesce(sum(rt.unidades),0) into v_otros
    from registro_tallas rt join registros r on r.id = rt.registro_id
    join centros c on c.nombre = r.centro and c.es_modulo
   where r.task_id = v_task and rt.talla = new.talla and not r.anulado and rt.registro_id <> new.registro_id;
  if v_otros + coalesce(new.unidades,0) <= v_base then return new; end if;
  if v_rol in ('admin','supervisor','ingeniero') then
    if nullif(btrim(coalesce(new.motivo_exceso,'')),'') is not null then return new; end if;
    raise exception 'Talla %: pasa de lo % (% , ya hechas %). Escribe el motivo para guardarlo.', new.talla,
      case when v_cort is null then 'pedido' else 'cortado' end, v_base, v_otros using errcode = 'P0001';
  end if;
  raise exception 'Talla %: pasa de lo % (%, ya hechas %). Solo ingeniería o supervisión pueden corregirlo.', new.talla,
    case when v_cort is null then 'pedido' else 'cortado' end, v_base, v_otros using errcode = 'P0001';
end $$;
-- el trigger registro_tallas_tope_jefa (028) sigue usando esta función
