// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Dos arreglos de la lección 32:
// - El número de cuadros se guarda tal cual y, si no vale, se avisa.
// - Se pueden borrar protocolos de la lista.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/pantallas/widgets/vista_recuento.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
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

void main() {
  group('Cuántos cuadros se cuentan', () {
    test('Dentro de rango, vale cualquier número', () {
      for (final cuadros in [1, 5, 17, maxCuadrosRecuento]) {
        expect(PasoRecuento(titulo: 'Contar', cuadros: cuadros).problemas(), isEmpty);
      }
    });

    test('Pasarse de 25 es un error que se explica, no un número que se ignora', () {
      final problema = const PasoRecuento(titulo: 'Contar', cuadros: 26).problemas().single;
      expect(problema, contains('superior a 25'));
      // El valor se conserva: el paso no miente sobre lo que tiene guardado
      expect(const PasoRecuento(titulo: 'Contar', cuadros: 200).cuadros, 200);
    });

    testWidgets('17 cuadros son 17 casillas', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: VistaRecuento(
              paso: const PasoRecuento(titulo: 'Contar', cuadros: 17),
              valores: const {},
              onCambioValor: (_, __) {},
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(campo('Cuadro 1'), findsOneWidget);
      expect(campo('Cuadro 17'), findsOneWidget);
      expect(campo('Cuadro 18'), findsNothing);
    });

    testWidgets('Un paso imposible no se pinta: se manda al editor', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: VistaRecuento(
              paso: PasoRecuento(titulo: 'Contar', cuadros: 300),
              valores: {},
            ),
          ),
        ),
      ));

      expect(find.textContaining('superior a 25'), findsOneWidget);
      expect(campo('Cuadro 1'), findsNothing);
    });

    testWidgets('En el editor, escribir 17 deja 17 y escribir 40 avisa', (tester) async {
      almacen = AlmacenEnMemoria([pcrEstandar]);
      avisos = AvisosDePrueba();
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const AerisApp());
      await tocar(tester, find.text('Añadir protocolo nuevo'));
      await tocar(tester, find.text('Añadir paso'));
      await tocar(tester, find.text('Contar en la cámara'));

      await escribir(tester, campo('Cuadros que se cuentan'), '17');
      expect(campo('Cuadro 17'), findsOneWidget);

      await escribir(tester, campo('Cuadros que se cuentan'), '40');
      // Ya no se pinta la cámara: en su sitio, el motivo
      expect(find.textContaining('superior a 25'), findsOneWidget);
      expect(campo('Cuadro 1'), findsNothing);

      // Y se puede volver a un número que valga
      await escribir(tester, campo('Cuadros que se cuentan'), '4');
      expect(campo('Cuadro 4'), findsOneWidget);
      expect(find.textContaining('superior a 25'), findsNothing);
    });
  });

  group('Borrar protocolos', () {
    late AlmacenEnMemoria almacenFalso;

    setUp(() {
      almacenFalso = AlmacenEnMemoria([pcrEstandar, electroforesis]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    test('El almacén borra todas las versiones y lo del cuaderno', () async {
      final v2 = pcrEstandar.nuevaVersion(nombre: 'PCR rápida');
      await almacenFalso.guardarProtocolo(v2);
      await almacenFalso.crearEjecucion(Ejecucion(
        protocoloId: pcrEstandar.id,
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 30),
      ));
      await almacenFalso.crearEjecucion(Ejecucion(
        protocoloId: electroforesis.id,
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 30),
      ));

      expect(await almacenFalso.ejecucionesDeProtocolo(pcrEstandar.id), 1);
      await almacenFalso.borrarProtocolo(pcrEstandar.id);

      expect(await almacenFalso.protocolo(pcrEstandar.id, 1), isNull);
      expect(await almacenFalso.protocolo(pcrEstandar.id, 2), isNull);
      expect(await almacenFalso.ejecucionesDeProtocolo(pcrEstandar.id), 0);
      // Lo de los demás, intacto
      expect(await almacenFalso.ejecucionesDeProtocolo(electroforesis.id), 1);
      expect((await almacenFalso.ultimasVersiones()).single.id, electroforesis.id);
    });

    testWidgets('Desde la lista, con confirmación', (tester) async {
      await tester.pumpWidget(const AerisApp());
      await tocar(tester, find.text('Mis protocolos'));

      // Lista por nombre: Electroforesis, PCR. Borrar la PCR (la segunda)
      await tocar(tester, find.byTooltip('Borrar').at(1));
      expect(find.text('¿Borrar "${pcrEstandar.nombre}"?'), findsOneWidget);

      // Cancelar no borra nada
      await tocar(tester, find.text('Cancelar'));
      expect(find.text(pcrEstandar.nombreCompleto), findsOneWidget);

      await tocar(tester, find.byTooltip('Borrar').at(1));
      await tocar(tester, find.text('Borrar'));

      // Los nombres, del propio ejemplo: escribirlos a mano es inventarse una
      // versión y un título que a lo mejor no son los que tiene
      expect(find.text(pcrEstandar.nombreCompleto), findsNothing);
      expect(find.text(electroforesis.nombreCompleto), findsOneWidget);
      expect((await almacenFalso.todasLasVersiones()).any((p) => p.id == pcrEstandar.id), isFalse);
    });

    testWidgets('Avisa de las ejecuciones que se van a perder', (tester) async {
      await almacenFalso.crearEjecucion(Ejecucion(
        protocoloId: pcrEstandar.id,
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 30),
      ));
      await almacenFalso.crearEjecucion(Ejecucion(
        protocoloId: pcrEstandar.id,
        protocoloVersion: 1,
        inicio: DateTime(2026, 11, 29),
      ));

      await tester.pumpWidget(const AerisApp());
      await tocar(tester, find.text('Mis protocolos'));
      await tocar(tester, find.byTooltip('Borrar').at(1));

      expect(find.textContaining('las 2 ejecuciones'), findsOneWidget);
      await tocar(tester, find.text('Borrar'));
      expect(almacenFalso.ejecuciones, isEmpty);
    });
  });
}
