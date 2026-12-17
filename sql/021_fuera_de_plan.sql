-- 021: la jefa de módulo puede trabajar una W que no está en su plan. Queda anotada para que los ingenieros la revisen.
create table if not exists public.fuera_plan (
  id bigint generated always as identity primary key,
  fecha date not null default (now() at time zone 'America/Guayaquil')::date,
  centro text not null,
  task_id text references public.pedidos(task_id) on update cascade,
  w text,
  nueva boolean not null default false,       -- true: la W no estaba en los pedidos de Odoo y la escribió la jefa
  nota text,
  registro_id bigint,
  por uuid default auth.uid(),
  en timestamptz not null default now(),
  revisado_por uuid,
  revisado_en timestamptz,
  decision text                               -- 'ok' o lo que anote el ingeniero
);
create index if not exists fuera_plan_pend_idx on public.fuera_plan (revisado_en, fecha);
alter table public.fuera_plan enable row level security;
drop policy if exists fplan_ver on public.fuera_plan;
create policy fplan_ver on public.fuera_plan for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists fplan_crear on public.fuera_plan;
create policy fplan_crear on public.fuera_plan for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists fplan_cambiar on public.fuera_plan;
create policy fplan_cambiar on public.fuera_plan for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero')) with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists fplan_borrar on public.fuera_plan;
create policy fplan_borrar on public.fuera_plan for delete to authenticated using (mi_rol() = 'admin');

-- W que no está en los pedidos: la jefa la escribe y se crea un pedido provisional MANUAL-<W>.
create or replace function public.agregar_w_manual(p_w text, p_estilo text, p_cantidad int, p_centro text)
returns text language plpgsql security definer set search_path = public as $$
declare v_task text; v_w text := upper(trim(p_w));
begin
  if mi_rol() not in ('admin','supervisor','ingeniero','operativo','jefa') then raise exception 'Sin permiso'; end if;
  if mi_rol() = 'jefa' and p_centro is distinct from mi_modulo() then raise exception 'Solo puedes agregar en tu módulo'; end if;
  if v_w is null or v_w = '' then raise exception 'Escribe la W'; end if;
  select task_id into v_task from public.pedidos where upper(w) = v_w or upper(w) = 'WH/MO/' || v_w limit 1;
  if v_task is null then
    v_task := 'MANUAL-' || regexp_replace(v_w, '[^A-Z0-9]', '', 'g');
    insert into public.pedidos (task_id, w, estilo, cantidad, estado, etapa)
    values (v_task, v_w, nullif(trim(p_estilo), ''), p_cantidad, 'manual', 'Agregada en planta')
    on conflict (task_id) do nothing;
  end if;
  return v_task;
end $$;
revoke all on function public.agregar_w_manual(text, text, int, text) from public, anon;
grant execute on function public.agregar_w_manual(text, text, int, text) to authenticated;

-- Unir una W provisional con la W real que llegó de Odoo: pasa sus tiempos y tallas a la real.
create or replace function public.unir_w_manual(p_manual text, p_real text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if mi_rol() not in ('admin','supervisor','ingeniero') then raise exception 'Sin permiso'; end if;
  if p_manual not like 'MANUAL-%' then raise exception 'Solo se unen W provisionales'; end if;
  if not exists (select 1 from public.pedidos where task_id = p_real) then raise exception 'La W de Odoo no existe'; end if;
  update public.registros set task_id = p_real where task_id = p_manual;
  update public.fuera_plan set task_id = p_real where task_id = p_manual;
  insert into public.pedido_tallas (task_id, talla, orden, pedido, cortado, validado_por, validado_en)
    select p_real, talla, orden, pedido, cortado, validado_por, validado_en from public.pedido_tallas where task_id = p_manual
    on conflict (task_id, talla) do nothing;
  delete from public.pedido_tallas where task_id = p_manual;
  delete from public.rutas where task_id = p_manual;
  delete from public.plan where task_id = p_manual;
  delete from public.pedidos where task_id = p_manual;
end $$;
revoke all on function public.unir_w_manual(text, text) from public, anon;
grant execute on function public.unir_w_manual(text, text) to authenticated;
