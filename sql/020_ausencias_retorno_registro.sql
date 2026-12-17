-- 020: quién y cuándo anotó el retorno de una persona; índice para el historial de ausentismo.
alter table public.ausencias add column if not exists vuelve_por uuid;
alter table public.ausencias add column if not exists vuelve_en timestamptz;
create index if not exists ausencias_fecha_idx on public.ausencias (fecha, centro);
