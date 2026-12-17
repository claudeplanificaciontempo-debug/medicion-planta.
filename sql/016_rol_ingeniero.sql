-- Rol Ingeniero: valida Odoo, pone SAM, actualiza corte por tallas, registra ausentismo y ve reportes.
-- No sube archivos, no crea centros ni metas. Entra con ID y PIN igual que operarios y jefas.
alter table public.perfiles drop constraint if exists perfiles_rol_check;
alter table public.perfiles add constraint perfiles_rol_check check (rol in ('admin','gerencia','supervisor','ingeniero','operativo','jefa','pendiente'));

-- lectura
drop policy if exists asistencia_ver on public.asistencia;
create policy asistencia_ver on public.asistencia for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists ausencias_ver on public.ausencias;
create policy ausencias_ver on public.ausencias for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists cargas_ver on public.cargas;
create policy cargas_ver on public.cargas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo'));
drop policy if exists centros_ver on public.centros;
create policy centros_ver on public.centros for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));
drop policy if exists historial_ver on public.historial;
create policy historial_ver on public.historial for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo'));
drop policy if exists metas_ver on public.metas;
create policy metas_ver on public.metas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo'));
drop policy if exists fotos_ver on storage.objects;
create policy fotos_ver on storage.objects for select to authenticated using (bucket_id = 'fotos' and mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));
drop policy if exists ots_ver on public.ots;
create policy ots_ver on public.ots for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo'));
drop policy if exists ptallas_ver on public.pedido_tallas;
create policy ptallas_ver on public.pedido_tallas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));
drop policy if exists pedidos_ver on public.pedidos;
create policy pedidos_ver on public.pedidos for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));
drop policy if exists personas_ver on public.personas;
create policy personas_ver on public.personas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists plan_ver on public.plan;
create policy plan_ver on public.plan for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));
drop policy if exists registros_ver on public.registros;
create policy registros_ver on public.registros for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists rutas_ver on public.rutas;
create policy rutas_ver on public.rutas for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo'));
drop policy if exists sam_ver on public.sam;
create policy sam_ver on public.sam for select to authenticated using (mi_rol() in ('admin','gerencia','supervisor','ingeniero','operativo','jefa'));

-- escritura: ausentismo, corte por tallas, SAM y validar Odoo (registros)
drop policy if exists ausencias_crear on public.ausencias;
create policy ausencias_crear on public.ausencias for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists ausencias_cambiar on public.ausencias;
create policy ausencias_cambiar on public.ausencias for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero')) with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists ausencias_borrar on public.ausencias;
create policy ausencias_borrar on public.ausencias for delete to authenticated using (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists ptallas_crear on public.pedido_tallas;
create policy ptallas_crear on public.pedido_tallas for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists ptallas_cambiar on public.pedido_tallas;
create policy ptallas_cambiar on public.pedido_tallas for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero')) with check (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists ptallas_borrar on public.pedido_tallas;
create policy ptallas_borrar on public.pedido_tallas for delete to authenticated using (mi_rol() in ('admin','supervisor','ingeniero'));
drop policy if exists sam_crear on public.sam;
create policy sam_crear on public.sam for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero','operativo'));
drop policy if exists sam_cambiar on public.sam;
create policy sam_cambiar on public.sam for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero','operativo')) with check (mi_rol() in ('admin','supervisor','ingeniero','operativo'));
drop policy if exists registros_crear on public.registros;
create policy registros_crear on public.registros for insert to authenticated with check (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));
drop policy if exists registros_cambiar on public.registros;
create policy registros_cambiar on public.registros for update to authenticated using (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo())) with check (mi_rol() in ('admin','supervisor','ingeniero','operativo') or (mi_rol() = 'jefa' and centro = mi_modulo()));

-- Crear usuarios con ID y PIN también para ingenieros y supervisores
create or replace function public.crear_operario(p_codigo text, p_pin text, p_nombre text, p_rol text default 'operativo', p_modulo text default null)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid := gen_random_uuid(); v_cod text := lower(trim(p_codigo)); v_email text;
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede crear usuarios'; end if;
  if p_rol not in ('operativo','jefa','ingeniero','supervisor') then raise exception 'Permiso no válido'; end if;
  if p_rol = 'jefa' and not exists (select 1 from public.centros where nombre = p_modulo and es_modulo) then raise exception 'Escoge el módulo de la jefa'; end if;
  if v_cod !~ '^[a-z0-9._-]{1,30}$' then raise exception 'El ID solo puede tener letras, números, punto, guion o guion bajo (máximo 30)'; end if;
  if coalesce(p_pin,'') !~ '^[0-9]{6}$' then raise exception 'El PIN debe tener 6 números'; end if;
  v_email := v_cod || '@operario.planta.local';
  if exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'Ya existe un usuario con ese ID'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
    crypt(p_pin, gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('nombre', p_nombre), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text, 'email',
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true), null, now(), now());
  update public.perfiles set nombre = coalesce(nullif(trim(p_nombre),''), nombre), rol = p_rol,
    modulo = case when p_rol = 'jefa' then p_modulo end, activo = true where id = v_id;
  return v_id;
end $$;
