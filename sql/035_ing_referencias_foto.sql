-- Foto propia de la referencia (para referencias nuevas sin W)
alter table public.ing_referencias add column if not exists foto_path text;
