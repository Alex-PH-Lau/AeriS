// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/borrador_protocolo.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

const _M = UnidadConcentracion.molar;
const _mM = UnidadConcentracion.milimolar;
const _pc = UnidadConcentracion.porcentaje;
const _x = UnidadConcentracion.veces;

Componente comp(String nombre, double stock, UnidadConcentracion us, double fin, UnidadConcentracion uf) =>
    Componente(nombre: nombre, stock: Concentracion(stock, us), final_: Concentracion(fin, uf));

/// El tampón base / de lavado del CoIP, tal cual el PDF (15 mL).
final tamponBase = PasoSolucion(
  titulo: 'Tampón base / de lavado (0,05 % NP-40)',
  volumen: 15000,
  componentes: [
    comp('Tris-HCl pH 7.5', 1, _M, 150, _mM),
    comp('NaCl', 5, _M, 150, _mM),
    comp('Glicerol', 50, _pc, 10, _pc),
    comp('EDTA', 0.5, _M, 10, _mM),
    comp('NaF', 0.1, _M, 1, _mM),
    comp('Na-molibdato', 0.1, _M, 1, _mM),
    comp('NP-40', 10, _pc, 0.05, _pc),
    comp('DTT', 1, _M, 10, _mM),
    comp('PMSF', 0.1, _M, 0.5, _mM),
    comp('P9599', 100, _x, 1, _x),
  ],
);

void main() {
  group('Las cuentas del CoIP', () {
    test('Tampón base: los mismos volúmenes que el PDF', () {
      final r = tamponBase.calcular();
      // En µL, en el orden de la tabla del protocolo
      const esperados = [2250, 450, 3000, 300, 150, 150, 75, 150, 75, 150];
      for (var i = 0; i < esperados.length; i++) {
        expect(r.volumenes[i], closeTo(esperados[i], 1e-6), reason: tamponBase.componentes[i].nombre);
      }
      expect(r.volumenTotal, 15000);
      expect(r.volumenDisolvente, closeTo(8250, 1e-6)); // el "up to 15 mL"
      expect(tamponBase.problemas(), isEmpty);
    });

    test('Tampón de extracción por muestra: 1 mL × muestras + margen', () {
      final extraccion = PasoSolucion(
        titulo: 'Tampón de extracción',
        modo: ModoVolumen.porMuestra,
        volumen: 1000,
        margen: 1.1,
        componentes: [comp('NP-40 (extra)', 10, _pc, 0.15, _pc)],
        disolvente: 'Tampón base',
      );
      final r = extraccion.calcular(muestras: 6);

      expect(r.volumenTotal, closeTo(6600, 1e-6));
      expect(r.volumenes.single, closeTo(99, 1e-6)); // 6,6 mL × 0,15 / 10
      expect(r.volumenDisolvente, closeTo(6501, 1e-6));
    });

    test('El mínimo manda cuando hay pocas muestras', () {
      final bolas = PasoSolucion(
        titulo: 'Tampón de lavado de las bolas',
        modo: ModoVolumen.porMuestra,
        volumen: 100,
        margen: 1.0,
        minimo: 500,
        componentes: [comp('NP-40', 10, _pc, 0.05, _pc)],
      );
      expect(bolas.calcular(muestras: 2).volumenTotal, 500);
      expect(bolas.calcular(muestras: 2).porMinimo, isTrue);
      expect(bolas.calcular(muestras: 8).volumenTotal, 800);
      expect(bolas.calcular(muestras: 8).porMinimo, isFalse);
    });

    test('Un volumen fijo no cambia con las muestras', () {
      expect(tamponBase.calcular(muestras: 20).volumenTotal, 15000);
    });
  });

  group('Unidades', () {
    test('Se convierte dentro de la misma familia', () {
      expect(comp('a', 1, _M, 1, _mM).fraccion, closeTo(0.001, 1e-12));
      expect(
        comp('b', 1, UnidadConcentracion.gramosLitro, 50, UnidadConcentracion.microgramosMl).fraccion,
        closeTo(0.05, 1e-12),
      );
      expect(
        comp('c', 5, UnidadConcentracion.unidadesMicrolitro, 50, UnidadConcentracion.unidadesMl).fraccion,
        closeTo(0.01, 1e-12),
      );
    });

    test('Las unidades se guardan por su símbolo', () {
      expect(UnidadConcentracion.desdeSimbolo('mM'), _mM);
      expect(() => UnidadConcentracion.desdeSimbolo('kg'), throwsArgumentError);
    });

    test('Volúmenes legibles', () {
      expect(formatearVolumen(2250), '2.25 mL');
      expect(formatearVolumen(15000), '15 mL');
      expect(formatearVolumen(450), '450 µL');
      expect(formatearVolumen(75), '75 µL');
      expect(formatearVolumen(12.25), '12.3 µL');
      expect(formatearVolumen(2.5), '2.5 µL');
      expect(formatearVolumen(0.333333), '0.33 µL');
    });
  });

  group('Problemas', () {
    PasoSolucion con(List<Componente> componentes) =>
        PasoSolucion(titulo: 'x', volumen: 1000, componentes: componentes);

    test('Mezclar familias de unidades', () {
      expect(
        con([comp('NaCl', 5, _M, 10, _pc)]).problemas(),
        contains(startsWith('"NaCl": no se puede pasar de M a %')),
      );
    });

    test('Final mayor que el stock', () {
      expect(
        con([comp('NaCl', 150, _mM, 1, _M)]).problemas(),
        contains('"NaCl": la concentración final es mayor que la del stock.'),
      );
    });

    test('Componentes que no caben', () {
      final problemas = con([comp('A', 2, _x, 1, _x), comp('B', 2, _x, 1.5, _x)]).problemas();
      expect(problemas, contains(startsWith('Los componentes suman más')));
    });

    test('Nombres repetidos y vacíos', () {
      final problemas = con([
        comp('NaCl', 5, _M, 1, _mM),
        comp('nacl', 5, _M, 1, _mM),
        comp('', 5, _M, 1, _mM),
      ]).problemas();
      expect(problemas, contains('El componente "nacl" está repetido.'));
      expect(problemas, contains('Todos los componentes necesitan un nombre.'));
    });

    test('El borrador no deja guardar con problemas, y dice en qué paso', () {
      final borrador = BorradorProtocolo()..nombre = 'Tampones';
      final clave = borrador.anadirInstrucciones();
      borrador.reemplazar(clave, con([]));
      expect(borrador.problemas(), contains('Paso 1: Añade al menos un componente.'));
    });
  });

  group('Formato del archivo', () {
    final coip = Protocolo(
      id: 'coip',
      nombre: 'CoIP',
      version: 1,
      creado: DateTime(2026, 11, 23),
      pasos: [tamponBase],
    );

    test('Ida y vuelta por JSON sin perder nada', () {
      final leido = Paso.fromJson(jsonDecode(jsonEncode(tamponBase.toJson()))) as PasoSolucion;
      expect(leido.componentes, hasLength(10));
      expect(leido.componentes.first.final_.unidad, _mM);
      expect(leido.calcular().volumenDisolvente, closeTo(8250, 1e-6));
    });

    test('Un protocolo con soluciones se exporta como formato 3', () {
      expect(jsonDecode(exportarProtocolo(coip))['formato'], 3);
      // y uno sin ellas, como siempre
      expect(jsonDecode(exportarProtocolo(pcrEstandar))['formato'], 1);
      expect(importarProtocolo(exportarProtocolo(coip)).pasos.single, isA<PasoSolucion>());
    });
  });

  testWidgets('La vista muestra cuánto pipetear', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: temaAeris(),
      home: Scaffold(body: SingleChildScrollView(child: VistaSolucion(paso: tamponBase, muestras: 4))),
    ));

    expect(find.text('Preparar 15 mL'), findsOneWidget);
    expect(find.text('2.25 mL'), findsOneWidget); // Tris
    expect(find.text('75 µL'), findsNWidgets(2)); // NP-40 y PMSF
    expect(find.text('hasta 15 mL'), findsOneWidget);
    expect(find.text('(ddH₂O: 8.25 mL)'), findsOneWidget);
  });
}
