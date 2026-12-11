// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/main.dart';
import 'package:aeris/modelos/cita.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/pantallas/agenda.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/copia_seguridad.dart';
import 'package:aeris/tema.dart';
import 'almacen_de_prueba.dart';

void main() {
  final hoy = DateTime(2026, 5, 10, 9);

  // Las citas llevan hora: a las 9 de la mañana
  DateTime dentroDe(int dias) => DateTime(2026, 5, 10 + dias, 9);

  // El día de la agenda es el día pelado, a medianoche: es lo que devuelven
  // diaEnLaAgenda y las claves de agendaPorDia
  DateTime elDia(int dias) => DateTime(2026, 5, 10 + dias);

  Cita cita(int dias, String titulo, {int? id, String? protocoloId}) => Cita(
        id: id,
        cuando: dentroDe(dias),
        titulo: titulo,
        protocoloId: protocoloId,
      );

  Cita limite(int dias, String titulo, {int? id}) => Cita(
        id: id,
        cuando: dentroDe(dias),
        tipo: TipoFecha.antesDe,
        titulo: titulo,
      );

  group('en qué día sale cada cosa', () {
    test('un día exacto sale su día', () {
      final item = ItemCita(cita(4, 'Sembrar', id: 1));
      expect(diaEnLaAgenda(item, hoy), elDia(4));
      expect(estaAtrasado(item, hoy), isFalse);
    });

    test('una fecha límite sube a hoy', () {
      final item = ItemCita(limite(4, 'Mandar las placas', id: 1));
      expect(diaEnLaAgenda(item, hoy), soloElDia(hoy));
      // El día que vence ya es hoy: se queda donde está
      expect(diaEnLaAgenda(ItemCita(limite(0, 'Hoy', id: 2)), hoy), soloElDia(hoy));
    });

    test('lo vencido está atrasado, sea del tipo que sea', () {
      expect(estaAtrasado(ItemCita(cita(-1, 'Ayer', id: 1)), hoy), isTrue);
      expect(estaAtrasado(ItemCita(limite(-1, 'Ayer', id: 2)), hoy), isTrue);
      // Ayer a las 23:00 está atrasado aunque falten horas
      final anoche = Cita(id: 3, cuando: DateTime(2026, 5, 9, 23), titulo: 'Anoche');
      expect(estaAtrasado(ItemCita(anoche), hoy), isTrue);
      // Hoy a la 1:00 y a las 23:00 son hoy
      expect(estaAtrasado(ItemCita(Cita(id: 4, cuando: DateTime(2026, 5, 10, 1), titulo: 'A')), hoy), isFalse);
    });

    test('urge lo atrasado, lo de hoy y las fechas límite', () {
      final items = mezclarAgenda(const [], [
        cita(-2, 'Atrasada', id: 1),
        cita(0, 'Hoy', id: 2),
        cita(3, 'El jueves', id: 3),
        limite(30, 'Antes de fin de mes', id: 4), // sube a hoy: urge
      ]);
      expect(cuantasUrgen(items, hoy), 3);
    });
  });

  group('la mezcla', () {
    test('ordena por fecha y deja fuera lo hecho', () {
      final items = mezclarAgenda(const [], [
        cita(5, 'La última', id: 1),
        cita(-1, 'La primera', id: 2),
        Cita(id: 3, cuando: dentroDe(0), titulo: 'Ya hecha', hecha: hoy),
      ]);
      expect(items.map((i) => i.titulo), ['La primera', 'La última']);
    });

    test('junta las esperas con las citas', () {
      final protocolo = Protocolo(
        id: 'p1',
        nombre: 'Protoplastos',
        version: 1,
        creado: DateTime(2026, 5, 1),
        pasos: const [PasoInstrucciones(titulo: 'Incubar', texto: 'En oscuridad.')],
      );
      final entrada = EntradaCuaderno(
        id: 7,
        protocolo: protocolo,
        ejecucion: Ejecucion(
          protocoloId: 'p1',
          protocoloVersion: 1,
          inicio: hoy,
          estado: EstadoEjecucion.enEspera,
          volverEl: dentroDe(2),
        ),
      );
      // Una ejecución normal no pinta nada en la agenda
      final enMarcha = EntradaCuaderno(
        id: 8,
        protocolo: protocolo,
        ejecucion: Ejecucion(protocoloId: 'p1', protocoloVersion: 1, inicio: hoy),
      );

      final items = mezclarAgenda([entrada, enMarcha], [cita(1, 'Pesar', id: 1)]);
      expect(items.map((i) => i.titulo), ['Pesar', 'Protoplastos']);
      expect(items.last, isA<ItemEspera>());
    });

    test('agrupa por días, con lo atrasado en su cajón', () {
      final items = mezclarAgenda(const [], [
        cita(-1, 'Atrasada', id: 1),
        cita(20, 'Lejos', id: 2),
        cita(3, 'El miércoles', id: 3),
      ]);
      final grupos = agruparAgenda(items, hoy);
      expect(grupos.map((g) => g.dia), [null, elDia(3), elDia(20)]);
      expect(grupos.first.items.single.titulo, 'Atrasada');
    });

    test('una fecha límite lejana se agrupa en hoy, no al final', () {
      final items = mezclarAgenda(const [], [
        limite(25, 'Antes de fin de mes', id: 1),
        cita(2, 'El lunes', id: 2),
      ]);
      final grupos = agruparAgenda(items, hoy);
      // La lista va ordenada por fecha (el límite es el último), pero el día
      // en el que sale es hoy: hay que agrupar por clave, no en un barrido
      expect(grupos.map((g) => g.dia), [soloElDia(hoy), elDia(2)]);
      expect(grupos.first.items.single.titulo, 'Antes de fin de mes');
    });

    test('el calendario cuenta los apuntes por día', () {
      final items = mezclarAgenda(const [], [
        cita(2, 'Una', id: 1),
        cita(2, 'Otra', id: 2),
        limite(9, 'Límite', id: 3),
        cita(-3, 'Vencida', id: 4),
      ]);
      final porDia = agendaPorDia(items, hoy);
      expect(porDia[elDia(2)], 2);
      expect(porDia[soloElDia(hoy)], 1); // la fecha límite
      expect(porDia[elDia(-3)], 1); // lo vencido se queda en su día real
      expect(porDia[elDia(9)], isNull);
    });
  });

  test('la cita va y vuelve de JSON sin el id', () {
    final original = Cita(
      id: 4,
      cuando: dentroDe(3),
      titulo: 'Subcultivar',
      protocoloId: 'p1',
      nota: 'Medio fresco',
    );
    final copia = Cita.fromJson(original.toJson());
    expect(copia.id, isNull);
    expect(copia.cuando, original.cuando);
    expect(copia.titulo, 'Subcultivar');
    expect(copia.protocoloId, 'p1');
    expect(copia.nota, 'Medio fresco');
    expect(copia.pendiente, isTrue);
  });

  test('una cita sin título no vale', () {
    expect(Cita(cuando: hoy, titulo: '  ').problemas(), isNotEmpty);
    expect(Cita(cuando: hoy, titulo: 'Algo').problemas(), isEmpty);
  });

  test('las cabeceras de los días', () {
    expect(cabeceraDeDia(null, hoy), 'Atrasado');
    expect(cabeceraDeDia(soloElDia(hoy), hoy), 'Hoy · 10 de mayo');
    expect(cabeceraDeDia(elDia(1), hoy), 'Mañana · 11 de mayo');
    expect(cabeceraDeDia(elDia(5), hoy), formatearDiaLargo(elDia(5)));
  });

  test('el pie de una cita dice lo que queda', () {
    expect(pieDeCita(cita(3, 'Algo'), hoy), 'El 13 de mayo, en 3 días');
    expect(pieDeCita(limite(3, 'Algo'), hoy), 'Antes del 13 de mayo · quedan 3 días');
    expect(pieDeCita(limite(1, 'Algo'), hoy), 'Antes del 11 de mayo · queda hoy y mañana');
    expect(pieDeCita(limite(0, 'Algo'), hoy), 'Antes del 10 de mayo · hoy es el último día');
  });

  test('el tipo de fecha va y vuelve de JSON', () {
    expect(Cita.fromJson(limite(2, 'Mandar las placas', id: 9).toJson()).tipo,
        TipoFecha.antesDe);
    // Una cita de la lección 38 no trae el campo: es de día exacto
    final vieja = {'cuando': hoy.toIso8601String(), 'titulo': 'Vieja'};
    expect(Cita.fromJson(vieja).tipo, TipoFecha.eseDia);
  });

  test('cuándo toca, en palabras', () {
    expect(cuandoToca(dentroDe(0), hoy), 'hoy');
    expect(cuandoToca(dentroDe(1), hoy), 'mañana');
    expect(cuandoToca(dentroDe(-1), hoy), 'ayer');
    expect(cuandoToca(dentroDe(-4), hoy), 'hace 4 días');
    expect(cuandoToca(dentroDe(6), hoy), 'en 6 días');
  });

  group('la pantalla', () {
    late AlmacenEnMemoria memoria;

    setUp(() {
      memoria = AlmacenEnMemoria();
      almacen = memoria;
    });

    testWidgets('programar algo lo guarda y sale en la lista', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const AerisApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Agenda'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No hay nada pendiente'), findsOne);

      await tester.tap(find.byIcon(Icons.add)); // el + de la barra
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Subcultivar');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(memoria.citasGuardadas.values.single.titulo, 'Subcultivar');
      expect(find.text('Subcultivar'), findsOne);
      // Por defecto es mañana, y sale bajo la cabecera de mañana
      expect(find.textContaining('Mañana · '), findsOne);
    });

    testWidgets('del calendario a la lista de un día', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      // Con el reloj de verdad: el calendario pinta el mes de hoy
      final pasado = soloElDia(DateTime.now()).add(const Duration(days: 3));
      final otro = soloElDia(DateTime.now()).add(const Duration(days: 4));
      await memoria.crearCita(Cita(cuando: pasado, titulo: 'Subcultivar'));
      await memoria.crearCita(Cita(cuando: otro, titulo: 'Contar células'));

      await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: const PantallaAgenda()));
      await tester.pumpAndSettle();
      expect(find.text('Subcultivar'), findsOne);
      expect(find.text('Contar células'), findsOne);

      await tester.tap(find.byIcon(Icons.calendar_month));
      await tester.pumpAndSettle();
      // Tocar un día vuelve a la lista con solo lo de ese día
      final clave = 'dia-${pasado.toIso8601String().substring(0, 10)}';
      await tester.tap(find.byKey(ValueKey(clave)));
      await tester.pumpAndSettle();

      expect(find.text('Subcultivar'), findsOne);
      expect(find.text('Contar células'), findsNothing);

      // Quitar el chip del día devuelve la lista entera
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Contar células'), findsOne);
    });

    test('las citas van en la copia de seguridad', () async {
      final conProtocolo = AlmacenEnMemoria([pcrEstandar]);
      await conProtocolo.crearCita(limite(3, 'Mandar las placas'));
      final copia = await crearCopia(conProtocolo, ahora: DateTime.now());
      final json = jsonDecode(copia) as Map<String, dynamic>;
      expect(json['formato'], 11); // con citas, hace falta la 11
      expect((json['citas'] as List).single['titulo'], 'Mandar las placas');

      final otro = AlmacenEnMemoria([pcrEstandar]);
      expect((await restaurarCopia(copia, otro)).citasNuevas, 1);
      expect((await otro.citas()).single.tipo, TipoFecha.antesDe);
      // Y restaurarla otra vez no la duplica
      expect((await restaurarCopia(copia, otro)).citasRepetidas, 1);
    });

    testWidgets('marcar como hecha la quita de la lista', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      await memoria.crearCita(Cita(cuando: DateTime.now(), titulo: 'Pesar el PEG'));

      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(), // Papel necesita el tema de cuaderno
        home: const PantallaAgenda(),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Pesar el PEG'), findsOne);
      expect(find.textContaining('Hoy · '), findsOne);

      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(find.text('Pesar el PEG'), findsNothing);
      expect(memoria.citasGuardadas.values.single.pendiente, isFalse);
    });
  });
}
