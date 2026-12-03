// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Recuento en cámara (Neubauer, Fuchs-Rosenthal…) y lo que sale de él:
// la densidad de la suspensión y cuánto hay que diluirla.
//
// Toda la cuenta es una regla de tres con dos cambios de unidad, y está aquí
// suelta para poder comprobarla con tests sin tocar pantallas.

import 'dart:math';

/// Cómo se llega a la densidad objetivo.
enum ModoAjuste {
  /// Se añade disolvente a lo que ya hay. Para cuando la suspensión se queda
  /// en el mismo tampón.
  diluir('Diluir añadiendo'),

  /// Se centrifuga y se resuspende en el volumen que sale. Es lo que hay que
  /// hacer cuando se cambia de tampón (de W5 a MMG, por ejemplo): añadir MMG
  /// sobre el W5 no deja a los protoplastos en MMG.
  resuspender('Centrifugar y resuspender');

  const ModoAjuste(this.etiqueta);
  final String etiqueta;
}

/// Lo que se saca de un recuento. Los campos opcionales solo tienen valor si
/// el paso lleva configurada una densidad objetivo (o un volumen de alícuota).
class ResultadoRecuento {
  /// Media de células por cuadro contado.
  final double media;

  /// Densidad de la suspensión, en células/mL.
  final double porMl;

  /// Células que hay en toda la suspensión.
  final double total;

  /// Volumen (µL) que tendría la suspensión a la densidad objetivo.
  final double? volumenFinal;

  /// Disolvente que hay que añadir (µL). Negativo = sobra volumen: hay que
  /// centrifugar y resuspender en menos.
  final double? volumenAnadir;

  /// Alícuotas que salen y células que lleva cada una.
  final int? alicuotas;
  final double? celulasPorAlicuota;

  const ResultadoRecuento({
    required this.media,
    required this.porMl,
    required this.total,
    this.volumenFinal,
    this.volumenAnadir,
    this.alicuotas,
    this.celulasPorAlicuota,
  });

  /// Si hay que quitar volumen en vez de añadirlo.
  bool get hayQueConcentrar => (volumenAnadir ?? 0) < -1e-9;
}

/// [cuentas]: células contadas en cada cuadro.
/// [volumenCuadro]: µL que cabe en un cuadro (Neubauer: 1×1×0,1 mm = 0,1 µL).
/// [dilucion]: 10 si se contó una dilución 1:10; 1 si se contó sin diluir.
/// [volumenSuspension]: µL en los que está la suspensión ahora.
ResultadoRecuento calcularRecuento({
  required List<double> cuentas,
  required double volumenCuadro,
  required double dilucion,
  required double volumenSuspension,
  double? densidadObjetivo,
  double? volumenAlicuota,
}) {
  final media = cuentas.isEmpty ? 0.0 : cuentas.reduce((a, b) => a + b) / cuentas.length;

  // células/µL en la cámara → por mL → deshacer la dilución del recuento
  final porMl = volumenCuadro <= 0 ? 0.0 : media / volumenCuadro * 1000 * dilucion;
  final total = porMl * volumenSuspension / 1000; // µL → mL

  if (densidadObjetivo == null || densidadObjetivo <= 0) {
    return ResultadoRecuento(media: media, porMl: porMl, total: total);
  }

  final volumenFinal = total / densidadObjetivo * 1000; // mL → µL
  return ResultadoRecuento(
    media: media,
    porMl: porMl,
    total: total,
    volumenFinal: volumenFinal,
    volumenAnadir: volumenFinal - volumenSuspension,
    alicuotas: volumenAlicuota == null || volumenAlicuota <= 0
        ? null
        : (volumenFinal / volumenAlicuota).floor(),
    celulasPorAlicuota:
        volumenAlicuota == null || volumenAlicuota <= 0 ? null : densidadObjetivo * volumenAlicuota / 1000,
  );
}

const _superindices = ['⁰', '¹', '²', '³', '⁴', '⁵', '⁶', '⁷', '⁸', '⁹'];

/// Un número de células como se escribe en los protocolos: 2.5 × 10⁵.
/// Por debajo de mil no merece la pena: 250 células son 250 células.
String formatearCelulas(double n) {
  if (!n.isFinite || n <= 0) return '0';
  if (n < 1000) return _redondear(n, 1);

  var exponente = (log(n) / ln10).floor();
  var mantisa = n / pow(10, exponente);
  // log10(1e6) puede salir 5.999…: sin esto se vería "10 × 10⁵"
  if (mantisa >= 9.9995) {
    mantisa /= 10;
    exponente += 1;
  }
  final digitos = exponente.toString().split('').map((d) => _superindices[int.parse(d)]).join();
  return '${_redondear(mantisa, 2)} × 10$digitos';
}

/// Número sin ceros que sobran: 2.50 → "2.5", 3.00 → "3".
String _redondear(double valor, int decimales) {
  final texto = valor.toStringAsFixed(decimales);
  if (!texto.contains('.')) return texto;
  return texto.replaceFirst(RegExp(r'\.?0+$'), '');
}
