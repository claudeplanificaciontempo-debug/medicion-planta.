// node test/prueba.js <tareas.csv> <ots.csv>
const fs = require('fs');
const L = require('../logica.js');
function csv(texto) {
  // lector simple de CSV con comillas
  const filas = []; let f = [], c = '', q = false;
  for (let i = 0; i < texto.length; i++) {
    const ch = texto[i];
    if (q) { if (ch === '"') { if (texto[i + 1] === '"') { c += '"'; i++; } else q = false; } else c += ch; }
    else if (ch === '"') q = true;
    else if (ch === ',') { f.push(c); c = ''; }
    else if (ch === '\n') { f.push(c.replace(/\r$/, '')); filas.push(f); f = []; c = ''; }
    else c += ch;
  }
  if (c || f.length) { f.push(c); filas.push(f); }
  const cab = filas.shift().map(x => x.replace(/^﻿/, ''));
  return { cab, filas: filas.filter(r => r.length > 1).map(r => Object.fromEntries(cab.map((h, i) => [h, r[i]]))) };
}
let ok = 0, mal = 0;
function igual(a, b, txt) { if (JSON.stringify(a) === JSON.stringify(b)) ok++; else { mal++; console.log('FALLA', txt, a, b); } }
const t = csv(fs.readFileSync(process.argv[2], 'utf8'));
const rt = L.leerTareas(t.filas, t.cab);
console.log('tareas', rt.pedidos.length, 'columnas', rt.columnas.join(','), 'avisos', rt.avisos.length);
const p0 = rt.pedidos[0];
igual(p0.w, 'WH/MO/29849', 'W'); igual(p0.cantidad, 78, 'cantidad'); igual(p0.fecha_entrega, '2026-10-26', 'fecha'); igual(p0.estilo, '4278', 'estilo');
igual(rt.pedidos.filter(p => p.w).length, 431, 'tareas con W');
const o = csv(fs.readFileSync(process.argv[3], 'utf8'));
const ro = L.leerOTs(o.filas, o.cab);
console.log('ots', ro.length);
igual(ro[0], { w: 'WH/MO/23498', centro: 'CORTE Y BODEGA', duracion_real: 25.633333333333333, estado_duracion: 'Retrasada', fecha_inicio: '2025-12-01T09:44:37-05:00', fecha_fin: '2025-12-01T10:40:15-05:00', empleados: 1, puntadas: 0, operacion: 'CORTE', cantidad: 14, produccion_total: 14 }, 'OT 1');
igual(L.num('1.200,5'), 1200.5, 'miles y decimales'); igual(L.num('1,200.5'), 1200.5, 'miles y decimales 2');
igual(L.num('3,5'), 3.5, 'coma decimal');
igual(L.fecha('8/1/2027'), '2027-01-08', 'fecha d/m/a');
igual(L.minutosEntre('07:50', '16:20'), 510, 'minutos');
const plan = L.leerPlan([{ Fecha: '2026-12-17', Modulo: 'Modulo 3', W: 'WH/MO/1', Unidades: '600' }], ['Fecha', 'Modulo', 'W', 'Unidades']);
igual(plan, [{ fecha: '2026-12-17', centro: 'MODULO 3', w: 'WH/MO/1', estilo: null, unidades: 600 }], 'plan');
const res = L.resumir([{ centro: 'MODULO 3', unidades: 1100, sam: 3.5, minutos_producidos: 3850, minutos_disponibles: 4800, minutos_perdidos: 20 }], [{ centro: 'MODULO 3', unidades: 1200 }], x => x.centro);
igual(Math.round(res[0].eficiencia * 1000) / 1000, 0.802, 'eficiencia 80 %');
igual(Math.round(res[0].eficacia * 1000) / 1000, 0.917, 'eficacia');
console.log(`ok ${ok}, fallas ${mal}`);
process.exit(mal ? 1 : 0);
