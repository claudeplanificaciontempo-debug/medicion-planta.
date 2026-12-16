-- 008: cuatro tipos de usuario (pedido del 16-dic, 17:20):
--   admin       : todo (usuarios y configuración incluidos)
--   gerencia    : solo ve
--   supervisor  : 2 personas; suben archivos, crean y cambian centros, ponen SAM y metas, registran y anulan; no usuarios
--   operativo   : el operario; ve reportes, registra y edita el SAM en masa
-- Borrar sigue siendo solo de la administradora.

alter table public.perfiles drop constraint if exists perfiles_rol_check;
alter table public.perfiles add constraint perfiles_rol_check
  check (rol in ('admin','gerencia','supervisor','operativo','pendiente'));

do $$
declare t text; escribe text;
begin
  foreach t in array array['cargas','centros','metas','ots','pedidos','plan','registros','rutas','sam'] loop
    execute format('drop policy if exists %I on public.%I', t || '_ver', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.mi_rol() in (''admin'',''gerencia'',''supervisor'',''operativo''))', t || '_ver', t);
    escribe := case when t in ('registros','rutas','sam') then '''admin'',''supervisor'',''operativo''' else '''admin'',''supervisor''' end;
    execute format('drop policy if exists %I on public.%I', t || '_crear', t);
    execute format('drop policy if exists %I on public.%I', t || '_cambiar', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.mi_rol() in (%s))', t || '_crear', t, escribe);
    execute format('create policy %I on public.%I for update to authenticated using (public.mi_rol() in (%s)) with check (public.mi_rol() in (%s))', t || '_cambiar', t, escribe, escribe);
  end loop;
end $$;

drop policy if exists historial_ver on public.historial;
create policy historial_ver on public.historial for select to authenticated
  using (public.mi_rol() in ('admin','gerencia','supervisor','operativo'));

drop policy if exists fotos_ver on storage.objects;
drop policy if exists fotos_subir on storage.objects;
drop policy if exists fotos_cambiar on storage.objects;
create policy fotos_ver on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and public.mi_rol() in ('admin','gerencia','supervisor','operativo'));
create policy fotos_subir on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and public.mi_rol() in ('admin','supervisor'));
create policy fotos_cambiar on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and public.mi_rol() in ('admin','supervisor'))
  with check (bucket_id = 'fotos' and public.mi_rol() in ('admin','supervisor'));

do $$
declare d text;
begin
  d := pg_get_functiondef('public.crear_usuario(text,text,text,text)'::regprocedure);
  d := replace(d, '(''admin'',''gerencia'',''operativo'')', '(''admin'',''gerencia'',''supervisor'',''operativo'')');
  execute d;
end $$;
