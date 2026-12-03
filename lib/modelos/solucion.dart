// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Preparar una solución (un tampón, un medio…) a partir de soluciones madre.
//
// Hay dos clases de componente:
//
// - Los que se PIPETEAN desde una solución madre. Se conoce la concentración
//   del STOCK y la FINAL que se quiere, y el volumen sale de C₁·V₁ = C₂·V₂:
//
//       V(componente) = V(total) × C(final) / C(stock)
//
// - Los que se PESAN (no tienen stock: son polvo). La masa sale de la
//   concentración final por el volumen que se prepara:
//
//       m(componente) = C(final en g/L) × V(total en L)
//
//   Un sólido no ocupa volumen en el cálculo: se disuelve y después se enrasa,
//   que es como lo escriben los protocolos ("completar hasta 20 mL").
//
// En los dos casos el disolvente (agua, otro tampón…) completa hasta el total.

import 'dart:math';

/// Concentraciones que se pueden comparar entre sí (misma "magnitud").
/// No tiene sentido pasar de 1 M a 10 %: hay que saber la masa molar.
enum FamiliaUnidad { molar, porcentaje, veces, masaVolumen, actividad }

/// Cada unidad con su factor respecto a la unidad base de su familia.
enum UnidadConcentracion {
  molar('M', FamiliaUnidad.molar, 1),
  milimolar('mM', FamiliaUnidad.molar, 1e-3),
  micromolar('µM', FamiliaUnidad.molar, 1e-6),
  nanomolar('nM', FamiliaUnidad.molar, 1e-9),
  porcentaje('%', FamiliaUnidad.porcentaje, 1),
  veces('x', FamiliaUnidad.veces, 1), // 10x, 100x (inhibidores de proteasas, tampones)
  gramosLitro('mg/mL', FamiliaUnidad.masaVolumen, 1), // 1 mg/mL = 1 g/L
  microgramosMl('µg/mL', FamiliaUnidad.masaVolumen, 1e-3),
  nanogramosMicrolitro('ng/µL', FamiliaUnidad.masaVolumen, 1e-3), // 1 ng/µL = 1 µg/mL
  unidadesMicrolitro('U/µL', FamiliaUnidad.actividad, 1000),
  unidadesMl('U/mL', FamiliaUnidad.actividad, 1);

  const UnidadConcentracion(this.simbolo, this.familia, this.factor);

  /// Cuántos g/L es 1 de esta unidad, para los componentes que se pesan.
  /// null = no se puede pesar sin saber la masa molar (M, mM, x, U/mL).
  /// 1 % p/v = 1 g por 100 mL = 10 g/L.
  double? get aGramosLitro => switch (this) {
        gramosLitro => 1.0, // 1 mg/mL = 1 g/L
        microgramosMl || nanogramosMicrolitro => 1e-3,
        porcentaje => 10.0,
        _ => null,
      };

  /// Si para pesar en esta unidad hace falta la masa molar del compuesto.
  /// De mol a gramos no se puede pasar sin ella.
  bool get necesitaMasaMolar => familia == FamiliaUnidad.molar;

  /// Si un componente con esta unidad final se puede pesar. En molaridad se
  /// puede, pero solo si el componente trae su masa molar.
  /// Lo que no se puede pesar nunca es "x" y "U/mL": un tampón 10x o una
  /// actividad enzimática no dicen nada de cuántos gramos hay.
  bool get sePuedePesar => aGramosLitro != null || necesitaMasaMolar;

  /// Como se escribe: 'mM', 'µg/mL'… Es también lo que se guarda en el JSON:
  /// si algún día se reordena el enum, los archivos antiguos se siguen leyendo.
  final String simbolo;
  final FamiliaUnidad familia;
  final double factor;

  static UnidadConcentracion desdeSimbolo(String simbolo) => values.firstWhere(
        (u) => u.simbolo == simbolo,
        orElse: () => throw ArgumentError('Unidad desconocida: $simbolo'),
      );
}

class Concentracion {
  final double valor;
  final UnidadConcentracion unidad;

  const Concentracion(this.valor, this.unidad);

  /// El valor en la unidad base de su familia (M, %, x, mg/mL, U/mL).
  double get enBase => valor * unidad.factor;

  @override
  String toString() => '${_numero(valor)} ${unidad.simbolo}';

  Map<String, dynamic> toJson() => {'valor': valor, 'unidad': unidad.simbolo};

  factory Concentracion.fromJson(Map<String, dynamic> json) => Concentracion(
        (json['valor'] as num).toDouble(),
        UnidadConcentracion.desdeSimbolo(json['unidad'] as String),
      );
}

class Componente {
  final String nombre;

  /// Concentración de la solución madre. null = el componente se PESA
  /// (celulasa al 2 % p/v, sacarosa 30 g/L, agar 7 g/L…).
  final Concentracion? stock;

  final Concentracion final_; // "final" es palabra reservada en Dart

  /// Masa molar en g/mol. Solo hace falta para pesar algo que viene en
  /// molaridad: 0,6 M de manitol son 0,6 × 182,17 = 109,3 g/L.
  /// Para pipetear no sirve de nada, y en % o g/L tampoco.
  final double? masaMolar;

  const Componente({
    required this.nombre,
    this.stock,
    required this.final_,
    this.masaMolar,
  });

  /// Sin stock no hay nada que pipetear: es un sólido que se pesa.
  bool get sePesa => stock == null;

  /// Fracción del volumen total que ocupa: 150 mM desde 1 M → 0,15.
  /// Un sólido no ocupa volumen (se enrasa después), así que es 0.
  double get fraccion {
    final stock = this.stock;
    if (stock == null) return 0;
    return final_.enBase / stock.enBase;
  }

  /// Gramos que hay que pesar para [volumenTotal] µL. null si se pipetea, o
  /// si la unidad final no se puede convertir a masa (mM sin la masa molar).
  double? masa(double volumenTotal) {
    if (!sePesa) return null;
    final litros = volumenTotal / 1e6; // µL → L
    if (final_.unidad.necesitaMasaMolar) {
      final masaMolar = this.masaMolar;
      if (masaMolar == null || masaMolar <= 0) return null;
      // enBase son mol/L, sea la unidad M, mM, µM o nM
      return final_.enBase * masaMolar * litros;
    }
    final porLitro = final_.unidad.aGramosLitro;
    if (porLitro == null) return null;
    return final_.valor * porLitro * litros;
  }

  /// Los g/L a los que equivale la concentración final: la masa que haría
  /// falta para 1 L. Para enseñarla al lado del campo, que es la cuenta que
  /// antes había que hacer a mano.
  double? get gramosPorLitro => masa(1e6);

  Map<String, dynamic> toJson() {
    final stock = this.stock;
    return {
      'nombre': nombre,
      // Los que se pesan no llevan 'stock': así se distinguen al leerlos
      if (stock != null) 'stock': stock.toJson(),
      'final': final_.toJson(),
      if (masaMolar != null) 'masaMolar': masaMolar,
    };
  }

  factory Componente.fromJson(Map<String, dynamic> json) => Componente(
        nombre: json['nombre'] as String,
        stock: switch (json['stock']) {
          final Map<String, dynamic> stock => Concentracion.fromJson(stock),
          _ => null,
        },
        final_: Concentracion.fromJson(json['final'] as Map<String, dynamic>),
        masaMolar: (json['masaMolar'] as num?)?.toDouble(),
      );
}

enum ModoVolumen {
  fijo('Volumen fijo'),
  porMuestra('Por muestra'),

  /// Por una cantidad que se mide al empezar el paso: los gramos de tejido que
  /// has pesado hoy, los millones de protoplastos… "10 mL por gramo de callo".
  porCantidad('Por cantidad');

  const ModoVolumen(this.etiqueta);
  final String etiqueta;
}

/// Lo que hay que pipetear para preparar la solución.
class ResultadoSolucion {
  /// Volumen total que se prepara (µL), con margen y mínimo ya aplicados.
  final double volumenTotal;

  /// Volumen de cada componente (µL), en el mismo orden que en el paso.
  /// Los que se pesan valen 0: lo suyo está en [masas].
  final List<double> volumenes;

  /// Masa de cada componente (g), en el mismo orden. null = se pipetea.
  final List<double?> masas;

  /// Lo que completa el disolvente (µL). Negativo = las concentraciones no caben.
  final double volumenDisolvente;

  /// true si el total ha salido del mínimo y no de las muestras.
  final bool porMinimo;

  const ResultadoSolucion({
    required this.volumenTotal,
    required this.volumenes,
    required this.masas,
    required this.volumenDisolvente,
    required this.porMinimo,
  });

  bool get esValido => volumenDisolvente >= -1e-9;
}

// ---------------------------------------------------------------------------

/// Calcula una solución. Función pura: no sabe nada de pasos ni de pantallas.
///
/// - [modo] fijo: se preparan [volumen] µL, sin margen ni nada que multiplique.
/// - [modo] por muestra: [volumen] µL × [muestras] × [margen], y como poco [minimo].
/// - [modo] por cantidad: igual, pero × [cantidad] (gramos de tejido, p. ej.).
ResultadoSolucion calcularSolucion({
  required List<Componente> componentes,
  required ModoVolumen modo,
  required double volumen,
  double margen = 1.0,
  double? minimo,
  int muestras = 1,
  double cantidad = 1,
}) {
  // Los tres modos son la misma cuenta con distinto multiplicador; lo único
  // propio del fijo es que no lleva margen ni mínimo
  final double total;
  var porMinimo = false;
  if (modo == ModoVolumen.fijo) {
    total = volumen;
  } else {
    final multiplicador = modo == ModoVolumen.porMuestra ? muestras : cantidad;
    final necesario = volumen * multiplicador * margen;
    if (minimo != null && necesario < minimo) {
      total = minimo;
      porMinimo = true;
    } else {
      total = necesario;
    }
  }

  final volumenes = [for (final componente in componentes) total * componente.fraccion];
  final suma = volumenes.fold(0.0, (a, b) => a + b);
  return ResultadoSolucion(
    volumenTotal: total,
    volumenes: volumenes,
    masas: [for (final componente in componentes) componente.masa(total)],
    volumenDisolvente: total - suma,
    porMinimo: porMinimo,
  );
}

// ---------------------------------------------------------------------------

/// Un volumen en µL escrito como se lee en el laboratorio:
/// 75 µL, 2,5 µL, 2.25 mL. A partir de 1000 µL, en mL.
String formatearVolumen(double microlitros) {
  if (microlitros.abs() >= 1000) return '${_numero(microlitros / 1000, decimales: 2)} mL';
  if (microlitros.abs() >= 100) return '${_numero(microlitros, decimales: 0)} µL';
  if (microlitros.abs() >= 10) return '${_numero(microlitros, decimales: 1)} µL';
  return '${_numero(microlitros, decimales: 2)} µL';
}

/// Una masa en gramos como se lee en la balanza: 7 g, 0.4 g, 10 mg.
/// Por debajo de 0,1 g, en mg: "0.01 g" se lee mal y se teclea peor.
String formatearMasa(double gramos) {
  if (gramos.abs() >= 0.1) return '${_numero(gramos, decimales: 3)} g';
  return '${_numero(gramos * 1000, decimales: 2)} mg';
}

/// Número sin ceros que sobran: 2.250 → 2.25; 3.00 → 3. Se redondea a
/// [decimales] porque más precisión que la de la pipeta no sirve de nada.
String _numero(double valor, {int decimales = 4}) {
  final factor = pow(10, decimales);
  final redondeado = (valor * factor).round() / factor;
  if (redondeado == redondeado.roundToDouble()) return redondeado.toStringAsFixed(0);
  return redondeado
      .toStringAsFixed(decimales)
      .replaceFirst(RegExp(r'0+$'), ''); // 2.2500 → 2.25
}
