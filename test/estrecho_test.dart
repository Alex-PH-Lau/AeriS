// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Lo que cambia en una ventana estrecha (un móvil, o la ventana de Windows
// arrastrada). El fallo que lo motivó: el título de un protocolo salía a un
// carácter por línea porque los botones no le dejaban sitio.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/pantallas/mis_protocolos.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

/// Pone la ventana a [ancho] píxeles lógicos y abre "Mis protocolos".
Future<void> abrirProtocolos(WidgetTester tester, double ancho) async {
  tester.view.physicalSize = Size(ancho * 2, 1400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const AerisApp());
  await tester.tap(find.text('Mis protocolos'));
  await tester.pumpAndSettle();
}

/// El ancho que le queda al título del protocolo.
double anchoDelTitulo(WidgetTester tester) =>
    tester.getSize(find.text(pcrEstandar.nombreCompleto)).width;

void main() {
  setUp(() {
    almacen = AlmacenEnMemoria([pcrEstandar]);
    avisos = AvisosDePrueba();
  });

  testWidgets('En una ventana estrecha, el título tiene sitio para leerse', (tester) async {
    await abrirProtocolos(tester, 400);

    // El fallo era este: con los botones en la misma fila, al título le
    // quedaban unos pocos píxeles y salía una letra por línea
    expect(anchoDelTitulo(tester), greaterThan(150));
    // Y los botones siguen estando, debajo
    expect(find.byTooltip('Editar'), findsOneWidget);
    expect(find.byTooltip('Borrar'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('En una ventana ancha, todo sigue en una fila', (tester) async {
    await abrirProtocolos(tester, 1280);

    expect(anchoDelTitulo(tester), greaterThan(150));
    expect(find.byTooltip('Editar'), findsOneWidget);
    // Los botones están a la altura del título, no debajo
    final titulo = tester.getCenter(find.text(pcrEstandar.nombreCompleto));
    final editar = tester.getCenter(find.byTooltip('Editar'));
    expect((titulo.dy - editar.dy).abs(), lessThan(20));
  });

  test('El ancho a partir del cual caben en una fila', () {
    // Un móvil en vertical nunca llega: sus botones van siempre debajo
    expect(anchoAccionesEnLinea, greaterThan(411));
  });
}
