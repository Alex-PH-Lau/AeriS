// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Una anotación libre del cuaderno: lo que escribirías en el margen o en una
// hoja suelta, sin que haya un protocolo ejecutándose.
//
// El texto va en Markdown, el mismo formato que los pasos, así que se escribe
// con el teclado normal y se ve con el mismo renderizador.

import 'package:aeris/modelos/ejecucion.dart';

class Nota {
  /// null mientras no se ha guardado nunca.
  final int? id;

  /// El día del trabajo que se anota, no el día en que se escribe: lo normal
  /// es redactar por la tarde lo de la mañana, o al día siguiente.
  final DateTime fecha;

  final String titulo;

  /// Markdown.
  final String texto;

  /// Cuándo se guardó por última vez. Sirve para avisar de que una nota se
  /// escribió un día y se retocó otro.
  final DateTime modificada;

  const Nota({
    this.id,
    required this.fecha,
    required this.titulo,
    required this.texto,
    required this.modificada,
  });

  /// Una nota en blanco, fechada ahora.
  factory Nota.nueva(DateTime ahora) =>
      Nota(fecha: ahora, titulo: '', texto: '', modificada: ahora);

  Nota copiar({
    DateTime? fecha,
    String? titulo,
    String? texto,
    DateTime? modificada,
  }) =>
      Nota(
        id: id,
        fecha: fecha ?? this.fecha,
        titulo: titulo ?? this.titulo,
        texto: texto ?? this.texto,
        modificada: modificada ?? this.modificada,
      );

  /// Lo que falta para poder guardarla.
  List<String> problemas() {
    final lista = <String>[];
    if (titulo.trim().isEmpty) lista.add('La nota necesita un título.');
    if (texto.trim().isEmpty) lista.add('La nota está vacía.');
    return lista;
  }

  /// Si se ha retocado después del día que anota.
  bool get retocada => modificada.difference(fecha).inHours.abs() >= 24;

  /// Las primeras palabras del texto, para la lista del cuaderno. Se quitan
  /// las marcas de Markdown: en una línea de resumen estorban más que ayudan.
  String get resumen {
    final plano = texto
        // De un enlace o una imagen se queda el texto, no la dirección
        .replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\([^)]*\)'), (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'[*_`>#-]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return plano.length <= 120 ? plano : '${plano.substring(0, 119)}…';
  }

  Map<String, dynamic> toJson() => {
        'fecha': fecha.toIso8601String(),
        'titulo': titulo,
        'texto': texto,
        'modificada': modificada.toIso8601String(),
      };

  /// El id no viaja en el JSON: lo pone la base de datos de cada dispositivo.
  factory Nota.fromJson(Map<String, dynamic> json) {
    final fecha = DateTime.parse(json['fecha'] as String);
    return Nota(
      fecha: fecha,
      titulo: json['titulo'] as String,
      texto: json['texto'] as String,
      modificada: switch (json['modificada']) {
        final String cuando => DateTime.parse(cuando),
        _ => fecha, // copias de antes de la lección 34
      },
    );
  }
}

// ---------- El cuaderno, con las dos clases de apunte ----------

/// Lo que aparece en el cuaderno: ejecuciones de protocolos y notas libres,
/// mezcladas. Con una clase sellada, el switch que las pinta no se puede
/// olvidar de ninguna de las dos.
sealed class ItemCuaderno {
  /// La fecha por la que se ordena.
  DateTime get fecha;

  const ItemCuaderno();
}

final class ItemEjecucion extends ItemCuaderno {
  final EntradaCuaderno entrada;

  const ItemEjecucion(this.entrada);

  @override
  DateTime get fecha => entrada.ejecucion.inicio;
}

final class ItemNota extends ItemCuaderno {
  final Nota nota;

  const ItemNota(this.nota);

  @override
  DateTime get fecha => nota.fecha;
}

/// Mezcla las dos listas en una sola, la más reciente primero.
List<ItemCuaderno> mezclarCuaderno(
  List<EntradaCuaderno> ejecuciones,
  List<Nota> notas,
) {
  final items = <ItemCuaderno>[
    for (final entrada in ejecuciones) ItemEjecucion(entrada),
    for (final nota in notas) ItemNota(nota),
  ];
  items.sort((a, b) {
    final porFecha = b.fecha.compareTo(a.fecha);
    if (porFecha != 0) return porFecha;
    // A la misma hora hace falta un desempate fijo: List.sort no es estable,
    // y sin él la lista bailaría entre una recarga y otra
    return _desempate(a).compareTo(_desempate(b));
  });
  return items;
}

String _desempate(ItemCuaderno item) => switch (item) {
      // Primero la ejecución, que es el apunte principal, y luego las notas
      ItemEjecucion(:final entrada) => 'a${entrada.id.toString().padLeft(12, '0')}',
      ItemNota(:final nota) => 'b${nota.id.toString().padLeft(12, '0')}',
    };
