-- 056: Supervisora de área (pedido de Planificación, 29-dic). Es una jefa (registra solo en su centro, con las mismas reglas)
-- que además ve la reportería como Gerencia: Reportes, TV, Tiempos cerrados y Pedidos.
alter table public.perfiles add column if not exists ve_reportes boolean not null default false;
create or replace function public.mi_ve_reportes() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select ve_reportes from public.perfiles where id = auth.uid() and activo and rol = 'jefa'), false)
$$;
grant execute on function public.mi_ve_reportes() to authenticated;
-- Una política de lectura más en cada tabla que Gerencia puede leer (se suma a las que ya hay; no cambia ninguna).
do $$
declare t text;
begin
  for t in select distinct tablename from pg_policies where schemaname = 'public' and cmd = 'SELECT' and qual like '%''gerencia''%' loop
    execute format('drop policy if exists %I on public.%I', t || '_ver_reportes', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.mi_ve_reportes())', t || '_ver_reportes', t);
  end loop;
end $$;
-- La jefa o supervisora de un centro que se mide por persona (Pulido) también se puede crear con ID y PIN.
create or replace function public.crear_operario(p_codigo text, p_pin text, p_nombre text, p_rol text default 'operativo', p_modulo text default null)
 returns uuid language plpgsql security definer set search_path to 'public', 'extensions' as $function$
declare v_id uuid := gen_random_uuid(); v_cod text := lower(trim(p_codigo)); v_email text;
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede crear usuarios'; end if;
  if p_rol not in ('operativo','jefa','ingeniero','supervisor') then raise exception 'Permiso no válido'; end if;
  if p_rol = 'jefa' and not exists (select 1 from public.centros where nombre = p_modulo and (es_modulo or nombre = 'PULIDO')) then raise exception 'Escoge el módulo de la jefa'; end if;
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
end $function$;
