-- 041: antes de que una W pase al módulo, Control de planta define
--  (1) qué operaciones se mandan a maquilar (fuera de planta): salen del balanceo de esa W;
--  (2) si la W se divide entre varios módulos, cuántas unidades de cada talla van a cada módulo:
--      la jefa ve y registra solo lo de su módulo, con ese tope.
create table if not exists public.w_maquila (
  id bigint generated always as identity primary key,
  task_id text not null,
  operacion_id bigint not null,
  operacion text,
  proveedor text,
  nota text,
  por uuid default auth.uid(),
  creado timestamptz not null default now(),
  unique (task_id, operacion_id)
);
create table if not exists public.w_modulo_tallas (
  task_id text not null,
  centro text not null,
  talla text not null,
  unidades integer not null check (unidades >= 0),
  por uuid default auth.uid(),
  creado timestamptz not null default now(),
  primary key (task_id, centro, talla)
);
alter table public.w_maquila enable row level security;
alter table public.w_modulo_tallas enable row level security;
do $$ declare t text; begin
  foreach t in array array['w_maquila','w_modulo_tallas'] loop
    execute format('drop policy if exists %I on public.%I', t || '_leer', t);
    execute format('create policy %I on public.%I for select to authenticated using (true)', t || '_leer', t);
    execute format('drop policy if exists %I on public.%I', t || '_crear', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.mi_rol() = any (array[''admin'',''supervisor'',''ingeniero'']))', t || '_crear', t);
    execute format('drop policy if exists %I on public.%I', t || '_cambiar', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.mi_rol() = any (array[''admin'',''supervisor'',''ingeniero''])) with check (public.mi_rol() = any (array[''admin'',''supervisor'',''ingeniero'']))', t || '_cambiar', t);
    execute format('drop policy if exists %I on public.%I', t || '_borrar', t);
    execute format('create policy %I on public.%I for delete to authenticated using (public.mi_rol() = any (array[''admin'',''supervisor'',''ingeniero'']))', t || '_borrar', t);
  end loop;
end $$;

-- El tope de la jefa: si la W está dividida, el tope de su talla es lo asignado a su módulo
-- y solo cuenta lo que ya hizo su módulo. Si no está dividida, sigue siendo lo cortado.
create or replace function public.tope_cortado_jefa() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_task text; v_centro text; v_cort integer; v_otros integer; v_div boolean;
begin
  if public.mi_rol() <> 'jefa' then return new; end if;
  if tg_op = 'UPDATE' and coalesce(new.unidades,0) <= coalesce(old.unidades,0) then return new; end if;
  select r.task_id, r.centro into v_task, v_centro from registros r where r.id = new.registro_id;
  select exists (select 1 from w_modulo_tallas where task_id = v_task) into v_div;
  if v_div then
    select coalesce(sum(unidades),0) into v_cort from w_modulo_tallas where task_id = v_task and centro = v_centro and talla = new.talla;
    select coalesce(sum(rt.unidades),0) into v_otros
      from registro_tallas rt join registros r on r.id = rt.registro_id
     where r.task_id = v_task and r.centro = v_centro and rt.talla = new.talla and not r.anulado and rt.registro_id <> new.registro_id;
    if v_otros + coalesce(new.unidades,0) > v_cort then
      raise exception 'Talla %: pasa lo asignado a tu módulo (% asignadas, % ya hechas). Pide a ingeniería o supervisión que revisen el reparto.', new.talla, v_cort, v_otros using errcode = 'P0001';
    end if;
    return new;
  end if;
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
