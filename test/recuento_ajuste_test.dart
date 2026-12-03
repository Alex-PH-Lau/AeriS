// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Llegar a la densidad objetivo añadiendo disolvente o centrifugando y
// resuspendiendo. Los números son del protocolo de Tricoli y Debernardi:
// los protoplastos están en 3 mL de W5 y hay que dejarlos en MMG a 5 × 10⁶/mL.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

/// Cambia de tampón: W5 → MMG. Siempre hay que resuspender.
const contarTricoli = PasoRecuento(
  titulo: 'Contar los protoplastos',
  volumenSuspension: 3000, // los 3 mL de W5
  densidadObjetivo: 5e6,
  disolvente: 'MMG',
  ajuste: ModoAjuste.resuspender,
  volumenAlicuota: 200,
);

/// El mismo recuento, pero diluyendo en el mismo tampón.
const contarDiluyendo = PasoRecuento(
  titulo: 'Contar los protoplastos',
  volumenSuspension: 3000,
  densidadObjetivo: 5e6,
  disolvente: 'MMG',
  volumenAlicuota: 200,
);

Protocolo protocoloCon(PasoRecuento paso) => Protocolo(
      id: 'r',
      nombre: 'Transfección',
      version: 1,
      creado: DateTime(2026, 12, 1),
      pasos: [paso, const PasoInstrucciones(titulo: 'Transfectar', texto: 'Añadir el PEG.')],
    );

Map<String, String> cuadros(PasoRecuento paso, String valor, {String? dilucion}) => {
      for (var i = 0; i < paso.cuadros; i++) paso.claveCuadro(i): valor,
      if (dilucion != null) paso.claveDilucion: dilucion,
    };

void main() {
  test('La cuenta es la misma: lo que cambia es qué se hace con ella', () {
    // 25 por cuadro sin diluir → 2,5 × 10⁵/mL; en 3 mL, 7,5 × 10⁵ en total.
    // A 5 × 10⁶/mL eso son 150 µL: hay que concentrar
    for (final paso in [contarTricoli, contarDiluyendo]) {
      final r = paso.calcular(cuentas: [25, 25, 25, 25]);
      expect(r.porMl, closeTo(250000, 1e-6));
      expect(r.total, closeTo(750000, 1e-6));
      expect(r.volumenFinal, closeTo(150, 1e-9));
      expect(r.volumenAnadir, closeTo(-2850, 1e-9));
    }
  });

  group('Al ejecutarlo', () {
    setUp(() => avisos = AvisosDePrueba());

    Future<void> abrir(WidgetTester tester, PasoRecuento paso, String cuenta,
        {String? dilucion}) async {
      almacen = AlmacenEnMemoria([protocoloCon(paso)]);
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: protocoloCon(paso))),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < paso.cuadros; i++) {
        await tester.enterText(find.byKey(ValueKey('recuento-${paso.claveCuadro(i)}')), cuenta);
        await tester.pump();
      }
      if (dilucion != null) {
        await tester.enterText(find.byKey(ValueKey('recuento-${paso.claveDilucion}')), dilucion);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Resuspender: dice en cuánto, sin hablar de añadir', (tester) async {
      await abrir(tester, contarTricoli, '25');

      expect(find.text('Resuspende en MMG'), findsOneWidget);
      expect(find.text('150 µL'), findsOneWidget);
      expect(find.textContaining('Añade'), findsNothing);
      // Ni el aviso de "está más diluida": aquí resuspender es lo normal
      expect(find.textContaining('más diluida'), findsNothing);
    });

    testWidgets('Resuspender sigue diciendo lo mismo si sobran protoplastos', (tester) async {
      // 25 por cuadro con dilución 1:100 → 2,5 × 10⁷/mL, 7,5 × 10⁷ en total,
      // que a 5 × 10⁶/mL son 15 mL: más de los 3 mL de partida
      await abrir(tester, contarTricoli, '25', dilucion: '100');

      expect(find.text('2.5 × 10⁷ /mL'), findsOneWidget);
      expect(find.text('Resuspende en MMG'), findsOneWidget);
      expect(find.text('15 mL'), findsOneWidget);
      expect(find.textContaining('Añade'), findsNothing);
    });

    testWidgets('Diluyendo: añade disolvente, o avisa si no se puede', (tester) async {
      // Con 15 mL de volumen final y 3 mL de partida, se añaden 12 mL
      await abrir(tester, contarDiluyendo, '25', dilucion: '100');
      expect(find.text('Añade MMG'), findsOneWidget);
      expect(find.text('12 mL'), findsOneWidget);
      expect(find.textContaining('Resuspende en'), findsNothing);
    });

    testWidgets('Diluyendo con pocos protoplastos: el aviso de siempre', (tester) async {
      await abrir(tester, contarDiluyendo, '25');
      expect(find.textContaining('más diluida que el objetivo'), findsOneWidget);
      expect(find.textContaining('resuspende en 150 µL de MMG'), findsOneWidget);
    });
  });
}
