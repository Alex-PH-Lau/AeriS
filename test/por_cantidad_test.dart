// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Soluciones que se escalan con lo que se mide al empezar el paso:
// "10 mL de solución de digestión por gramo de callo" (Bio-protocol 5190).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

const _M = UnidadConcentracion.molar;
const _mM = UnidadConcentracion.milimolar;
const _pc = UnidadConcentracion.porcentaje;

/// 10 mL de digestión por gramo de callo, sin margen (se prepara justo).
final digestionPorGramo = PasoSolucion(
  titulo: 'Digerir el callo',
  modo: ModoVolumen.porCantidad,
  unidadCantidad: 'g',
  volumen: 10000, // 10 mL por gramo
  margen: 1,
  componentes: [
    Componente(nombre: 'Celulasa R10', final_: const Concentracion(2, _pc)),
    Componente(
      nombre: 'Manitol',
      stock: const Concentracion(1, _M),
      final_: const Concentracion(0.5, _M),
    ),
    Componente(
      nombre: 'CaCl₂·2H₂O',
      stock: const Concentracion(1, _M),
      final_: const Concentracion(10, _mM),
    ),
  ],
);

final protocoloCallo = Protocolo(
  id: 'c',
  nombre: 'Protoplastos de callo',
  version: 1,
  creado: DateTime(2026, 11, 30),
  pasos: [
    digestionPorGramo,
    const PasoInstrucciones(titulo: 'Filtrar', texto: 'Por una malla de 40 µm.'),
  ],
);

void main() {
  group('Escalar por la cantidad medida', () {
    test('Medio gramo de callo: la mitad de todo', () {
      final r = digestionPorGramo.calcular(cantidad: 0.5);
      expect(r.volumenTotal, closeTo(5000, 1e-9)); // 5 mL
      expect(r.masas[0], closeTo(0.1, 1e-9)); // 2 % de 5 mL = 0,1 g de celulasa
      expect(r.volumenes[1], closeTo(2500, 1e-9)); // manitol, la mitad
      expect(r.volumenes[2], closeTo(50, 1e-9)); // CaCl₂
      expect(r.volumenDisolvente, closeTo(2450, 1e-9));
    });

    test('1,8 g de callo', () {
      final r = digestionPorGramo.calcular(cantidad: 1.8);
      expect(r.volumenTotal, closeTo(18000, 1e-9));
      expect(r.masas[0], closeTo(0.36, 1e-9));
    });

    test('Sin cantidad se calcula para 1, como la vista previa', () {
      expect(digestionPorGramo.calcular().volumenTotal, closeTo(10000, 1e-9));
    });

    test('El margen y el mínimo funcionan igual que por muestra', () {
      final conExtra = PasoSolucion(
        titulo: 'Digerir',
        modo: ModoVolumen.porCantidad,
        volumen: 10000,
        margen: 1.1, // +10 %
        minimo: 8000, // nunca menos de 8 mL
        componentes: digestionPorGramo.componentes,
      );
      // 0,5 g → 5,5 mL con el margen, pero el mínimo manda
      final poco = conExtra.calcular(cantidad: 0.5);
      expect(poco.volumenTotal, closeTo(8000, 1e-9));
      expect(poco.porMinimo, isTrue);
      // 1 g → 11 mL, por encima del mínimo
      final normal = conExtra.calcular(cantidad: 1);
      expect(normal.volumenTotal, closeTo(11000, 1e-9));
      expect(normal.porMinimo, isFalse);
    });

    test('Las muestras no influyen, y la cantidad tampoco en los otros modos', () {
      expect(digestionPorGramo.calcular(cantidad: 2, muestras: 7).volumenTotal, closeTo(20000, 1e-9));
      const fijo = PasoSolucion(titulo: 'MMG', volumen: 10000, componentes: []);
      expect(fijo.calcular(cantidad: 5).volumenTotal, closeTo(10000, 1e-9));
    });

    test('La unidad puede ser cualquier cosa que se mida', () {
      final porMillon = digestionPorGramo.copiar(unidadCantidad: '10⁶ células');
      expect(porMillon.claveCantidad, 'Digerir el callo · Cantidad (10⁶ células)');
      expect(porMillon.calcular(cantidad: 3).volumenTotal, closeTo(30000, 1e-9));
      // Sin unidad no se sabe de qué se habla
      expect(
        digestionPorGramo.copiar(unidadCantidad: ' ').problemas().single,
        contains('de qué se mide'),
      );
    });

    test('El archivo sube a formato 6', () {
      expect(jsonDecode(exportarProtocolo(protocoloCallo))['formato'], 6);

      final leido = importarProtocolo(exportarProtocolo(protocoloCallo)).pasos.first as PasoSolucion;
      expect(leido.modo, ModoVolumen.porCantidad);
      expect(leido.unidadCantidad, 'g');
      expect(leido.volumen, 10000);
      expect(leido.margen, 1);

      // La unidad solo viaja si hace falta: en los otros modos no se usa
      const fijo = PasoSolucion(titulo: 'MMG', volumen: 10000, componentes: []);
      expect(fijo.toJson().containsKey('unidadCantidad'), isFalse);
    });
  });

  group('Al ejecutarlo', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([protocoloCallo]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    testWidgets('Pesar el callo y que la receta se ajuste', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: protocoloCallo)),
      );
      await tester.pumpAndSettle();

      // Sin pesar: se ve la receta de 1 g, pero no se puede avanzar
      expect(find.textContaining('Apunta la cantidad'), findsOneWidget);
      expect(find.text('Preparar 10 mL'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);

      await tester.enterText(
        find.byKey(ValueKey('cantidad-${digestionPorGramo.claveCantidad}')),
        '0,5', // con coma, como se teclea en español
      );
      await tester.pumpAndSettle();

      expect(find.text('Preparar 5 mL'), findsOneWidget);
      expect(find.textContaining('10 mL por g × 0.5 g'), findsOneWidget);
      expect(find.text('0.1 g'), findsOneWidget); // celulasa, en la balanza
      expect(find.text('2.5 mL'), findsOneWidget); // manitol
      expect(find.textContaining('Apunta la cantidad'), findsNothing);

      // Los cuatro reactivos están sin marcar, así que avisa (lección 27)
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Faltan reactivos por marcar'), findsOneWidget);
      await tester.tap(find.text('Avanzar igualmente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de 2'), findsOneWidget);

      // Lo pesado queda en el cuaderno
      final guardada = almacenFalso.ejecuciones.values.single;
      expect(guardada.valoresIntroducidos[digestionPorGramo.claveCantidad], '0,5');
    });
  });
}
