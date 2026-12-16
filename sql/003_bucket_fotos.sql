-- Aplicada el 16-dic-2026: carpeta privada de fotos (máx. 1 MB por foto)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos','fotos', false, 1048576, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
create policy fotos_ver on storage.objects for select to authenticated using (bucket_id = 'fotos' and public.mi_rol() in ('admin','gerencia','operativo'));
create policy fotos_subir on storage.objects for insert to authenticated with check (bucket_id = 'fotos' and public.mi_rol() in ('admin','operativo'));
create policy fotos_cambiar on storage.objects for update to authenticated using (bucket_id = 'fotos' and public.mi_rol() in ('admin','operativo')) with check (bucket_id = 'fotos' and public.mi_rol() in ('admin','operativo'));
create policy fotos_borrar on storage.objects for delete to authenticated using (bucket_id = 'fotos' and public.mi_rol() = 'admin');
