-- 057: al unir una W provisional (MANUAL-) con la de Odoo, también se mueve lo anotado por persona en Pulido (29-dic).
create or replace function public.unir_w_manual(p_manual text, p_real text)
 returns void language plpgsql security definer set search_path to 'public' as $function$
begin
  if mi_rol() not in ('admin','supervisor','ingeniero') then raise exception 'Sin permiso'; end if;
  if p_manual not like 'MANUAL-%' then raise exception 'Solo se unen W provisionales'; end if;
  if not exists (select 1 from public.pedidos where task_id = p_real) then raise exception 'La W de Odoo no existe'; end if;
  update public.registros set task_id = p_real where task_id = p_manual;
  update public.unidades_persona set task_id = p_real where task_id = p_manual;
  update public.fuera_plan set task_id = p_real where task_id = p_manual;
  insert into public.pedido_tallas (task_id, talla, orden, pedido, cortado, validado_por, validado_en)
    select p_real, talla, orden, pedido, cortado, validado_por, validado_en from public.pedido_tallas where task_id = p_manual
    on conflict (task_id, talla) do nothing;
  delete from public.pedido_tallas where task_id = p_manual;
  delete from public.rutas where task_id = p_manual;
  delete from public.plan where task_id = p_manual;
  delete from public.pedidos where task_id = p_manual;
end $function$;
