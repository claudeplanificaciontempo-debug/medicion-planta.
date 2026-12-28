-- 042: un centro que la ruta de Odoo pide pero la referencia no lleva se marca como 'No aplica' (sam = 0, la nota dice el motivo).
alter table public.sam drop constraint if exists sam_sam_check;
alter table public.sam add constraint sam_sam_check check (sam > 0 or (sam = 0 and nota like 'No aplica%'));
