-- 017: la carga de tallas del pedido queda en el historial de cargas
alter table public.cargas drop constraint if exists cargas_tipo_check;
alter table public.cargas add constraint cargas_tipo_check check (tipo in ('tareas','ots','sam','plan','fotos','metas','tallas'));
