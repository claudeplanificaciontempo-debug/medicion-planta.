-- Operarios que entran con un ID y un PIN de 6 números (sin correo).
-- Por dentro la cuenta usa un correo interno: <id>@operario.planta.local
create or replace function public.crear_operario(p_codigo text, p_pin text, p_nombre text)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid := gen_random_uuid(); v_cod text := lower(trim(p_codigo)); v_email text;
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede crear usuarios'; end if;
  if v_cod !~ '^[a-z0-9._-]{1,30}$' then raise exception 'El ID solo puede tener letras, números, punto, guion o guion bajo (máximo 30)'; end if;
  if coalesce(p_pin,'') !~ '^[0-9]{6}$' then raise exception 'El PIN debe tener 6 números'; end if;
  v_email := v_cod || '@operario.planta.local';
  if exists (select 1 from auth.users where lower(email) = v_email) then raise exception 'Ya existe un operario con ese ID'; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change)
  values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
    crypt(p_pin, gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb, jsonb_build_object('nombre', p_nombre), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text, 'email',
    jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true), null, now(), now());
  update public.perfiles set nombre = coalesce(nullif(trim(p_nombre),''), nombre), rol = 'operativo', activo = true where id = v_id;
  return v_id;
end $$;

create or replace function public.cambiar_clave_usuario(p_id uuid, p_clave text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_email text;
begin
  if public.mi_rol() <> 'admin' then raise exception 'Solo la administradora puede cambiar claves'; end if;
  select lower(email) into v_email from auth.users where id = p_id;
  if v_email like '%@operario.planta.local' then
    if coalesce(p_clave,'') !~ '^[0-9]{6}$' then raise exception 'El PIN debe tener 6 números'; end if;
  elsif length(coalesce(p_clave,'')) < 8 then raise exception 'La clave debe tener al menos 8 caracteres'; end if;
  update auth.users set encrypted_password = crypt(p_clave, gen_salt('bf')), updated_at = now(),
    email_confirmed_at = coalesce(email_confirmed_at, now()) where id = p_id;
end $$;

revoke execute on function public.crear_operario(text,text,text) from anon, public;
grant execute on function public.crear_operario(text,text,text) to authenticated;
revoke execute on function public.cambiar_clave_usuario(uuid,text) from anon, public;
grant execute on function public.cambiar_clave_usuario(uuid,text) to authenticated;
