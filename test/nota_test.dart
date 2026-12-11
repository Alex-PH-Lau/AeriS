// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Notas libres del cuaderno: el modelo, la barra de formato y el editor.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/marcas.dart';
import 'package:aeris/modelos/nota.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/servicios/copia_seguridad.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

final hoy = DateTime(2026, 12, 10, 17, 30);

Nota nota(String titulo, {String texto = 'Un texto.', DateTime? fecha, int? id}) => Nota(
      id: id,
      fecha: fecha ?? hoy,
      titulo: titulo,
      texto: texto,
      modificada: fecha ?? hoy,
    );

/// Un valor de texto con el cursor o la selección puestos a mano.
TextEditingValue valor(String texto, {int? desde, int? hasta}) => TextEditingValue(
      text: texto,
      selection: TextSelection(
        baseOffset: desde ?? texto.length,
        extentOffset: hasta ?? desde ?? texto.length,
      ),
    );

void main() {
  group('La barra de formato', () {
    test('Rodea la selección y la deja seleccionada', () {
      final r = aplicarMarca(valor('poner 10 mL', desde: 6, hasta: 11), Marca.negrita);
      expect(r.text, 'poner **10 mL**');
      // Lo seleccionado sigue siendo el texto, no los asteriscos
      expect(r.text.substring(r.selection.start, r.selection.end), '10 mL');
    });

    test('El mismo botón quita la marca', () {
      // Con los asteriscos dentro de la selección
      expect(
        aplicarMarca(valor('poner **10 mL**', desde: 6, hasta: 15), Marca.negrita).text,
        'poner 10 mL',
      );
      // Y seleccionando solo el texto de dentro
      final r = aplicarMarca(valor('poner **10 mL**', desde: 8, hasta: 13), Marca.negrita);
      expect(r.text, 'poner 10 mL');
      expect(r.text.substring(r.selection.start, r.selection.end), '10 mL');
    });

    test('Sin selección, el cursor queda donde se va a escribir', () {
      final r = aplicarMarca(valor('nota: ', desde: 6), Marca.negrita);
      expect(r.text, 'nota: ****');
      expect(r.selection.isCollapsed, isTrue);
      expect(r.selection.baseOffset, 8); // entre los dos pares
    });

    test('Las marcas de línea van al principio', () {
      expect(aplicarMarca(valor('Lavar', desde: 2), Marca.lista).text, '- Lavar');
      expect(aplicarMarca(valor('Lavar', desde: 2), Marca.cita).text, '> Lavar');
      expect(aplicarMarca(valor('Lavar', desde: 2), Marca.titulo).text, '## Lavar');
    });

    test('La lista numerada numera de verdad', () {
      final r = aplicarMarca(valor('uno\ndos\ntres', desde: 0, hasta: 12), Marca.numerada);
      expect(r.text, '1. uno\n2. dos\n3. tres');
      // Y se quita entera, aunque los números sean distintos
      expect(aplicarMarca(r, Marca.numerada).text, 'uno\ndos\ntres');
    });

    test('Una línea no es dos cosas a la vez', () {
      final lista = aplicarMarca(valor('Lavar', desde: 0), Marca.lista);
      expect(lista.text, '- Lavar');
      // Al pedir título, deja de ser elemento de lista
      expect(aplicarMarca(lista, Marca.titulo).text, '## Lavar');
    });

    test('Solo quita el prefijo si lo llevan todas las líneas', () {
      final mezcla = valor('- uno\ndos', desde: 0, hasta: 9);
      final r = aplicarMarca(mezcla, Marca.lista);
      expect(r.text, '- uno\n- dos'); // la que faltaba se añade
      expect(aplicarMarca(r, Marca.lista).text, 'uno\ndos');
    });

    test('Trabaja con la línea del cursor, no con todo el texto', () {
      final r = aplicarMarca(valor('uno\ndos\ntres', desde: 5), Marca.lista);
      expect(r.text, 'uno\n- dos\ntres');
    });

    test('Una selección al revés o sin poner no rompe nada', () {
      // Arrastrada de derecha a izquierda
      final alReves = TextEditingValue(
        text: 'poner 10 mL',
        selection: const TextSelection(baseOffset: 11, extentOffset: 6),
      );
      expect(aplicarMarca(alReves, Marca.negrita).text, 'poner **10 mL**');
      // Sin selección válida: al final del texto
      const sinCursor = TextEditingValue(text: 'poner');
      expect(aplicarMarca(sinCursor, Marca.cursiva).text, 'poner**');
    });
  });

  group('La nota', () {
    test('Para guardarla hace falta título y texto', () {
      expect(nota('Siembra').problemas(), isEmpty);
      expect(nota('  ', texto: 'algo').problemas().single, contains('título'));
      expect(nota('Siembra', texto: '   ').problemas().single, contains('vacía'));
    });

    test('El resumen quita las marcas de Markdown', () {
      final n = nota('x', texto: '## Día 1\n\nSembradas **4 placas** de [C1P](http://x).');
      expect(n.resumen, 'Día 1 Sembradas 4 placas de C1P.');
    });

    test('El resumen se corta, no desborda la tarjeta', () {
      expect(nota('x', texto: 'a' * 300).resumen.length, 120);
      expect(nota('x', texto: 'a' * 300).resumen, endsWith('…'));
    });

    test('Se avisa de una nota retocada otro día', () {
      expect(nota('x').retocada, isFalse);
      expect(
        nota('x').copiar(modificada: hoy.add(const Duration(days: 3))).retocada,
        isTrue,
      );
      // Retocarla el mismo día no cuenta: se está escribiendo
      expect(
        nota('x').copiar(modificada: hoy.add(const Duration(hours: 2))).retocada,
        isFalse,
      );
    });

    test('Ida y vuelta por JSON', () {
      final json = jsonDecode(jsonEncode(nota('Siembra', texto: '**4** placas').toJson()))
          as Map<String, dynamic>;
      final leida = Nota.fromJson(json);
      expect(leida.titulo, 'Siembra');
      expect(leida.texto, '**4** placas');
      expect(leida.fecha, hoy);
      expect(leida.id, isNull); // el id es de cada dispositivo
      // Una copia antigua sin 'modificada' no se rompe
      json.remove('modificada');
      expect(Nota.fromJson(json).modificada, hoy);
    });
  });

  test('El cuaderno mezcla ejecuciones y notas por fecha', () {
    final ejecucion = Ejecucion(
      protocoloId: pcrEstandar.id,
      protocoloVersion: pcrEstandar.version,
      inicio: DateTime(2026, 12, 9, 10),
    );
    final items = mezclarCuaderno(
      [EntradaCuaderno(id: 1, ejecucion: ejecucion, protocolo: pcrEstandar)],
      [
        nota('Vieja', fecha: DateTime(2026, 12, 1), id: 2),
        nota('Nueva', fecha: DateTime(2026, 12, 10), id: 3),
      ],
    );
    expect(items.map((i) => switch (i) {
          ItemEjecucion(:final entrada) => entrada.protocolo.nombre,
          ItemNota(:final nota) => nota.titulo,
        }), ['Nueva', pcrEstandar.nombre, 'Vieja']);
  });

  group('En la app', () {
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

    testWidgets('Escribir una nota con la barra de formato y guardarla', (tester) async {
      await abrirCuaderno(tester);
      expect(find.textContaining('El cuaderno está vacío'), findsOneWidget);

      await tester.tap(find.text('Añadir nota'));
      await tester.pumpAndSettle();

      // Sin título ni texto no se guarda
      await tester.tap(find.text('Guardar nota'));
      await tester.pumpAndSettle();
      expect(find.text('Falta algo'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Siembra de callos');
      await tester.enterText(
        find.widgetWithText(TextField, 'Lo que ha pasado hoy…'),
        'Sembradas 4 placas',
      );
      await tester.pumpAndSettle();

      // La barra de formato actúa sobre el texto escrito
      await tester.tap(find.byTooltip('Lista'));
      await tester.pumpAndSettle();

      // Y la vista previa lo muestra con formato
      await tester.tap(find.byTooltip('Ver cómo queda'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sembradas 4 placas'), findsOneWidget);

      await tester.tap(find.text('Guardar nota'));
      await tester.pumpAndSettle();

      // Aparece en el cuaderno, con su resumen
      expect(find.text('Siembra de callos'), findsOneWidget);
      expect(find.textContaining('Sembradas 4 placas'), findsOneWidget);
      final guardada = almacenFalso.notasGuardadas.values.single;
      expect(guardada.titulo, 'Siembra de callos');
      expect(guardada.texto, '- Sembradas 4 placas');
    });

    testWidgets('Retocar y borrar una nota que ya está', (tester) async {
      await almacenFalso.crearNota(nota('Siembra', texto: 'Cuatro placas'));
      await abrirCuaderno(tester);

      await tester.tap(find.text('Siembra'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Siembra de C1P');
      await tester.tap(find.text('Guardar nota'));
      await tester.pumpAndSettle();

      expect(find.text('Siembra de C1P'), findsOneWidget);
      expect(almacenFalso.notasGuardadas.values.single.titulo, 'Siembra de C1P');

      await tester.tap(find.text('Siembra de C1P'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Borrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar'));
      await tester.pumpAndSettle();

      expect(almacenFalso.notasGuardadas, isEmpty);
      expect(find.textContaining('El cuaderno está vacío'), findsOneWidget);
    });

    test('Las notas van en la copia de seguridad', () async {
      await almacenFalso.crearNota(nota('Siembra', texto: 'Cuatro placas'));
      final copia = await crearCopia(almacenFalso, ahora: hoy);
      final json = jsonDecode(copia) as Map<String, dynamic>;
      expect(json['formato'], 8); // con notas, hace falta la 8
      expect((json['notas'] as List).single['titulo'], 'Siembra');

      // Restaurar en un dispositivo vacío la trae
      final otro = AlmacenEnMemoria([pcrEstandar]);
      final resumen = await restaurarCopia(copia, otro);
      expect(resumen.notasNuevas, 1);
      expect((await otro.notas()).single.titulo, 'Siembra');

      // Y restaurarla otra vez no la duplica
      final segundo = await restaurarCopia(copia, otro);
      expect(segundo.notasNuevas, 0);
      expect(segundo.notasRepetidas, 1);
      expect((await otro.notas()).length, 1);
    });

    test('Una copia sin notas sigue siendo del formato de siempre', () async {
      final json = jsonDecode(await crearCopia(almacenFalso, ahora: hoy)) as Map<String, dynamic>;
      expect(json.containsKey('notas'), isFalse);
      expect(json['formato'], 1);
    });
  });
}
