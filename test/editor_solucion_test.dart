// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/borrador_protocolo.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/editor/editor_solucion.dart';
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
  group('Borrador', () {
    test('Se pueden añadir varios tampones junto a un mastermix', () {
      final borrador = BorradorProtocolo()..nombre = 'Varios';
      borrador.anadirCalculo();
      borrador.anadirSolucion();
      borrador.anadirSolucion();

      expect(borrador.pasos.where((e) => e.paso is PasoSolucion), hasLength(2));
      expect(
        borrador.problemas().where((p) => p.contains('solo puede tener')),
        isEmpty,
      );
    });
  });

  group('Campo de volumen', () {
    Future<List<double?>> pintar(WidgetTester tester, {double? valor, bool opcional = false}) async {
      final recibidos = <double?>[];
      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(),
        home: Scaffold(
          body: CampoVolumen(
            etiqueta: 'Volumen',
            valor: valor,
            opcional: opcional,
            onCambio: recibidos.add,
          ),
        ),
      ));
      return recibidos;
    }

    testWidgets('15 000 µL se muestra como 15 mL', (tester) async {
      await pintar(tester, valor: 15000);
      expect(find.text('15'), findsOneWidget);
      final boton = tester.widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>));
      expect(boton.selected, {true}); // mL
    });

    testWidgets('Se guarda siempre en µL, y cambiar de unidad mantiene el número', (tester) async {
      final recibidos = await pintar(tester, valor: 500);

      await tester.enterText(find.byType(TextField), '2');
      expect(recibidos.last, 2); // µL

      await tester.tap(find.text('mL'));
      await tester.pump();
      expect(recibidos.last, 2000); // "2" ahora son 2 mL
    });

    testWidgets('Vacío y opcional = sin valor', (tester) async {
      final recibidos = await pintar(tester, valor: 500, opcional: true);
      await tester.enterText(find.byType(TextField), '');
      expect(recibidos.last, isNull);
    });
  });

  testWidgets('Escribir un tampón en el editor, de principio a fin', (tester) async {
    final almacenFalso = AlmacenEnMemoria([pcrEstandar]);
    almacen = almacenFalso;
    avisos = AvisosDePrueba();
    tester.view.physicalSize = const Size(2560, 1600); // tablet: lista y paso a la vez
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AerisApp());
    await tester.tap(find.text('Añadir protocolo nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(campo('Nombre del protocolo'), 'Tampones');
    await tester.tap(find.text('Añadir paso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preparar una solución'));
    await tester.pumpAndSettle();

    expect(find.text('• Añade al menos un componente.'), findsOneWidget);

    await tocar(tester, find.text('Añadir componente'));
    await escribir(tester, campo('Componente'), 'NaCl');
    await escribir(tester, campo('Stock'), '5'); // M, la unidad por defecto
    await escribir(tester, campo('Final'), '150'); // mM

    // 10 mL a 150 mM desde 5 M → 300 µL de NaCl y 9,7 mL de agua
    expect(find.text('Preparar 10 mL'), findsOneWidget);
    expect(find.text('300 µL'), findsOneWidget);
    expect(find.text('(ddH₂O: 9.7 mL)'), findsOneWidget);

    // Por muestra: 500 µL × 4 muestras de ejemplo × 1,1 = 2,2 mL
    await tocar(tester, find.text('Por muestra'));
    await escribir(tester, campo('Volumen por muestra'), '500');
    await tocar(tester, find.text('µL').first); // el selector del volumen, no el del mínimo
    expect(find.text('Preparar 2.2 mL'), findsOneWidget);

    await tester.tap(find.text('Guardar protocolo'));
    await tester.pumpAndSettle();

    final guardado = (await almacenFalso.ultimasVersiones()).firstWhere((p) => p.nombre == 'Tampones');
    final paso = guardado.pasos.single as PasoSolucion;
    expect(paso.modo, ModoVolumen.porMuestra);
    expect(paso.volumen, 500);
    expect(paso.componentes.single.final_.unidad, UnidadConcentracion.milimolar);
  });

  testWidgets('Pasar un componente a pesado: desaparece el stock y salen gramos', (tester) async {
    almacen = AlmacenEnMemoria([pcrEstandar]);
    avisos = AvisosDePrueba();
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const AerisApp());
    await tester.tap(find.text('Añadir protocolo nuevo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir paso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preparar una solución'));
    await tester.pumpAndSettle();

    await tocar(tester, find.text('Añadir componente'));
    await escribir(tester, campo('Componente'), 'Celulasa R10');
    expect(campo('Stock'), findsOneWidget);

    await tocar(tester, find.text('Pesar'));
    // Ya no hay stock del que partir. La unidad se queda en mM, que desde la
    // lección 33 también se puede pesar, y entonces pide la masa molar
    expect(campo('Stock'), findsNothing);
    expect(campo('Concentración final'), findsOneWidget);
    expect(find.text('mM'), findsOneWidget);
    expect(campo('Masa molar (g/mol)'), findsOneWidget);

    // 500 mM de manitol en los 10 mL por defecto → 0,5 × 182,17 × 0,01 L
    await escribir(tester, campo('Masa molar (g/mol)'), '182.17');
    await escribir(tester, campo('Concentración final'), '500');
    expect(find.text('0.911 g'), findsOneWidget);

    // En % no hace falta la masa molar: el campo se va. 2 % de 10 mL → 0,2 g
    await tocar(tester, find.text('mM'));
    await tocar(tester, find.text('%').last);
    expect(campo('Masa molar (g/mol)'), findsNothing);
    await escribir(tester, campo('Concentración final'), '2');
    expect(find.text('0.2 g'), findsOneWidget);
  });
}
