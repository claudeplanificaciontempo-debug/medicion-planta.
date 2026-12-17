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
igual(ro[0], { w: 'WH/MO/23498', centro: 'CORTE Y BODEGA', duracion_real: 25.633333333333333, estado_duracion: 'Retrasada', fecha_inicio: '2025-12-01T09:44:37-05:00', fecha_fin: '2025-12-01T10:40:15-05:00', empleados: 1, puntadas: 0, operacion: 'CORTE', cantidad: 14, produccion_total: 14, estado: 'Terminado', fase: ro[0].fase }, 'OT 1');
igual(L.num('1.200,5'), 1200.5, 'miles y decimales'); igual(L.num('1,200.5'), 1200.5, 'miles y decimales 2');
igual(L.num('3,5'), 3.5, 'coma decimal');
igual(L.fecha('8/1/2027'), '2027-01-08', 'fecha d/m/a');
igual(L.minutosEntre('07:50', '16:20'), 510, 'minutos');
const plan = L.leerPlan([{ Fecha: '2026-12-17', Modulo: 'Modulo 3', W: 'WH/MO/1', Unidades: '600' }], ['Fecha', 'Modulo', 'W', 'Unidades']);
{ const p2 = L.leerPlan([{ Fecha: '2026-12-17', Módulo: 'Modulo 3', W: 'WH/MO/1' }, { Fecha: '2026-12-18', Módulo: 'Modulo 3', W: '' }], ['Fecha', 'Módulo', 'W']);
  console.log('plan solo con W:', p2.length === 1 && p2[0].w === 'WH/MO/1' && p2[0].unidades === null && p2[0].centro === 'MODULO 3' ? 'ok' : 'FALLA ' + JSON.stringify(p2)); }
{ const p3 = L.leerPlan([{ 'Orden de producción': 'WH/MO/30394', 'Modulos': 'Modulo 10' }, { 'Orden de producción': '', 'Modulos': 'Modulo 2' }], ['Orden de producción', 'Modulos'], '2026-12-14');
  console.log('plan semanal:', p3.length === 1 && p3[0].fecha === '2026-12-14' && p3[0].centro === 'MODULO 10' && p3[0].w === 'WH/MO/30394' ? 'ok' : 'FALLA ' + JSON.stringify(p3));
  let err = ''; try { L.leerPlan([{ 'Orden de producción': 'WH/MO/1', 'Modulos': 'Modulo 1' }], ['Orden de producción', 'Modulos']); } catch (e) { err = e.message; }
  console.log('plan sin fecha ni semana pide fecha:', /fecha/.test(err) ? 'ok' : 'FALLA'); }
igual(plan, [{ fecha: '2026-12-17', centro: 'MODULO 3', w: 'WH/MO/1', estilo: null, unidades: 600 }], 'plan');
const res = L.resumir([{ centro: 'MODULO 3', unidades: 1100, sam: 3.5, minutos_producidos: 3850, minutos_disponibles: 4800, minutos_perdidos: 20 }], [{ centro: 'MODULO 3', unidades: 1200 }], x => x.centro);
igual(Math.round(res[0].eficiencia * 1000) / 1000, 0.802, 'eficiencia 80 %');
igual(Math.round(res[0].eficacia * 1000) / 1000, 0.917, 'eficacia');
console.log(`ok ${ok}, fallas ${mal}`);
// --- 16-dic: metas, controles y ritmo del día
let ok2 = 0, mal2 = 0;
function igual2(a, b, txt) { if (JSON.stringify(a) === JSON.stringify(b)) ok2++; else { mal2++; console.log('FALLA', txt, JSON.stringify(a), JSON.stringify(b)); } }
igual2(L.normCentro('M3'), 'MODULO 3', 'M3'); igual2(L.normCentro('Módulo 11'), 'MODULO 11', 'Módulo 11'); igual2(L.normCentro('corte y bodega'), 'CORTE Y BODEGA', 'otro centro');
igual2(L.leerMetas([{ Fecha: '17/12/2026', 'Mód.': 'M1', Meta: '960', 'Efic. meta': '75' }, { Fecha: '17/12/2026', 'Mód.': 'M2', Meta: '1.190', 'Efic. meta': '0,8' }], ['Fecha', 'Mód.', 'Meta', 'Efic. meta']),
  [{ fecha: '2026-12-17', centro: 'MODULO 1', periodo: 'dia', unidades: 960, eficiencia: 75 }, { fecha: '2026-12-17', centro: 'MODULO 2', periodo: 'dia', unidades: 1190, eficiencia: 80 }], 'metas');
const base = { task_id: 'a', hora_inicio: '07:50', hora_fin: '16:20', minutos_trabajados: 480, personas: 10, unidades: 1100, sam: 3.5, minutos_perdidos: 0, minutos_ausentismo: 0 };
igual2(L.revisarRegistro(base, [], { cantidad: 2000 }, 0), { bloqueos: [], avisos: [] }, 'registro normal sin avisos');
igual2(L.revisarRegistro(base, [{ task_id: 'a', hora_inicio: '07:50:00', hora_fin: '16:20:00', unidades: 1100, personas: 10 }], null, 0).bloqueos.length, 1, 'repetido se bloquea');
igual2(L.revisarRegistro({ ...base, unidades: 2000 }, [], null, 0).avisos.length, 1, 'eficiencia > 120 avisa');
igual2(L.revisarRegistro({ ...base, minutos_perdidos: 3000, minutos_ausentismo: 2000 }, [], null, 0).bloqueos.length, 1, 'perdidos > disponibles bloquea');
igual2(L.revisarRegistro({ ...base, hora_inicio: '12:00', minutos_trabajados: 230, unidades: 500 }, [{ task_id: 'b', hora_inicio: '07:50:00', hora_fin: '12:30:00', unidades: 300, personas: 9 }], null, 0).avisos.length, 2, 'cruce de horas y personas distintas');
igual2(L.avanceJornada('07:50'), 0, 'ritmo inicio'); igual2(L.avanceJornada('16:20'), 1, 'ritmo fin');
igual2(Math.round(L.avanceJornada('12:15') * 480), 250, 'ritmo en la comida'); igual2(Math.round(L.avanceJornada('14:00') * 480), 340, 'ritmo 14:00');
igual2(L.leerMetas([{ Fecha: '16/12/2026', Centro: 'CORTE Y BODEGA', Meta: '5000', Periodo: 'Semanal' }], ['Fecha', 'Centro', 'Meta', 'Periodo']),
  [{ fecha: '2026-12-14', centro: 'CORTE Y BODEGA', periodo: 'semana', unidades: 5000, eficiencia: null }], 'metas semanales');
console.log('períodos:', L.inicioPeriodo('2026-12-16', 'semana') === '2026-12-14' && L.finPeriodo('2026-12-01', 'mes') === '2026-12-31' ? 'ok' : 'FALLA');
console.log(`metas y controles: ok ${ok2}, fallas ${mal2}`);
// --- 17-dic: OT de Odoo por validar
let ok3 = 0, mal3 = 0;
function igual3(a, b, txt) { if (JSON.stringify(a) === JSON.stringify(b)) ok3++; else { mal3++; console.log('FALLA', txt, JSON.stringify(a), JSON.stringify(b)); } }
const otsL = L.leerOTs([{ 'Orden de fabricación': 'WH/MO/30260', 'Centro de producción': 'EMPAQUE', 'Duración real': '61.53', 'Estado Duración': 'Retrasada', 'Fecha de inicio': '2026-12-16 11:49:13', 'Fecha final': '2026-12-16 12:50:45', 'Nro. Empleados': '2', 'Producción Total': '114.0', 'Estado': 'Terminado', 'Fase': '8Empaque' }],
  ['Orden de fabricación', 'Centro de producción', 'Duración real', 'Estado Duración', 'Fecha de inicio', 'Fecha final', 'Nro. Empleados', 'Producción Total', 'Estado', 'Fase']);
igual3([otsL[0].estado, otsL[0].fase, otsL[0].estado_duracion], ['Terminado', '8Empaque', 'Retrasada'], 'lee estado y fase');
const reg1 = L.otARegistro({ ...otsL[0], fecha_inicio: '2026-12-16T16:49:13+00:00', fecha_fin: '2026-12-16T17:50:45+00:00' }, 1, 't1');
igual3([reg1.fecha, reg1.hora_inicio, reg1.hora_fin, reg1.minutos_pausa, reg1.personas, reg1.unidades], ['2026-12-16', '11:49:13', '12:50:45', 0, 2, 114], 'OT del mismo día');
igual3(reg1.ot_clave, 'WH/MO/30260|EMPAQUE|' + Date.parse('2026-12-16T17:50:45+00:00'), 'clave');
const reg2 = L.otARegistro({ w: 'W2', centro: 'EMPAQUE', fecha_inicio: '2026-12-14T15:05:17+00:00', fecha_fin: '2026-12-15T19:26:50+00:00', duracion_real: 35.15, empleados: 2, produccion_total: 171, estado: 'Terminado' }, 1, 't2');
igual3([reg2.fecha, reg2.hora_inicio, reg2.hora_fin, reg2.personas], ['2026-12-15', '07:00:00', '07:35:00', 2.01], 'OT de varios días');
const reg3 = L.otARegistro({ w: 'W3', centro: 'EMPAQUE', fecha_inicio: '2026-12-15T19:36:17+00:00', fecha_fin: '2026-12-15T19:36:20+00:00', duracion_real: 33.05, empleados: 2, produccion_total: 152, estado: 'Terminado' }, 2, 't3');
igual3([reg3.hora_inicio, reg3.hora_fin, reg3.unidades], ['07:00:00', '07:33:00', 76], 'cerrada de golpe: minutos reales, unidades repartidas');
igual3([L.estadoOT({ estado: 'Terminado', fecha_fin: 'x' }), L.estadoOT({ estado: 'En progreso' }), L.estadoOT({ estado: 'Esperando componentes' }), L.otCerrada({ estado: 'En progreso', fecha_fin: null })], ['ok', 'proc', 'pend', false], 'estados');
console.log(`OT por validar: ok ${ok3}, fallas ${mal3}`);
process.exit(mal || mal2 || mal3 ? 1 : 0);
