// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/marcar.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

Componente comp(String nombre, double stock, UnidadConcentracion us, double fin, UnidadConcentracion uf) =>
    Componente(nombre: nombre, stock: Concentracion(stock, us), final_: Concentracion(fin, uf));

/// Un tampón pequeño de volumen fijo: dos componentes y el agua.
final tampon = PasoSolucion(
  titulo: 'Tampón de lisis',
  volumen: 1000,
  componentes: [
    comp('Tris-HCl', 1, UnidadConcentracion.molar, 50, UnidadConcentracion.milimolar),
    comp('NaCl', 5, UnidadConcentracion.molar, 150, UnidadConcentracion.milimolar),
  ],
);

final conTampon = Protocolo(
  id: 'tampon',
  nombre: 'Con tampón',
  version: 1,
  creado: DateTime(2026, 11, 23),
  pasos: [
    tampon,
    const PasoInstrucciones(titulo: 'Lisar', texto: 'Resuspender el pellet.'),
  ],
);

/// Toca una fila de la lista. Primero la desplaza a la vista, como haría el
/// dedo: en la pantalla de test (800×600) las últimas filas quedan debajo.
Future<void> tocarFila(WidgetTester tester, String texto) async {
  await tester.ensureVisible(find.text(texto));
  await tester.pumpAndSettle();
  await tester.tap(find.text(texto));
  await tester.pump();
}

void main() {
  group('Modelo', () {
    test('Qué se marca en un tampón: componentes y, al final, el disolvente', () {
      expect(filasParaMarcar(tampon, muestras: const []), ['Tris-HCl', 'NaCl', 'ddH₂O']);
    });

    test('Los pasos de instrucciones no tienen nada que marcar', () {
      expect(filasParaMarcar(conTampon.pasos.last, muestras: const []), isEmpty);
    });

    test('El cuaderno guarda lo marcado (claves de texto en el JSON)', () {
      final ejecucion = Ejecucion(
        protocoloId: 'tampon',
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 23, 10),
        marcados: const {0: {'NaCl'}},
      );
      final json = jsonDecode(jsonEncode(ejecucion.toJson())) as Map<String, dynamic>;
      expect(json['marcados'], {'0': ['NaCl']});
      expect(Ejecucion.fromJson(json).marcados, {0: {'NaCl'}});
      // No se pierde al completar un paso
      expect(ejecucion.completarPaso(0).marcados, {0: {'NaCl'}});
      // Y una ejecución antigua, sin el campo, se lee sin nada marcado
      json.remove('marcados');
      expect(Ejecucion.fromJson(json).marcados, isEmpty);
    });
  });

  testWidgets('Sin onMarcar (vista previa) no hay casillas ni contador', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: temaAeris(),
      home: Scaffold(body: SingleChildScrollView(child: VistaSolucion(paso: tampon, muestras: 1))),
    ));
    expect(find.textContaining('añadido'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
  });

  group('Ejecución', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([conTampon]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    testWidgets('Marcar los componentes y avisar si falta alguno', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: conTampon)));
      await tester.pumpAndSettle();
      expect(find.text('0 de 3 añadidos'), findsOneWidget);

      await tocarFila(tester, 'Tris-HCl');
      await tocarFila(tester, 'NaCl');
      expect(find.text('2 de 3 añadidos'), findsOneWidget);

      // Avanzar sin el agua: pregunta y dice cuál falta
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Faltan reactivos por marcar'), findsOneWidget);
      expect(find.textContaining('ddH₂O'), findsWidgets);
      await tester.tap(find.text('Quedarme'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);

      // Tocar otra vez desmarca (por si fue sin querer)
      await tocarFila(tester, 'NaCl');
      expect(find.text('1 de 3 añadidos'), findsOneWidget);

      // Marcar todo: avanza sin preguntar
      await tocarFila(tester, 'NaCl');
      await tocarFila(tester, 'ddH₂O');
      expect(find.text('Todo añadido (3 de 3)'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('Paso 2 de 2'), findsOneWidget);
      expect(almacenFalso.ejecuciones.values.single.marcados, {0: {'Tris-HCl', 'NaCl', 'ddH₂O'}});
    });

    testWidgets('Avanzar igualmente con algo sin marcar', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: conTampon)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Avanzar igualmente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de 2'), findsOneWidget);
    });
  });
}
