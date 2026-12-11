// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// La barra de formato del editor de notas: lo que hace cada botón con el
// texto y con el cursor.
//
// Esto no sabe nada de Flutter más allá de TextEditingValue, así que se puede
// comprobar con tests sin pintar nada.

import 'package:flutter/services.dart';

/// Cada botón de la barra.
enum Marca {
  /// Rodean la selección. La negrita, además, es el fosforito del cuaderno.
  negrita('Resaltar', '**'),
  cursiva('Cursiva', '*'),
  codigo('Monoespaciado', '`'),

  /// Van al principio de cada línea de la selección.
  titulo('Título', '## '),
  lista('Lista', '- '),
  numerada('Lista numerada', '1. '),
  cita('Aviso', '> ');

  const Marca(this.etiqueta, this.marca);

  /// Para el tooltip del botón.
  final String etiqueta;

  /// Los caracteres de Markdown que pone.
  final String marca;

  /// Si va al principio de la línea en vez de rodear la selección.
  bool get esPrefijo => marca.endsWith(' ');
}

/// Aplica [marca] a [valor] y devuelve el texto y el cursor que quedan.
///
/// Las dos reglas que lo hacen cómodo de usar:
/// - Si la marca ya está puesta, se quita. El mismo botón pone y quita.
/// - Sin nada seleccionado, deja el cursor donde se escribe, no al final.
TextEditingValue aplicarMarca(TextEditingValue valor, Marca marca) {
  final texto = valor.text;
  // Una selección al revés (se arrastró de derecha a izquierda) o inválida
  final seleccion = valor.selection.isValid
      ? TextSelection(
          baseOffset: valor.selection.start,
          extentOffset: valor.selection.end,
        )
      : TextSelection.collapsed(offset: texto.length);

  return marca.esPrefijo
      ? _aplicarPrefijo(texto, seleccion, marca)
      : _aplicarRodeo(texto, seleccion, marca);
}

// ---------- Marcas que rodean (negrita, cursiva, código) ----------

TextEditingValue _aplicarRodeo(String texto, TextSelection seleccion, Marca marca) {
  final signo = marca.marca;
  final inicio = seleccion.start;
  final fin = seleccion.end;
  final dentro = texto.substring(inicio, fin);

  // ¿Ya estaba marcado? Puede estar dentro de la selección (**algo**) o
  // justo fuera, si se seleccionó solo el texto de dentro
  if (dentro.length >= signo.length * 2 &&
      dentro.startsWith(signo) &&
      dentro.endsWith(signo)) {
    final limpio = dentro.substring(signo.length, dentro.length - signo.length);
    return TextEditingValue(
      text: texto.replaceRange(inicio, fin, limpio),
      selection: TextSelection(baseOffset: inicio, extentOffset: inicio + limpio.length),
    );
  }
  if (inicio >= signo.length &&
      fin + signo.length <= texto.length &&
      texto.substring(inicio - signo.length, inicio) == signo &&
      texto.substring(fin, fin + signo.length) == signo) {
    return TextEditingValue(
      text: texto.replaceRange(inicio - signo.length, fin + signo.length, dentro),
      selection: TextSelection(
        baseOffset: inicio - signo.length,
        extentOffset: inicio - signo.length + dentro.length,
      ),
    );
  }

  // Poner la marca. Sin selección, el cursor queda en medio, listo para
  // escribir: el que pulsa "resaltar" va a escribir algo ahora
  final nuevo = texto.replaceRange(inicio, fin, '$signo$dentro$signo');
  return TextEditingValue(
    text: nuevo,
    selection: dentro.isEmpty
        ? TextSelection.collapsed(offset: inicio + signo.length)
        : TextSelection(
            baseOffset: inicio + signo.length,
            extentOffset: fin + signo.length,
          ),
  );
}

// ---------- Marcas de línea (título, listas, cita) ----------

TextEditingValue _aplicarPrefijo(String texto, TextSelection seleccion, Marca marca) {
  // Se trabaja con líneas enteras: el prefijo va al principio de cada una
  final inicioLinea =
      seleccion.start == 0 ? 0 : texto.lastIndexOf('\n', seleccion.start - 1) + 1;
  final finEncontrado = texto.indexOf('\n', seleccion.end);
  final finLinea = finEncontrado == -1 ? texto.length : finEncontrado;
  final lineas = texto.substring(inicioLinea, finLinea).split('\n');

  // Si todas las líneas ya la llevan, el botón la quita
  final quitar = lineas.every((linea) => _prefijoDe(linea, marca) != null);

  final nuevas = [
    for (var i = 0; i < lineas.length; i++)
      if (quitar)
        lineas[i].substring(_prefijoDe(lineas[i], marca)!.length)
      else
        // Una lista numerada se numera de verdad: 1., 2., 3.
        '${marca == Marca.numerada ? '${i + 1}. ' : marca.marca}'
            '${_sinOtroPrefijo(lineas[i])}',
  ];

  final bloque = nuevas.join('\n');
  final finBloque = inicioLinea + bloque.length;
  return TextEditingValue(
    text: texto.replaceRange(inicioLinea, finLinea, bloque),
    // Con texto seleccionado se vuelve a seleccionar el bloque, para ver lo
    // que ha cambiado y poder darle a otro botón. Sin selección, el cursor
    // va al final de la línea: quien pulsa "Lista" va a escribir ahora
    selection: seleccion.isCollapsed
        ? TextSelection.collapsed(offset: finBloque)
        : TextSelection(baseOffset: inicioLinea, extentOffset: finBloque),
  );
}

/// El prefijo de esta marca con el que empieza [linea], o null si no lo lleva.
String? _prefijoDe(String linea, Marca marca) {
  if (marca == Marca.numerada) {
    final encaje = RegExp(r'^\d+\. ').matchAsPrefix(linea);
    return encaje?.group(0);
  }
  return linea.startsWith(marca.marca) ? marca.marca : null;
}

/// Quita el prefijo de otra marca de línea, si lo hay: una línea es un título
/// o un elemento de lista, no las dos cosas.
String _sinOtroPrefijo(String linea) {
  for (final otra in Marca.values.where((m) => m.esPrefijo)) {
    final prefijo = _prefijoDe(linea, otra);
    if (prefijo != null) return linea.substring(prefijo.length);
  }
  return linea;
}
