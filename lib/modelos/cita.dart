// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// La agenda: lo que toca hacer, por días.
//
// Son dos cosas distintas con la misma pinta:
// - Las ejecuciones APARCADAS por una espera (lección 37). Su fecha la pone el
//   protocolo, no tú, y al llegar el día se continúan donde se quedaron.
// - Las CITAS, que programas tú para un día: "el jueves, subcultivar".
//
// Una clase sellada las junta en una lista sin que se puedan confundir.

import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';

/// Qué significa la fecha de una cita.
enum TipoFecha {
  /// Toca ese día y no otro: una siembra, una visita al invernadero.
  eseDia('Ese día', 'El'),

  /// Hay que hacerlo antes de ese día, cualquier día vale: una fecha límite.
  antesDe('Antes de ese día', 'Antes del');

  const TipoFecha(this.etiqueta, this.preposicion);

  /// Lo que se lee en el desplegable del editor.
  final String etiqueta;

  /// Lo que se lee delante de la fecha en la tarjeta.
  final String preposicion;
}

/// Algo que has programado para un día.
class Cita {
  /// null mientras no se ha guardado.
  final int? id;

  /// El día (y la hora, si la pusiste) en que toca.
  final DateTime cuando;

  /// Si [cuando] es el día exacto o una fecha límite.
  final TipoFecha tipo;

  final String titulo;

  /// Si la cita es para ejecutar un protocolo concreto, su id. null = solo
  /// un recordatorio.
  final String? protocoloId;

  final String nota;

  /// Cuándo se dio por hecha. null = pendiente.
  final DateTime? hecha;

  const Cita({
    this.id,
    required this.cuando,
    this.tipo = TipoFecha.eseDia,
    required this.titulo,
    this.protocoloId,
    this.nota = '',
    this.hecha,
  });

  bool get pendiente => hecha == null;

  Cita copiar({
    DateTime? cuando,
    TipoFecha? tipo,
    String? titulo,
    String? protocoloId,
    bool sinProtocolo = false,
    String? nota,
    DateTime? hecha,
    bool sinHacer = false,
  }) =>
      Cita(
        id: id,
        cuando: cuando ?? this.cuando,
        tipo: tipo ?? this.tipo,
        titulo: titulo ?? this.titulo,
        protocoloId: sinProtocolo ? null : (protocoloId ?? this.protocoloId),
        nota: nota ?? this.nota,
        hecha: sinHacer ? null : (hecha ?? this.hecha),
      );

  List<String> problemas() =>
      titulo.trim().isEmpty ? ['La cita necesita un título.'] : const [];

  Map<String, dynamic> toJson() {
    final protocoloId = this.protocoloId;
    final hecha = this.hecha;
    return {
      'cuando': cuando.toIso8601String(),
      if (tipo != TipoFecha.eseDia) 'tipo': tipo.name,
      'titulo': titulo,
      if (protocoloId != null) 'protocoloId': protocoloId,
      if (nota.isNotEmpty) 'nota': nota,
      if (hecha != null) 'hecha': hecha.toIso8601String(),
    };
  }

  /// El id no viaja: lo pone la base de datos de cada dispositivo.
  factory Cita.fromJson(Map<String, dynamic> json) => Cita(
        cuando: DateTime.parse(json['cuando'] as String),
        // Si falta, es del día exacto: así se leen las citas de la 38
        tipo: TipoFecha.values.firstWhere(
          (t) => t.name == json['tipo'],
          orElse: () => TipoFecha.eseDia,
        ),
        titulo: json['titulo'] as String,
        protocoloId: json['protocoloId'] as String?,
        nota: json['nota'] as String? ?? '',
        hecha: switch (json['hecha']) {
          final String cuando => DateTime.parse(cuando),
          _ => null,
        },
      );
}

// ---------- Lo que se ve en la agenda ----------

sealed class ItemAgenda {
  /// La fecha que trae puesta: el día en que toca, o la fecha límite.
  DateTime get cuando;

  /// Qué se lee en la lista.
  String get titulo;

  /// Si [cuando] es una fecha límite y no un día exacto. Las esperas nunca lo
  /// son: el cultivo no está listo antes de tiempo.
  bool get esLimite;

  const ItemAgenda();
}

/// Una ejecución aparcada por una espera.
final class ItemEspera extends ItemAgenda {
  final EntradaCuaderno entrada;

  const ItemEspera(this.entrada);

  @override
  DateTime get cuando => entrada.ejecucion.volverEl!;

  @override
  String get titulo => entrada.protocolo.nombre;

  @override
  bool get esLimite => false;
}

/// Algo programado a mano.
final class ItemCita extends ItemAgenda {
  final Cita cita;

  const ItemCita(this.cita);

  @override
  DateTime get cuando => cita.cuando;

  @override
  String get titulo => cita.titulo;

  @override
  bool get esLimite => cita.tipo == TipoFecha.antesDe;
}

// ---------- En qué día de la lista sale cada cosa ----------
//
// La regla, que es la idea de toda la pantalla:
//
// - Lo de un DÍA EXACTO sale ese día y ningún otro. Si hoy programas algo para
//   el lunes, lo ves bajo el lunes, no bajo hoy.
// - Lo de FECHA LÍMITE sale HOY, todos los días, hasta que lo marques o venza.
//   Es lo contrario que lo anterior y por el mismo motivo: si cualquier día
//   vale, el día útil es el primero, y verlo cada mañana es justo lo que hace
//   que no se te pase.
// - Lo VENCIDO sale arriba, en su propio bloque.

/// Si se le ha pasado la fecha.
bool estaAtrasado(ItemAgenda item, DateTime ahora) =>
    soloElDia(item.cuando).isBefore(soloElDia(ahora));

/// El día de la lista en el que sale.
DateTime diaEnLaAgenda(ItemAgenda item, DateTime ahora) {
  final dia = soloElDia(item.cuando);
  final hoy = soloElDia(ahora);
  // Una fecha límite se puede atender ya, así que sube a hoy
  if (item.esLimite && dia.isAfter(hoy)) return hoy;
  return dia;
}

/// Junta las esperas y las citas pendientes, de lo más urgente a lo más lejano.
List<ItemAgenda> mezclarAgenda(List<EntradaCuaderno> cuaderno, List<Cita> citas) {
  final items = <ItemAgenda>[
    for (final entrada in cuaderno)
      if (entrada.ejecucion.estado == EstadoEjecucion.enEspera &&
          entrada.ejecucion.volverEl != null)
        ItemEspera(entrada),
    for (final cita in citas)
      if (cita.pendiente) ItemCita(cita),
  ];
  items.sort((a, b) {
    final porFecha = a.cuando.compareTo(b.cuando); // lo más urgente primero
    if (porFecha != 0) return porFecha;
    return _desempate(a).compareTo(_desempate(b));
  });
  return items;
}

String _desempate(ItemAgenda item) => switch (item) {
      ItemEspera(:final entrada) => 'a${entrada.id.toString().padLeft(12, '0')}',
      ItemCita(:final cita) => 'b${cita.id.toString().padLeft(12, '0')}',
    };

/// Un día de la agenda con lo que toca. [dia] vale null en el bloque de lo
/// atrasado, que no es un día sino un cajón.
typedef GrupoAgenda = ({DateTime? dia, List<ItemAgenda> items});

/// Parte la lista en días. No se recorre en orden como en el cuaderno: una
/// fecha límite lejana sube a hoy, así que el día de la lista no va en el mismo
/// orden que la fecha y hay que agrupar por clave.
List<GrupoAgenda> agruparAgenda(List<ItemAgenda> items, DateTime ahora) {
  final atrasados = <ItemAgenda>[];
  final porDia = <DateTime, List<ItemAgenda>>{};
  for (final item in items) {
    if (estaAtrasado(item, ahora)) {
      atrasados.add(item);
      continue;
    }
    (porDia[diaEnLaAgenda(item, ahora)] ??= []).add(item);
  }
  final dias = porDia.keys.toList()..sort((a, b) => a.compareTo(b));
  return [
    if (atrasados.isNotEmpty) (dia: null, items: atrasados),
    for (final dia in dias) (dia: dia, items: porDia[dia]!),
  ];
}

/// Cuántos apuntes tiene cada día: los puntitos del calendario.
Map<DateTime, int> agendaPorDia(List<ItemAgenda> items, DateTime ahora) {
  final cuenta = <DateTime, int>{};
  for (final item in items) {
    final dia = estaAtrasado(item, ahora)
        ? soloElDia(item.cuando) // lo vencido se queda en su día real
        : diaEnLaAgenda(item, ahora);
    cuenta[dia] = (cuenta[dia] ?? 0) + 1;
  }
  return cuenta;
}

/// Lo que toca hoy o se ha pasado: el número del botón de inicio.
int cuantasUrgen(List<ItemAgenda> items, DateTime ahora) {
  final hoy = soloElDia(ahora);
  return items
      .where((item) =>
          estaAtrasado(item, ahora) || diaEnLaAgenda(item, ahora) == hoy)
      .length;
}

/// La cabecera de un bloque: "Hoy", "Mañana" o el día entero.
String cabeceraDeDia(DateTime? dia, DateTime ahora) {
  if (dia == null) return 'Atrasado';
  final dias = dia.difference(soloElDia(ahora)).inDays;
  return switch (dias) {
    0 => 'Hoy · ${formatearDiaCorto(dia)}',
    1 => 'Mañana · ${formatearDiaCorto(dia)}',
    _ => formatearDiaLargo(dia),
  };
}
