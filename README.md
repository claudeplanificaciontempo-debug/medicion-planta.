# Medición de tiempos y eficiencias de planta

Sistema puente para medir eficiencia y eficacia de los módulos de confección (y demás centros) mientras sale Infinity.

- Base de datos: Supabase, proyecto «Medicion Planta».
- Datos de entrada: exportaciones de Odoo de tareas (pedidos, llave = ID de tarea) y órdenes de trabajo (enlazadas por la W), SAM por estilo y centro, y el plan.
- Eficiencia = unidades × SAM ÷ (personas × minutos trabajados).
- Eficacia = unidades hechas ÷ unidades planificadas.

`sql/` guarda los cambios de la base de datos en orden.
