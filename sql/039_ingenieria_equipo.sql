-- Ingeniería abierta a supervisores e ingenieros (Gerencia solo mira). Nadie más que la administradora borra:
-- los demás piden el borrado en "solicitudes" y la administradora lo aprueba. Quién revisa los cambios: perfiles.revisa_ing.
alter table public.perfiles add column if not exists revisa_ing boolean not null default false;
update public.perfiles set revisa_ing = true where nombre = 'Jordan Tobar';

do $$ declare t text; begin
  foreach t in array array['ing_operaciones','ing_referencias','ing_ref_ops','ing_config'] loop
    execute format('drop policy if exists %I on public.%I', t || '_leer', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.mi_rol() = any (array[''admin'',''gerencia'',''supervisor'',''ingeniero'']))', t || '_leer', t);
  end loop;
  foreach t in array array['ing_operaciones','ing_referencias','ing_ref_ops'] loop
    execute format('drop policy if exists %I on public.%I', t || '_equipo_crear', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.mi_rol() = any (array[''supervisor'',''ingeniero'']))', t || '_equipo_crear', t);
    execute format('drop policy if exists %I on public.%I', t || '_equipo_cambiar', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.mi_rol() = any (array[''supervisor'',''ingeniero''])) with check (public.mi_rol() = any (array[''supervisor'',''ingeniero'']))', t || '_equipo_cambiar', t);
  end loop;
end $$;
-- La hoja de una referencia se guarda reemplazando sus líneas: el equipo puede rehacer las líneas, no borrar operaciones ni referencias.
drop policy if exists ing_ref_ops_equipo_rehacer on public.ing_ref_ops;
create policy ing_ref_ops_equipo_rehacer on public.ing_ref_ops for delete to authenticated using (public.mi_rol() = any (array['supervisor','ingeniero']));

-- Fotos de referencias: también los ingenieros pueden subirlas
drop policy if exists fotos_subir on storage.objects;
create policy fotos_subir on storage.objects for insert to authenticated with check (bucket_id = 'fotos' and public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists fotos_cambiar on storage.objects;
create policy fotos_cambiar on storage.objects for update to authenticated using (bucket_id = 'fotos' and public.mi_rol() = any (array['admin','supervisor','ingeniero'])) with check (bucket_id = 'fotos' and public.mi_rol() = any (array['admin','supervisor','ingeniero']));

-- Solicitudes de borrado (o de unir operaciones repetidas) que aprueba la administradora
create table if not exists public.solicitudes (
  id bigint generated always as identity primary key,
  tipo text not null,            -- borrar_operacion | unir_operacion
  clave text,                    -- id de la operación (o "a>b" para unir)
  detalle text,
  motivo text not null,
  por uuid not null default auth.uid(),
  por_nombre text,
  en timestamptz not null default now(),
  estado text not null default 'pendiente',   -- pendiente | aprobada | rechazada
  resuelto_por uuid,
  resuelto_nombre text,
  resuelto_en timestamptz
);
alter table public.solicitudes enable row level security;
drop policy if exists solicitudes_crear on public.solicitudes;
create policy solicitudes_crear on public.solicitudes for insert to authenticated with check (por = auth.uid() and estado = 'pendiente' and public.mi_rol() = any (array['admin','supervisor','ingeniero']));
drop policy if exists solicitudes_ver on public.solicitudes;
create policy solicitudes_ver on public.solicitudes for select to authenticated using (public.mi_rol() = 'admin' or por = auth.uid() or exists (select 1 from public.perfiles p where p.id = auth.uid() and p.revisa_ing));
drop policy if exists solicitudes_resolver on public.solicitudes;
create policy solicitudes_resolver on public.solicitudes for update to authenticated using (public.mi_rol() = 'admin') with check (public.mi_rol() = 'admin');

-- Quién revisa: la administradora puede marcarlo en Usuarios (la política de perfiles para admin ya lo permite)
