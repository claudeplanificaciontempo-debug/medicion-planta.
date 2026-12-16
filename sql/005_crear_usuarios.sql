-- La administradora crea usuarios desde la página (correo, nombre, permiso y clave temporal) y puede cambiarles la clave.
create or replace function public.crear_usuario(p_email text, p_clave text, p_nombre text, p_rol text)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid := gen_random_uuid(); v_email text := lower(trim(p_email));
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede crear usuarios'; end if;
  if p_rol not in ('admin','gerencia','operativo') then raise exception 'Permiso no válido'; end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'Correo no válido'; end if;
  if length(coalesce(p_clave,'')) < 8 then raise exception 'La clave debe tener al menos 8 caracteres'; end if;
  if exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'Ya existe un usuario con ese correo'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
    crypt(p_clave, gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('nombre', p_nombre), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text, 'email',
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true), null, now(), now());
  update public.perfiles set nombre = coalesce(nullif(trim(p_nombre),''), nombre), rol = p_rol, activo = true where id = v_id;
  return v_id;
end $$;

create or replace function public.cambiar_clave_usuario(p_id uuid, p_clave text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede cambiar claves'; end if;
  if length(coalesce(p_clave,'')) < 8 then raise exception 'La clave debe tener al menos 8 caracteres'; end if;
  update auth.users set encrypted_password = crypt(p_clave, gen_salt('bf')), updated_at = now(),
    email_confirmed_at = coalesce(email_confirmed_at, now()) where id = p_id;
end $$;

revoke execute on function public.crear_usuario(text,text,text,text) from anon, public;
revoke execute on function public.cambiar_clave_usuario(uuid,text) from anon, public;
grant execute on function public.crear_usuario(text,text,text,text) to authenticated;
grant execute on function public.cambiar_clave_usuario(uuid,text) to authenticated;
