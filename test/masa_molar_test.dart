// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Pesar algo que viene en molaridad. Los números son del protocolo de Tricoli
// y Debernardi (2023), que no da ni una sola solución madre: todo en molar.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

const _M = UnidadConcentracion.molar;
const _mM = UnidadConcentracion.milimolar;
const _gL = UnidadConcentracion.gramosLitro;
const _x = UnidadConcentracion.veces;

// Masas molares de los compuestos del protocolo
const mManitol = 182.17;
const mCaCl2 = 147.01; // CaCl₂·2H₂O
const mHepes = 238.30;
const mGlicina = 75.07;

Componente pesarMolar(String nombre, double valor, UnidadConcentracion unidad, double masaMolar) =>
    Componente(nombre: nombre, final_: Concentracion(valor, unidad), masaMolar: masaMolar);

/// La solución FW de Tricoli, 50 mL, con todo pesado: el artículo no da stocks.
final fw = PasoSolucion(
  titulo: 'Solución de lavado (FW)',
  volumen: 50000,
  componentes: [
    pesarMolar('Manitol', 0.6, _M, mManitol),
    pesarMolar('CaCl₂·2H₂O', 2, _mM, mCaCl2),
    pesarMolar('HEPES', 5, _mM, mHepes),
    pesarMolar('Glicina', 40, _mM, mGlicina),
    Componente(nombre: 'BSA', final_: const Concentracion(1, _gL)),
  ],
);

void main() {
  group('Pesar en molaridad', () {
    test('Los g/L que salen son los que escribe el propio artículo', () {
      // El artículo da el manitol de la SAS en masa: 72,87 g/L para 0,4 M.
      // 0,4 × 182,17 = 72,868, así que la masa molar es la correcta
      expect(pesarMolar('Manitol', 0.4, _M, mManitol).gramosPorLitro, closeTo(72.868, 1e-3));
      // Y el HEPES: el artículo escribe 1191 mg/L en un sitio y 5 mM en otro
      expect(pesarMolar('HEPES', 5, _mM, mHepes).gramosPorLitro, closeTo(1.1915, 1e-4));
      // La glicina: 3 g/L en un sitio, 40 mM en otro
      expect(pesarMolar('Glicina', 40, _mM, mGlicina).gramosPorLitro, closeTo(3.0028, 1e-4));
    });

    test('La FW entera, para 50 mL', () {
      final r = fw.calcular();
      expect(r.masas[0], closeTo(5.4651, 1e-4)); // manitol: 109,3 g/L × 0,05 L
      expect(r.masas[1], closeTo(0.0147, 1e-4)); // CaCl₂: 2 mM
      expect(r.masas[2], closeTo(0.0596, 1e-4)); // HEPES: 59,6 mg
      expect(r.masas[3], closeTo(0.1501, 1e-4)); // glicina: 150 mg
      expect(r.masas[4], closeTo(0.05, 1e-9)); // BSA: 1 g/L, sin masa molar
      // Nada ocupa volumen: todo es sólido y se enrasa
      expect(r.volumenDisolvente, closeTo(50000, 1e-9));
      expect(fw.problemas(), isEmpty);
    });

    test('Da igual en qué unidad de la familia esté escrito', () {
      // 0,6 M, 600 mM y 600000 µM son lo mismo
      for (final c in [
        pesarMolar('Manitol', 0.6, _M, mManitol),
        pesarMolar('Manitol', 600, _mM, mManitol),
        pesarMolar('Manitol', 600000, UnidadConcentracion.micromolar, mManitol),
      ]) {
        expect(c.gramosPorLitro, closeTo(109.302, 1e-3));
      }
    });

    test('Sin masa molar no se calcula, y se dice por qué', () {
      const sinMasa = PasoSolucion(
        titulo: 'FW',
        volumen: 50000,
        componentes: [Componente(nombre: 'Manitol', final_: Concentracion(0.6, _M))],
      );
      expect(sinMasa.calcular().masas.single, isNull);
      expect(sinMasa.problemas().single, contains('hace falta la masa molar'));

      // Una masa molar absurda tampoco vale
      final cero = PasoSolucion(
        titulo: 'FW',
        volumen: 50000,
        componentes: [pesarMolar('Manitol', 0.6, _M, 0)],
      );
      expect(cero.problemas().single, contains('mayor que 0'));
    });

    test('Lo que no se puede pesar nunca: veces y actividad', () {
      // Un tampón 10x o una actividad enzimática no dicen cuántos gramos hay,
      // y no hay masa molar que lo arregle
      expect(_x.sePuedePesar, isFalse);
      expect(UnidadConcentracion.unidadesMl.sePuedePesar, isFalse);
      expect(_M.sePuedePesar, isTrue);
      expect(_M.necesitaMasaMolar, isTrue);
      expect(_gL.necesitaMasaMolar, isFalse);

      const malo = PasoSolucion(
        titulo: 'x',
        volumen: 1000,
        componentes: [Componente(nombre: 'Tampón', final_: Concentracion(1, _x))],
      );
      expect(malo.problemas().single, contains('no se puede pesar en x'));
    });

    test('Pipetear no usa la masa molar', () {
      final pipeteado = Componente(
        nombre: 'Manitol',
        stock: const Concentracion(1, _M),
        final_: const Concentracion(0.6, _M),
        masaMolar: mManitol,
      );
      expect(pipeteado.masa(50000), isNull);
      expect(pipeteado.fraccion, closeTo(0.6, 1e-9));
    });

    test('El archivo sube a formato 7, y solo si hace falta', () {
      Protocolo con(List<Paso> pasos) => Protocolo(
            id: 'p',
            nombre: 'P',
            version: 1,
            creado: DateTime(2026, 12, 1),
            pasos: pasos,
          );
      expect(jsonDecode(exportarProtocolo(con([fw])))['formato'], 7);
      // Pesar en % o g/L sigue siendo del 4
      expect(
        jsonDecode(exportarProtocolo(con([
          const PasoSolucion(
            titulo: 'PEG',
            volumen: 10000,
            componentes: [Componente(nombre: 'PEG 4000', final_: Concentracion(40, UnidadConcentracion.porcentaje))],
          )
        ])))['formato'],
        4,
      );
      // El ajuste por resuspensión también es del 7
      expect(
        jsonDecode(exportarProtocolo(con([
          const PasoRecuento(titulo: 'Contar', densidadObjetivo: 5e6, ajuste: ModoAjuste.resuspender)
        ])))['formato'],
        7,
      );
      expect(
        jsonDecode(exportarProtocolo(con([const PasoRecuento(titulo: 'Contar')])))['formato'],
        5,
      );

      // Ida y vuelta
      final leido = importarProtocolo(exportarProtocolo(con([fw]))).pasos.single as PasoSolucion;
      expect(leido.componentes.first.masaMolar, mManitol);
      expect(leido.componentes.last.masaMolar, isNull); // el BSA no la lleva
      expect(leido.calcular().masas.first, closeTo(5.4651, 1e-4));
    });
  });

  testWidgets('En la receta, la balanza y los gramos', (tester) async {
    tester.view.physicalSize = const Size(2560, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: temaAeris(),
      home: Scaffold(body: SingleChildScrollView(child: VistaSolucion(paso: fw, muestras: 1))),
    ));

    expect(find.text('Preparar 50 mL'), findsOneWidget);
    expect(find.text('5.465 g'), findsOneWidget); // manitol
    expect(find.text('59.58 mg'), findsOneWidget); // HEPES: 1191 mg/L × 0,05 L
    expect(find.text('pesar · 0.6 M'), findsOneWidget);
    expect(find.byIcon(Icons.scale), findsNWidgets(5));
  });
}
