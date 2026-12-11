// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Buscar y filtrar en el cuaderno, y el calendario.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/modelos/nota.dart';
import 'package:aeris/main.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

final dia8 = DateTime(2026, 12, 8, 9, 30);
final dia10 = DateTime(2026, 12, 10, 17, 0);

Nota nota(String titulo, DateTime fecha, {String texto = 'Un texto.', int? id}) =>
    Nota(id: id, fecha: fecha, titulo: titulo, texto: texto, modificada: fecha);

ItemCuaderno itemNota(String titulo, DateTime fecha, {String texto = 'Un texto.', int id = 1}) =>
    ItemNota(nota(titulo, fecha, texto: texto, id: id));

ItemCuaderno itemEjecucion(
  DateTime inicio, {
  int id = 1,
  Map<String, String> valores = const {},
  List<Muestra> muestras = const [],
}) =>
    ItemEjecucion(EntradaCuaderno(
      id: id,
      protocolo: pcrEstandar,
      ejecucion: Ejecucion(
        protocoloId: pcrEstandar.id,
        protocoloVersion: pcrEstandar.version,
        inicio: inicio,
        valoresIntroducidos: valores,
        muestras: muestras,
      ),
    ));

List<String> titulos(List<ItemCuaderno> items) => [
      for (final item in items)
        switch (item) {
          ItemNota(:final nota) => nota.titulo,
          ItemEjecucion(:final entrada) => entrada.protocolo.nombre,
        },
    ];

void main() {
  group('Buscar por texto', () {
    final items = [
      itemNota('Siembra de callos', dia10, texto: 'Sembradas 4 placas de C1P.'),
      itemNota('Sección de hojas', dia8, texto: 'Material de la planta 23.', id: 2),
      itemEjecucion(dia8, id: 3, valores: {'Lote de la Taq': 'A123'}),
    ];

    test('No importan las mayúsculas ni los acentos', () {
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'SIEMBRA'))),
          ['Siembra de callos']);
      // "seccion" sin tilde encuentra "Sección"
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'seccion'))),
          ['Sección de hojas']);
      expect(normalizar('Sección Ñ ÁÉÍÓÚ'), 'seccion n aeiou');
    });

    test('Busca también en el texto, no solo en el título', () {
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'placas'))),
          ['Siembra de callos']);
    });

    test('Encuentra una ejecución por lo que se apuntó a mano', () {
      // El número de lote es justo lo que se busca meses después
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'a123'))),
          [pcrEstandar.nombre]);
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'taq'))),
          [pcrEstandar.nombre]);
    });

    test('Y por el código de una muestra', () {
      final conMuestras = [
        itemEjecucion(dia10, muestras: [
          const Muestra(id: 'a', tipo: 'Muestra', codigo: 'Vid-23'),
        ]),
      ];
      expect(filtrarCuaderno(conMuestras, const FiltroCuaderno(texto: 'vid-23')), hasLength(1));
    });

    test('Varias palabras: tienen que estar todas, en cualquier orden', () {
      expect(titulos(filtrarCuaderno(items, const FiltroCuaderno(texto: 'placas siembra'))),
          ['Siembra de callos']);
      expect(filtrarCuaderno(items, const FiltroCuaderno(texto: 'siembra hojas')), isEmpty);
    });

    test('Un filtro vacío devuelve lo mismo que entró', () {
      expect(filtrarCuaderno(items, const FiltroCuaderno()), same(items));
      expect(filtrarCuaderno(items, const FiltroCuaderno(texto: '   ')), same(items));
    });
  });

  group('Filtrar por día', () {
    final items = [itemNota('Hoy', dia10), itemNota('Antes', dia8, id: 2)];

    test('Solo los apuntes de ese día, sea la hora que sea', () {
      // El filtro se queda con el día; la hora del apunte no estorba
      expect(titulos(filtrarCuaderno(items, FiltroCuaderno(dia: soloElDia(dia10)))), ['Hoy']);
      expect(
        titulos(filtrarCuaderno(items, const FiltroCuaderno().conDia(DateTime(2026, 12, 8, 23, 59)))),
        ['Antes'],
      );
      expect(filtrarCuaderno(items, FiltroCuaderno(dia: DateTime(2026, 12, 9))), isEmpty);
    });

    test('El día y el texto se suman', () {
      final filtro = const FiltroCuaderno(texto: 'hoy').conDia(dia8);
      expect(filtrarCuaderno(items, filtro), isEmpty);
      expect(titulos(filtrarCuaderno(items, filtro.conDia(dia10))), ['Hoy']);
      // Quitar el día deja el texto
      expect(filtro.conDia(null).texto, 'hoy');
    });
  });

  test('Cuántos apuntes tiene cada día, para el calendario', () {
    final cuenta = apuntesPorDia([
      itemNota('A', dia10),
      itemNota('B', DateTime(2026, 12, 10, 8), id: 2),
      itemEjecucion(dia8, id: 3),
    ]);
    expect(cuenta[DateTime(2026, 12, 10)], 2);
    expect(cuenta[DateTime(2026, 12, 8)], 1);
    expect(cuenta[DateTime(2026, 12, 9)], isNull);
  });

  test('La lista se parte en días sin cambiar el orden', () {
    final dias = agruparPorDia([
      itemNota('Tarde', dia10),
      itemNota('Mañana', DateTime(2026, 12, 10, 8), id: 2),
      itemNota('Antes', dia8, id: 3),
    ]);
    expect(dias.map((d) => d.dia), [DateTime(2026, 12, 10), DateTime(2026, 12, 8)]);
    expect(titulos(dias.first.items), ['Tarde', 'Mañana']);
    expect(dias.last.items, hasLength(1));
  });

  test('Fechas en español', () {
    expect(formatearDiaLargo(dia10), 'jueves, 10 de diciembre de 2026');
    expect(formatearMes(dia10), 'diciembre de 2026');
    expect(formatearDiaCorto(dia8), '8 de diciembre');
    // Lunes es el primer día de la semana
    expect(formatearDiaLargo(DateTime(2026, 12, 7)), startsWith('lunes'));
  });

  group('En la pantalla', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([pcrEstandar]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    Future<void> abrirCuaderno(WidgetTester tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const AerisApp());
      await tester.tap(find.text('Cuaderno de laboratorio'));
      await tester.pumpAndSettle();
    }

    testWidgets('Cabeceras de día, buscador y calendario', (tester) async {
      await almacenFalso.crearNota(nota('Siembra de callos', dia10, texto: 'Cuatro placas'));
      await almacenFalso.crearNota(nota('Sección de hojas', dia8, texto: 'Planta 23'));
      await abrirCuaderno(tester);

      // Los dos días, cada uno con su cabecera
      expect(find.text('jueves, 10 de diciembre de 2026'), findsOneWidget);
      expect(find.text('martes, 8 de diciembre de 2026'), findsOneWidget);

      // Buscar deja solo una, y su cabecera
      await tester.enterText(find.widgetWithText(TextField, 'Buscar en el cuaderno'), 'seccion');
      await tester.pumpAndSettle();
      expect(find.text('Sección de hojas'), findsOneWidget);
      expect(find.text('Siembra de callos'), findsNothing);
      expect(find.text('jueves, 10 de diciembre de 2026'), findsNothing);

      // Limpiar el buscador devuelve las dos
      await tester.tap(find.byTooltip('Limpiar'));
      await tester.pumpAndSettle();
      expect(find.text('Siembra de callos'), findsOneWidget);

      // Al calendario: el día 10 está marcado con su apunte
      await tester.tap(find.byTooltip('Ver el calendario'));
      await tester.pumpAndSettle();
      expect(find.text('diciembre de 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('dia-2026-12-10')), findsOneWidget);

      // Tocar el día 10 vuelve a la lista con ese día solo
      await tester.tap(find.byKey(const ValueKey('dia-2026-12-10')));
      await tester.pumpAndSettle();
      expect(find.text('Siembra de callos'), findsOneWidget);
      expect(find.text('Sección de hojas'), findsNothing);
      expect(find.text('10 de diciembre'), findsOneWidget); // la etiqueta del filtro

      // Y quitar la etiqueta devuelve el cuaderno entero
      await tester.tap(find.byTooltip('Ver todos los días'));
      await tester.pumpAndSettle();
      expect(find.text('Sección de hojas'), findsOneWidget);
    });

    testWidgets('Un día sin nada no se puede tocar', (tester) async {
      await almacenFalso.crearNota(nota('Siembra', dia10));
      await abrirCuaderno(tester);
      await tester.tap(find.byTooltip('Ver el calendario'));
      await tester.pumpAndSettle();

      InkWell casilla(String clave) => tester.widget<InkWell>(
            find.descendant(of: find.byKey(ValueKey(clave)), matching: find.byType(InkWell)),
          );
      // El 10 tiene un apunte y responde; el 9 está vacío y no
      expect(casilla('dia-2026-12-10').onTap, isNotNull);
      expect(casilla('dia-2026-12-09').onTap, isNull);
    });
  });
}
