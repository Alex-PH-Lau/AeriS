// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/pantallas/muestras.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

/// Un CoIP en miniatura: un tampón por muestra y un paso de instrucciones.
final miniCoip = Protocolo(
  id: 'mini-coip',
  nombre: 'Mini CoIP',
  version: 1,
  creado: DateTime(2026, 11, 23),
  pasos: const [
    PasoSolucion(
      titulo: 'Tampón de extracción',
      modo: ModoVolumen.porMuestra,
      volumen: 1000, // 1 mL por muestra
      margen: 1.1,
      componentes: [
        Componente(
          nombre: 'NP-40',
          stock: Concentracion(10, UnidadConcentracion.porcentaje),
          final_: Concentracion(0.2, UnidadConcentracion.porcentaje),
        ),
      ],
    ),
    PasoInstrucciones(titulo: 'Extraer', texto: '1 mL de tampón por muestra.'),
  ],
);

void main() {
  late AlmacenEnMemoria almacenFalso;
  setUp(() {
    almacenFalso = AlmacenEnMemoria([miniCoip]);
    almacen = almacenFalso;
    avisos = AvisosDePrueba();
  });

  Future<void> empezar(WidgetTester tester, Protocolo protocolo) async {
    await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: protocolo)));
    await tester.pumpAndSettle();
  }

  test('Qué protocolos necesitan muestras', () {
    expect(necesitaMuestras(miniCoip), isTrue);
    expect(pedirMuestrasAlEmpezar(miniCoip), isTrue);
    expect(necesitaMuestras(pcrEstandar), isTrue); // por su mastermix
    expect(pedirMuestrasAlEmpezar(pcrEstandar), isFalse); // la tabla ya está en su paso
    expect(necesitaMuestras(electroforesis), isFalse);
    expect(tipoMuestrasNuevas(pcrEstandar), 'Muestra');
  });

  testWidgets('Al empezar se piden las muestras, y el tampón se calcula con ellas', (tester) async {
    await empezar(tester, miniCoip);

    expect(find.text('Muestras de hoy'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Añadir muestra'));
      await tester.pumpAndSettle();
    }
    expect(find.text('M3'), findsOneWidget); // códigos provisionales M1, M2, M3
    await tester.tap(find.text('Listo (3 muestras)'));
    await tester.pumpAndSettle();

    // 1 mL × 3 muestras × 1,1 de margen
    expect(find.text('Preparar 3.3 mL'), findsOneWidget);
    expect(find.text('Muestras (3)'), findsOneWidget);
  });

  testWidgets('Las muestras se pueden cambiar durante la ejecución', (tester) async {
    await empezar(tester, miniCoip);
    await tester.tap(find.text('Añadir muestra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir muestra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo (2 muestras)'));
    await tester.pumpAndSettle();
    expect(find.text('Preparar 2.2 mL'), findsOneWidget);

    await tester.tap(find.text('Muestras (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar muestra').first);
    await tester.pumpAndSettle();
    // Volver con la flecha atrás también guarda los cambios
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Preparar 1.1 mL'), findsOneWidget);
    // Y quedan apuntadas en el cuaderno
    final guardada = almacenFalso.ejecuciones.values.single;
    expect(guardada.muestras, hasLength(1));
  });

  testWidgets('Sin muestras, el tampón no deja avanzar y ofrece añadirlas', (tester) async {
    await empezar(tester, miniCoip);
    await tester.tap(find.text('Listo (0 muestras)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('todavía no hay ninguna'), findsOneWidget);
    // "Siguiente" está desactivado: pulsarlo no cambia de paso
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 1 de 2'), findsOneWidget);

    await tester.tap(find.text('Añadir muestras'));
    await tester.pumpAndSettle();
    expect(find.text('Muestras de hoy'), findsOneWidget);
  });

  testWidgets('Un protocolo de PCR no pide las muestras al empezar', (tester) async {
    almacen = AlmacenEnMemoria([pcrEstandar]);
    await empezar(tester, pcrEstandar);

    expect(find.text('Muestras de hoy'), findsNothing);
    expect(find.textContaining('Muestras ('), findsOneWidget); // pero el botón está
  });
}
