// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/borrador_protocolo.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

final lavados = Protocolo(
  id: 'lavados',
  nombre: 'Lavados',
  version: 1,
  creado: DateTime(2026, 11, 23),
  pasos: const [
    PasoInstrucciones(
      titulo: 'Lavar las bolas',
      texto: '500 µL de tampón de lavado en la gradilla magnética.',
      repeticion: Repeticion(3, nombre: 'Lavado'),
    ),
    PasoInstrucciones(titulo: 'Resuspender', texto: 'En 50 µL de Laemmli.'),
  ],
);

void main() {
  group('Modelo', () {
    test('Ida y vuelta por JSON', () {
      final paso = Paso.fromJson(jsonDecode(jsonEncode(lavados.pasos.first.toJson())));
      expect(paso.repeticion?.veces, 3);
      expect(paso.repeticion?.nombre, 'Lavado');
      // Los pasos de antes, sin el campo, se siguen leyendo: se hacen una vez
      expect(Paso.fromJson(lavados.pasos.last.toJson()).repeticion, isNull);
    });

    test('No obliga a subir el formato: una AeriS antigua lo ignora sin romperse', () {
      expect(jsonDecode(exportarProtocolo(lavados))['formato'], 1);
    });

    test('copiar puede quitar la repetición', () {
      final paso = lavados.pasos.first as PasoInstrucciones;
      expect(paso.copiar(sinRepeticion: true).repeticion, isNull);
      expect(paso.copiar(titulo: 'Otro').repeticion?.veces, 3); // lo demás se conserva
    });

    test('El cuaderno guarda cuántas se marcaron (claves de texto en el JSON)', () {
      final ejecucion = Ejecucion(
        protocoloId: 'lavados',
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 23, 10),
        repeticiones: const {0: 2},
      );
      final json = jsonDecode(jsonEncode(ejecucion.toJson())) as Map<String, dynamic>;
      expect(json['repeticiones'], {'0': 2});
      expect(Ejecucion.fromJson(json).repeticiones, {0: 2});
      // Y no se pierde al completar un paso
      expect(ejecucion.completarPaso(0).repeticiones, {0: 2});
    });

    test('Validación: al menos 2 veces y con nombre', () {
      final borrador = BorradorProtocolo()..nombre = 'x';
      final clave = borrador.anadirInstrucciones();
      borrador.reemplazar(
        clave,
        const PasoInstrucciones(titulo: 'A', texto: 'B', repeticion: Repeticion(1, nombre: '')),
      );
      final problemas = borrador.problemas();
      expect(problemas, contains('Paso 1: para repetir, al menos 2 veces.'));
      expect(problemas, contains(startsWith('Paso 1: ponle nombre')));
    });
  });

  group('Ejecución', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([lavados]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    testWidgets('Marcar los lavados, en orden, y avisar si faltan', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: lavados)));
      await tester.pumpAndSettle();
      expect(find.text('Lavado: 0 de 3'), findsOneWidget);

      // Tocar la 2 marca la 1 y la 2
      await tester.tap(find.text('Lavado 2'));
      await tester.pump();
      expect(find.text('Lavado: 2 de 3'), findsOneWidget);

      // Avanzar con uno pendiente: pregunta
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Llevas 2 de 3'), findsOneWidget);
      await tester.tap(find.text('Quedarme'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);

      // Tocar la última marcada la desmarca (por si fue sin querer)…
      await tester.tap(find.text('Lavado 2'));
      await tester.pump();
      expect(find.text('Lavado: 1 de 3'), findsOneWidget);
      // …y tocar la 3 completa todo
      // La última fila queda por debajo en la pantalla de test: desplazarla antes
      await tester.ensureVisible(find.text('Lavado 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lavado 3'));
      await tester.pump();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('Paso 2 de 2'), findsOneWidget); // sin preguntar
      expect(almacenFalso.ejecuciones.values.single.repeticiones, {0: 3});
    });
  });

  testWidgets('Activar la repetición en el editor', (tester) async {
    final almacenFalso = AlmacenEnMemoria([pcrEstandar]);
    almacen = almacenFalso;
    avisos = AvisosDePrueba();
    // Alta a propósito: el editor de pasos creció con el interruptor de la
    // espera y los campos de abajo ya no caben en 800 px de alto
    tester.view.physicalSize = const Size(2560, 2800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AerisApp());
    await tester.tap(find.text('Añadir protocolo nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nombre del protocolo'), 'Con lavados');
    await tester.tap(find.text('Añadir paso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Instrucciones'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Título del paso'), 'Lavar');
    await tester.enterText(find.widgetWithText(TextField, 'Texto del paso'), 'Con 500 µL.');

    final interruptor = find.text('Repetir el paso');
    await tester.ensureVisible(interruptor);
    await tester.pumpAndSettle();
    await tester.tap(interruptor);
    await tester.pumpAndSettle();
    // Valores por defecto. El campo se busca por su etiqueta: "Lavado" sale dos
    // veces dentro de él (lo escrito y la sugerencia, que con los campos
    // rellenos también está en el árbol)
    final nombre = tester.widget<TextField>(find.widgetWithText(TextField, 'Cada vez se llama'));
    expect(nombre.controller?.text, 'Lavado');
    expect(find.widgetWithText(TextField, '3'), findsOneWidget);

    await tester.tap(find.text('Guardar protocolo'));
    await tester.pumpAndSettle();
    final guardado = (await almacenFalso.ultimasVersiones()).firstWhere((p) => p.nombre == 'Con lavados');
    expect(guardado.pasos.single.repeticion?.veces, 3);
  });
}
