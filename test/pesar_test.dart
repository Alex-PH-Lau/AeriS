// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Componentes que se pesan. Los números salen de protocolos reales de
// aislamiento de protoplastos de vid, para que las cuentas se puedan
// comprobar contra el papel.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

const _M = UnidadConcentracion.molar;
const _mM = UnidadConcentracion.milimolar;
const _pc = UnidadConcentracion.porcentaje;
const _gL = UnidadConcentracion.gramosLitro;

/// Se pesa: solo concentración final, sin stock.
Componente pesar(String nombre, double valor, UnidadConcentracion unidad) =>
    Componente(nombre: nombre, final_: Concentracion(valor, unidad));

Componente pipetear(String nombre, double stock, UnidadConcentracion us, double fin, UnidadConcentracion uf) =>
    Componente(nombre: nombre, stock: Concentracion(stock, us), final_: Concentracion(fin, uf));

/// Solución de digestión del Bio-protocol 5190 (Bertini et al., 2025), para
/// 20 mL. Las tres enzimas se pesan; lo demás sale de stocks.
final digestion = PasoSolucion(
  titulo: 'Solución de digestión',
  volumen: 20000,
  componentes: [
    pesar('Celulasa R10', 2, _pc),
    pesar('Macerozima R10', 1, _pc),
    pesar('Pectoliasa Y-23', 0.05, _pc),
    pipetear('CaCl₂·2H₂O', 1, _M, 10, _mM),
    pipetear('MES pH 5.7', 100, _mM, 5, _mM),
    pipetear('Manitol', 1, _M, 0.5, _M),
  ],
);

void main() {
  group('Pesar sólidos', () {
    test('Las enzimas de la digestión: los mismos gramos que el protocolo', () {
      final r = digestion.calcular();

      // Enzimas (pesadas): 2 % de 20 mL = 0,4 g; 1 % = 0,2 g; 0,05 % = 0,01 g
      expect(r.masas[0], closeTo(0.4, 1e-9));
      expect(r.masas[1], closeTo(0.2, 1e-9));
      expect(r.masas[2], closeTo(0.01, 1e-9));
      // Lo pipeteado no tiene masa
      expect(r.masas.sublist(3), [null, null, null]);

      // Un sólido no ocupa volumen: se disuelve y luego se enrasa
      expect(r.volumenes.sublist(0, 3), [0, 0, 0]);
      expect(r.volumenes[3], closeTo(200, 1e-9)); // CaCl₂
      expect(r.volumenes[4], closeTo(1000, 1e-9)); // MES
      expect(r.volumenes[5], closeTo(10000, 1e-9)); // manitol
      expect(r.volumenDisolvente, closeTo(8800, 1e-9)); // hasta 20 mL
      expect(digestion.problemas(), isEmpty);
    });

    test('Otras recetas de los artículos', () {
      // PEG 4000 al 40 % en 10 mL → 4 g
      final peg = PasoSolucion(
        titulo: 'Solución de PEG',
        volumen: 10000,
        componentes: [
          pesar('PEG 4000', 40, _pc),
          pipetear('Manitol', 1, _M, 0.2, _M),
          pipetear('CaCl₂·2H₂O', 500, _mM, 100, _mM),
        ],
      );
      expect(peg.calcular().masas.first, closeTo(4, 1e-9));

      // Medio líquido de 1 L: sacarosa 30 g/L y agar 7 g/L
      expect(pesar('Sacarosa', 30, _gL).masa(1e6), closeTo(30, 1e-9));
      expect(pesar('Agar TC', 7, _gL).masa(1e6), closeTo(7, 1e-9));
      // BSA 10 g/L en 10 mL (uhad266) → 0,1 g
      expect(pesar('BSA', 10, _gL).masa(10000), closeTo(0.1, 1e-9));
      // En mg/mL, que es lo mismo que g/L
      expect(UnidadConcentracion.gramosLitro.aGramosLitro, 1);
      expect(UnidadConcentracion.porcentaje.aGramosLitro, 10);
    });

    test('Se escala con las muestras, como lo que se pipetea', () {
      final porMuestra = PasoSolucion(
        titulo: 'Digestión por muestra',
        modo: ModoVolumen.porMuestra,
        volumen: 10000, // 10 mL por muestra
        margen: 1,
        componentes: [pesar('Celulasa R10', 1.5, _pc)],
      );
      // 3 muestras → 30 mL → 1,5 % = 0,45 g
      expect(porMuestra.calcular(muestras: 3).masas.single, closeTo(0.45, 1e-9));
    });

    test('La balanza se lee en g o en mg según el tamaño', () {
      expect(formatearMasa(7), '7 g');
      expect(formatearMasa(0.4), '0.4 g');
      expect(formatearMasa(0.1), '0.1 g');
      expect(formatearMasa(0.01), '10 mg');
      expect(formatearMasa(0.0025), '2.5 mg');
    });

    test('En mM se pesa, pero hace falta la masa molar (lección 33)', () {
      final malo = PasoSolucion(
        titulo: 'Imposible',
        volumen: 1000,
        componentes: [pesar('Manitol', 500, _mM)],
      );
      expect(malo.calcular().masas.single, isNull);
      expect(malo.problemas().single, contains('hace falta la masa molar'));
      // La molaridad se puede pesar: lo que falta es el dato, no la unidad
      expect(UnidadConcentracion.milimolar.sePuedePesar, isTrue);
      expect(UnidadConcentracion.milimolar.necesitaMasaMolar, isTrue);
      // Un tampón 10x no se puede pesar ni con masa molar
      expect(UnidadConcentracion.veces.sePuedePesar, isFalse);
    });

    test('Los sólidos nunca estorban en la suma de volúmenes', () {
      // 40 % de PEG pesado + 90 % de manitol pipeteado: cabe, porque el
      // sólido no ocupa volumen
      final paso = PasoSolucion(
        titulo: 'Cabe',
        volumen: 1000,
        componentes: [pesar('PEG 4000', 40, _pc), pipetear('Manitol', 1, _M, 0.9, _M)],
      );
      expect(paso.problemas(), isEmpty);
      expect(paso.calcular().esValido, isTrue);
    });

    test('El archivo sube a formato 4 solo si hay algo que pesar', () {
      final conPesado = Protocolo(
        id: 'd',
        nombre: 'Digestión',
        version: 1,
        creado: DateTime(2026, 11, 29),
        pasos: [digestion],
      );
      final soloPipeteado = Protocolo(
        id: 'm',
        nombre: 'MMG',
        version: 1,
        creado: DateTime(2026, 11, 29),
        pasos: [
          PasoSolucion(
            titulo: 'MMG',
            volumen: 10000,
            componentes: [pipetear('Manitol', 1, _M, 0.4, _M)],
          ),
        ],
      );

      expect(jsonDecode(exportarProtocolo(conPesado))['formato'], 4);
      expect(jsonDecode(exportarProtocolo(soloPipeteado))['formato'], 3);

      // Ida y vuelta: el que se pesa no lleva 'stock' en el JSON
      final json = digestion.componentes.first.toJson();
      expect(json.containsKey('stock'), isFalse);
      expect(Componente.fromJson(json).sePesa, isTrue);

      final leido = importarProtocolo(exportarProtocolo(conPesado)).pasos.single as PasoSolucion;
      expect(leido.componentes.first.sePesa, isTrue);
      expect(leido.componentes.last.sePesa, isFalse);
      expect(leido.calcular().masas.first, closeTo(0.4, 1e-9));
    });
  });

  testWidgets('La vista distingue pesar de pipetear', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: temaAeris(),
      home: Scaffold(body: SingleChildScrollView(child: VistaSolucion(paso: digestion, muestras: 1))),
    ));

    expect(find.text('Preparar 20 mL'), findsOneWidget);
    expect(find.text('0.4 g'), findsOneWidget); // celulasa, en la balanza
    expect(find.text('10 mg'), findsOneWidget); // pectoliasa
    expect(find.text('pesar · 2 %'), findsOneWidget);
    expect(find.text('200 µL'), findsOneWidget); // CaCl₂, en la pipeta
    expect(find.text('hasta 20 mL'), findsOneWidget);
    // Un icono de balanza por cada sólido
    expect(find.byIcon(Icons.scale), findsNWidgets(3));
  });
}
