-- 007: subir archivos y crear o cambiar centros queda solo para la administradora (pedido del 16-dic).
-- El operativo sigue: ve todo, registra, pone y edita SAM (también en masa), metas y rutas de un pedido.

do $$
declare t text;
begin
  foreach t in array array['cargas','pedidos','ots','plan','centros'] loop
    execute format('drop policy if exists %I on public.%I', t || '_crear', t);
    execute format('drop policy if exists %I on public.%I', t || '_cambiar', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.mi_rol() = ''admin'')', t || '_crear', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.mi_rol() = ''admin'') with check (public.mi_rol() = ''admin'')', t || '_cambiar', t);
  end loop;
end $$;

drop policy if exists fotos_subir on storage.objects;
drop policy if exists fotos_cambiar on storage.objects;
create policy fotos_subir on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and public.mi_rol() = 'admin');
create policy fotos_cambiar on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and public.mi_rol() = 'admin')
  with check (bucket_id = 'fotos' and public.mi_rol() = 'admin');
