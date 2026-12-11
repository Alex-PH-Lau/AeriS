// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Lista para tachar en un paso de instrucciones: lo que hay que tener a mano
// antes de preparar una solución, el material a esterilizar, los controles.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/marcar.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

Finder campo(String etiqueta) => find.widgetWithText(TextField, etiqueta);

Future<void> tocar(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> escribir(WidgetTester tester, Finder finder, String texto) async {
  await tester.ensureVisible(finder);
  await tester.enterText(finder, texto);
  await tester.pumpAndSettle();
}

/// Lo que hay que sacar antes de preparar la solución de digestión.
const sacarMaterial = PasoInstrucciones(
  titulo: 'Sacar el material',
  texto: 'Todo a la cabina antes de empezar.',
  casillas: ['Celulasa R10', 'Macerozima R10', 'Manitol 1 M', 'Placas de 60 mm'],
);

final conLista = Protocolo(
  id: 'lista',
  nombre: 'Con lista',
  version: 1,
  creado: DateTime(2026, 12, 11),
  pasos: [
    sacarMaterial,
    const PasoInstrucciones(titulo: 'Digerir', texto: 'Cinco horas en el agitador.'),
  ],
);

void main() {
  group('El modelo', () {
    test('Las casillas viajan en el JSON, y solo si hay', () {
      expect(sacarMaterial.toJson()['casillas'], sacarMaterial.casillas);
      final leido = PasoInstrucciones.fromJson(
        jsonDecode(jsonEncode(sacarMaterial.toJson())) as Map<String, dynamic>,
      );
      expect(leido.casillas, sacarMaterial.casillas);

      // Un paso de texto a secas no lleva la clave, y uno antiguo se lee igual
      const soloTexto = PasoInstrucciones(titulo: 'Digerir', texto: 'Cinco horas.');
      expect(soloTexto.toJson().containsKey('casillas'), isFalse);
      expect(PasoInstrucciones.fromJson(soloTexto.toJson()).casillas, isEmpty);
    });

    test('Una casilla vacía o repetida es un problema', () {
      expect(sacarMaterial.problemas(), isEmpty);
      expect(
        sacarMaterial.copiar(casillas: ['Manitol', '  ']).problemas().single,
        contains('Casilla 2: falta el texto'),
      );
      // Lo marcado se guarda por el texto: dos iguales serían la misma casilla
      expect(
        sacarMaterial.copiar(casillas: ['Manitol', 'manitol']).problemas().single,
        contains('está repetida'),
      );
    });

    test('Lo que hay que marcar en cada clase de paso', () {
      expect(filasParaMarcar(sacarMaterial, muestras: const []), sacarMaterial.casillas);
      // Un paso de texto sin lista no pide marcar nada
      expect(
        filasParaMarcar(conLista.pasos.last, muestras: const []),
        isEmpty,
      );
    });

    test('El archivo sube a formato 9 solo si hay casillas', () {
      expect(jsonDecode(exportarProtocolo(conLista))['formato'], 9);
      expect(jsonDecode(exportarProtocolo(pcrEstandar))['formato'], 1);

      final leido = importarProtocolo(exportarProtocolo(conLista)).pasos.first as PasoInstrucciones;
      expect(leido.casillas, sacarMaterial.casillas);
    });
  });

  group('Al ejecutarlo', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([conLista]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    testWidgets('Tachar la lista y que quede en el cuaderno', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: conLista)),
      );
      await tester.pumpAndSettle();

      // El texto del paso y la lista, los dos
      expect(find.text('Todo a la cabina antes de empezar.'), findsOneWidget);
      expect(find.text('0 de 4 añadidos'), findsOneWidget);

      for (final cosa in sacarMaterial.casillas.take(3)) {
        await tocar(tester, find.text(cosa));
      }
      expect(find.text('3 de 4 añadidos'), findsOneWidget);

      // Avanzar con una sin marcar: avisa y deja quedarse
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Quedan casillas sin marcar'), findsOneWidget);
      expect(find.textContaining('Placas de 60 mm'), findsWidgets);
      await tester.tap(find.text('Quedarme'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);

      await tocar(tester, find.text('Placas de 60 mm'));
      expect(find.text('Todo añadido (4 de 4)'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de 2'), findsOneWidget);

      expect(
        almacenFalso.ejecuciones.values.single.marcados[0],
        sacarMaterial.casillas.toSet(),
      );
    });

    testWidgets('Un paso de texto sin lista no cambia en nada', (tester) async {
      almacen = AlmacenEnMemoria([pcrEstandar]);
      await tester.pumpWidget(
        MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: pcrEstandar)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('añadidos'), findsNothing);
    });
  });

  testWidgets('Añadir una lista desde el editor', (tester) async {
    almacen = AlmacenEnMemoria([pcrEstandar]);
    avisos = AvisosDePrueba();
    // Tablet: el editor del paso va al lado de la lista, sin "Guardar paso"
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AerisApp());
    await tester.tap(find.text('Añadir protocolo nuevo'));
    await tester.pumpAndSettle();
    await escribir(tester, campo('Nombre del protocolo'), 'Digestión');
    await tocar(tester, find.text('Añadir paso'));
    await tocar(tester, find.text('Instrucciones'));

    await escribir(tester, campo('Título del paso'), 'Sacar el material');
    await escribir(tester, campo('Texto del paso'), 'Todo a la cabina.');

    await tocar(tester, find.text('Añadir casilla'));
    await escribir(tester, campo('Casilla 1'), 'Celulasa R10');
    await tocar(tester, find.text('Añadir casilla'));
    // Repetida (da igual la caja): lo marcado se guarda por el texto
    await escribir(tester, campo('Casilla 2'), 'celulasa r10');

    await tocar(tester, find.text('Guardar protocolo'));
    expect(find.textContaining('está repetida'), findsOneWidget);
    await tocar(tester, find.text('Entendido'));

    // Corregida, se guarda con sus dos casillas
    await escribir(tester, campo('Casilla 2'), 'Manitol 1 M');
    await tocar(tester, find.text('Guardar protocolo'));

    final guardado = (await almacen.ultimasVersiones()).firstWhere((p) => p.nombre == 'Digestión');
    final paso = guardado.pasos.single as PasoInstrucciones;
    expect(paso.casillas, ['Celulasa R10', 'Manitol 1 M']);
  });
}
