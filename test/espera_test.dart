// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Protocolos de varios días: la espera aparca la ejecución con una fecha de
// vuelta en vez de contar los segundos.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/borrador_protocolo.dart';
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

/// Cultivo del Bio-protocol: sembrar, esperar 60 días, mirar.
final cultivo = Protocolo(
  id: 'cultivo',
  nombre: 'Cultivo de los protoplastos',
  version: 1,
  creado: DateTime(2026, 12, 11),
  pasos: const [
    PasoInstrucciones(
      titulo: 'Sembrar las gotas',
      texto: 'Cuatro gotas por placa.',
      espera: Espera(Duration(days: 60)),
    ),
    PasoInstrucciones(titulo: 'Mirar las colonias', texto: 'Al microscopio invertido.'),
  ],
);

/// Subcultivos: cada 14 días, tres veces.
final subcultivos = Protocolo(
  id: 'sub',
  nombre: 'Subcultivos',
  version: 1,
  creado: DateTime(2026, 12, 11),
  pasos: const [
    PasoInstrucciones(
      titulo: 'Pasar a medio fresco',
      texto: 'Pasar el callo a una placa nueva.',
      espera: Espera(Duration(days: 14)),
      repeticion: Repeticion(3, nombre: 'Subcultivo'),
    ),
    PasoInstrucciones(titulo: 'Evaluar', texto: 'Contar las masas embriogénicas.'),
  ],
);

void main() {
  group('El modelo', () {
    test('Cómo se lee una espera', () {
      expect(const Espera(Duration(days: 60)).etiqueta, '60 días');
      expect(const Espera(Duration(days: 14)).etiqueta, '2 semanas');
      expect(const Espera(Duration(days: 1)).etiqueta, '1 día');
      expect(const Espera(Duration(days: 10)).etiqueta, '10 días'); // no son semanas justas
      expect(const Espera(Duration(hours: 16)).etiqueta, '16 horas');
    });

    test('La vuelta se cuenta desde que se acaba el paso, no desde el inicio', () {
      // El protocolo empezó el día 1, pero la siembra se terminó el día 3:
      // los 60 días corren desde el 3
      final finDelPaso = DateTime(2026, 12, 3, 18, 30);
      expect(
        const Espera(Duration(days: 60)).vueltaDesde(finDelPaso),
        DateTime(2027, 2, 1, 18, 30),
      );
    });

    test('Aparcar y reanudar una ejecución', () {
      final ejecucion = Ejecucion(
        protocoloId: 'cultivo',
        protocoloVersion: 1,
        inicio: DateTime(2026, 12, 11, 10),
      );
      final aparcada = ejecucion.esperarHasta(DateTime(2027, 2, 9));
      expect(aparcada.estado, EstadoEjecucion.enEspera);
      expect(aparcada.volverEl, DateTime(2027, 2, 9));
      expect(aparcada.tocaVolver(DateTime(2027, 2, 8)), isFalse);
      expect(aparcada.tocaVolver(DateTime(2027, 2, 9)), isTrue);

      final reanudada = aparcada.reanudar();
      expect(reanudada.estado, EstadoEjecucion.enProceso);
      expect(reanudada.volverEl, isNull);

      // Ida y vuelta por JSON, que es lo que guarda la base de datos
      final leida = Ejecucion.fromJson(
        jsonDecode(jsonEncode(aparcada.toJson())) as Map<String, dynamic>,
      );
      expect(leida.estado, EstadoEjecucion.enEspera);
      expect(leida.volverEl, DateTime(2027, 2, 9));
      // Una ejecución normal no lleva la clave
      expect(ejecucion.toJson().containsKey('volverEl'), isFalse);
    });

    test('Temporizador y espera no van juntos', () {
      BorradorProtocolo conPaso(Paso paso) {
        final borrador = BorradorProtocolo()..nombre = 'Cultivo';
        borrador.reemplazar(borrador.anadirInstrucciones(), paso);
        return borrador;
      }

      expect(conPaso(cultivo.pasos.first).problemas(), isEmpty);
      expect(
        conPaso(const PasoInstrucciones(
          titulo: 'Sembrar',
          texto: 'Cuatro gotas por placa.',
          espera: Espera(Duration(days: 60)),
          temporizador: Temporizador(Duration(minutes: 5)),
        )).problemas().single,
        contains('no puede tener temporizador y espera a la vez'),
      );
    });

    test('Las esperas viajan en el JSON y suben el formato a 10', () {
      expect(jsonDecode(exportarProtocolo(cultivo))['formato'], 10);
      expect(jsonDecode(exportarProtocolo(pcrEstandar))['formato'], 1);

      final leido = importarProtocolo(exportarProtocolo(cultivo)).pasos.first;
      expect(leido.espera?.duracion, const Duration(days: 60));
      expect(cultivo.pasos.last.toJson().containsKey('espera'), isFalse);
    });
  });

  group('Al ejecutarlo', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      avisos = AvisosDePrueba();
    });

    Future<void> ejecutar(WidgetTester tester, Protocolo protocolo) async {
      almacenFalso = AlmacenEnMemoria([protocolo]);
      almacen = almacenFalso;
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: protocolo)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Al llegar a la espera, el protocolo se aparca con su fecha', (tester) async {
      await ejecutar(tester, cultivo);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      expect(find.text('El protocolo queda en espera'), findsOneWidget);
      expect(find.textContaining('Vuelve el'), findsOneWidget);
      expect(find.textContaining('Dentro de 60 días'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      final guardada = almacenFalso.ejecuciones.values.single;
      expect(guardada.estado, EstadoEjecucion.enEspera);
      // 60 días desde ahora, con un margen por si el test tarda
      final faltan = guardada.volverEl!.difference(DateTime.now()).inHours;
      expect(faltan, closeTo(60 * 24, 2));
      // El paso queda apuntado: lo que se hizo, se hizo
      expect(guardada.registros.single.indicePaso, 0);
    });

    testWidgets('Al volver, sigue por el paso siguiente', (tester) async {
      await ejecutar(tester, cultivo);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      // Días después se abre desde el cuaderno. Se tira el árbol anterior
      // antes de montar otro MaterialApp: si no, el Navigator viejo se queda
      // con rutas empujadas que el nuevo no conoce y salta su assert
      final entrada = (await almacenFalso.cuaderno()).single;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(),
        home: PantallaEjecucion(protocolo: cultivo, continuar: entrada),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Paso 2 de 2'), findsOneWidget);
      expect(find.text('Mirar las colonias'), findsOneWidget);
      // Vuelve a estar en marcha y sin fecha de vuelta
      expect(almacenFalso.ejecuciones.values.single.estado, EstadoEjecucion.enProceso);
      expect(almacenFalso.ejecuciones.values.single.volverEl, isNull);
    });

    testWidgets('Una espera que se repite vuelve al mismo paso', (tester) async {
      await ejecutar(tester, subcultivos);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Vuelta 1 de 3'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      // Al volver, otra vez el mismo paso: queda otro subcultivo
      var entrada = (await almacenFalso.cuaderno()).single;
      expect(entrada.ejecucion.repeticiones[0], 1);
      expect(entrada.ejecucion.registros, isEmpty); // el paso no ha terminado

      await tester.pumpWidget(const SizedBox.shrink()); // igual que arriba
      await tester.pumpWidget(MaterialApp(
        theme: temaAeris(),
        home: PantallaEjecucion(protocolo: subcultivos, continuar: entrada),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);
      expect(find.text('Pasar a medio fresco'), findsOneWidget);
    });
  });
}
