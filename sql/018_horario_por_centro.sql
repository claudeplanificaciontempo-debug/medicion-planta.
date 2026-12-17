-- Horario propio por centro o módulo. Vacío = usa el horario general de planta (config).
alter table public.centros add column if not exists hora_entrada text;
alter table public.centros add column if not exists hora_salida text;
alter table public.centros drop constraint if exists centros_horas_check;
alter table public.centros add constraint centros_horas_check check (
  (hora_entrada is null or hora_entrada ~ '^[0-2][0-9]:[0-5][0-9]$') and
  (hora_salida is null or hora_salida ~ '^[0-2][0-9]:[0-5][0-9]$') and
  (hora_entrada is null or hora_salida is null or hora_salida > hora_entrada)
);
