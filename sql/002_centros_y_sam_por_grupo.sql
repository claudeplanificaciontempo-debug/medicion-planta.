-- Aplicada el 16-dic-2026: los módulos usan el SAM de CONFECCION; 22 centros de Odoo
revoke execute on function public.mi_rol() from anon, public;
grant execute on function public.mi_rol() to authenticated;
alter table public.centros add column grupo_sam text;
-- (insert de los 22 centros y nueva vista v_registros: ver historial de migraciones en Supabase)
