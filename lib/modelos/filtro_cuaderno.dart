// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Buscar en el cuaderno: por texto, por día, o las dos cosas.
//
// Aquí no hay nada de pantallas: se le dan los apuntes y devuelve los que
// pasan el filtro, así que se puede comprobar con tests sin pintar.

import 'package:aeris/modelos/nota.dart';

/// Lo que se está buscando ahora mismo.
class FiltroCuaderno {
  /// Texto libre. Busca en los títulos, en las notas y en lo apuntado durante
  /// las ejecuciones (lotes, muestras…).
  final String texto;

  /// Un día concreto, a medianoche. null = todos.
  final DateTime? dia;

  const FiltroCuaderno({this.texto = '', this.dia});

  bool get vacio => texto.trim().isEmpty && dia == null;

  FiltroCuaderno conTexto(String texto) => FiltroCuaderno(texto: texto, dia: dia);

  /// [dia] a null quita el filtro de día; el texto se mantiene.
  FiltroCuaderno conDia(DateTime? dia) =>
      FiltroCuaderno(texto: texto, dia: dia == null ? null : soloElDia(dia));
}

/// La medianoche de ese día: la clave con la que se agrupa y se compara.
DateTime soloElDia(DateTime fecha) => DateTime(fecha.year, fecha.month, fecha.day);

/// Para buscar sin que importen las mayúsculas ni los acentos: quien escribe
/// "seccion" con prisa espera encontrar "sección".
String normalizar(String texto) {
  const acentos = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c',
  };
  final minusculas = texto.toLowerCase();
  final salida = StringBuffer();
  for (final letra in minusculas.split('')) {
    salida.write(acentos[letra] ?? letra);
  }
  return salida.toString();
}

/// Todo el texto por el que se puede encontrar un apunte.
String textoBuscable(ItemCuaderno item) => switch (item) {
      ItemNota(:final nota) => '${nota.titulo}\n${nota.texto}',
      // De una ejecución interesa el protocolo y lo que se apuntó a mano:
      // el número de lote de la Taq es justo lo que se busca meses después
      ItemEjecucion(:final entrada) => [
          entrada.protocolo.nombreCompleto,
          for (final muestra in entrada.ejecucion.muestras) '${muestra.tipo} ${muestra.codigo}',
          for (final par in entrada.ejecucion.valoresIntroducidos.entries)
            '${par.key} ${par.value}',
        ].join('\n'),
    };

/// Los apuntes que pasan el filtro, en el mismo orden en que entraron.
List<ItemCuaderno> filtrarCuaderno(List<ItemCuaderno> items, FiltroCuaderno filtro) {
  if (filtro.vacio) return items;
  final dia = filtro.dia;
  // Se parte en palabras: "callo siembra" encuentra la nota que lleva las dos,
  // en cualquier orden, que es como se busca de memoria
  final palabras = normalizar(filtro.texto).split(RegExp(r'\s+')).where((p) => p.isNotEmpty);

  return [
    for (final item in items)
      if (dia == null || soloElDia(item.fecha) == dia)
        // normalizar una vez por apunte, no una por palabra buscada
        if (palabras.isEmpty || _tieneTodas(normalizar(textoBuscable(item)), palabras)) item,
  ];
}

bool _tieneTodas(String donde, Iterable<String> palabras) =>
    palabras.every((palabra) => donde.contains(palabra));

/// Cuántos apuntes tiene cada día, para marcar el calendario.
Map<DateTime, int> apuntesPorDia(List<ItemCuaderno> items) {
  final cuenta = <DateTime, int>{};
  for (final item in items) {
    final dia = soloElDia(item.fecha);
    cuenta[dia] = (cuenta[dia] ?? 0) + 1;
  }
  return cuenta;
}

/// Un día del cuaderno con lo que se hizo.
typedef DiaCuaderno = ({DateTime dia, List<ItemCuaderno> items});

/// Parte la lista en días, manteniendo el orden que ya traía.
List<DiaCuaderno> agruparPorDia(List<ItemCuaderno> items) {
  final dias = <DiaCuaderno>[];
  for (final item in items) {
    final dia = soloElDia(item.fecha);
    if (dias.isEmpty || dias.last.dia != dia) {
      dias.add((dia: dia, items: [item]));
    } else {
      dias.last.items.add(item);
    }
  }
  return dias;
}

// ---------- Fechas en español ----------
//
// A mano, y no con intl, para no añadir una dependencia y un paquete de
// idiomas por diez palabras.

const _diasSemana = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// "jueves, 10 de diciembre de 2026", para las cabeceras de día.
String formatearDiaLargo(DateTime fecha) {
  final semana = _diasSemana[fecha.weekday - 1]; // weekday: lunes = 1
  return '$semana, ${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';
}

/// "diciembre de 2026", para la cabecera del calendario.
String formatearMes(DateTime fecha) => '${_meses[fecha.month - 1]} de ${fecha.year}';

/// "10 de diciembre", para la etiqueta del filtro.
String formatearDiaCorto(DateTime fecha) => '${fecha.day} de ${_meses[fecha.month - 1]}';
