-- 034: orden de cada operación dentro de la referencia (hoja de operaciones)
alter table public.ing_ref_ops add column if not exists orden integer;
update public.ing_ref_ops r set orden = o.orden from public.ing_operaciones o where o.id = r.operacion_id and r.orden is null;
