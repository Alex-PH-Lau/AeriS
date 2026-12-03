// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// El recuento en cámara. Los números se pueden comprobar a mano: una Neubauer
// de cuadro grande son 0,1 µL, así que la media por cuadro × 10⁴ son las
// células/mL de lo que se contó.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/modelos/ejemplos.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/servicios/intercambio.dart';
import 'package:aeris/tema.dart';

import 'almacen_de_prueba.dart';
import 'avisos_de_prueba.dart';

/// Contar protoplastos y dejarlos a 2,5 × 10⁵ /mL en MMG, con alícuotas de
/// 200 µL para transfectar (como en Scintilla et al., 2022).
const contar = PasoRecuento(
  titulo: 'Contar los protoplastos',
  densidadObjetivo: 250000,
  volumenAlicuota: 200,
);

final conRecuento = Protocolo(
  id: 'r',
  nombre: 'Aislamiento',
  version: 1,
  creado: DateTime(2026, 11, 30),
  pasos: [
    contar,
    const PasoInstrucciones(titulo: 'Transfectar', texto: 'Añadir el DNA y el PEG.'),
  ],
);

/// Lo que se teclea al ejecutar: cuatro cuadros y una dilución 1:10.
Map<String, String> valoresDe(List<String> cuadros, {String? dilucion, String? volumen}) => {
      for (var i = 0; i < cuadros.length; i++) contar.claveCuadro(i): cuadros[i],
      if (dilucion != null) contar.claveDilucion: dilucion,
      if (volumen != null) contar.claveVolumen: volumen,
    };

void main() {
  group('La cuenta', () {
    test('Media por cuadro, densidad y total', () {
      // 22, 25, 19, 26 → media 23. En 0,1 µL → 230 células/µL → 2,3 × 10⁵ /mL
      final r = contar.calcular(cuentas: [22, 25, 19, 26]);
      expect(r.media, closeTo(23, 1e-9));
      expect(r.porMl, closeTo(230000, 1e-6));
      // En el mL en el que se resuspendió
      expect(r.total, closeTo(230000, 1e-6));
    });

    test('La dilución del recuento multiplica', () {
      // Lo mismo, pero contado 1:10: hay diez veces más
      final r = contar.calcular(cuentas: [22, 25, 19, 26], dilucion: 10);
      expect(r.porMl, closeTo(2300000, 1e-6));
      expect(r.total, closeTo(2300000, 1e-6));
    });

    test('Cuánto MMG hay que añadir para la densidad objetivo', () {
      // 2,3 × 10⁶ protoplastos en 1 mL, a 2,5 × 10⁵ /mL → 9,2 mL en total
      final r = contar.calcular(cuentas: [22, 25, 19, 26], dilucion: 10);
      expect(r.volumenFinal, closeTo(9200, 1e-6));
      expect(r.volumenAnadir, closeTo(8200, 1e-6)); // sobre el mL que ya hay
      expect(r.hayQueConcentrar, isFalse);
      // 9,2 mL en alícuotas de 200 µL
      expect(r.alicuotas, 46);
      expect(r.celulasPorAlicuota, closeTo(50000, 1e-6));
    });

    test('Si está demasiado diluida, hay que concentrar', () {
      // 10 células por cuadro sin diluir en 1 mL: 10⁵ /mL, por debajo del
      // objetivo. El volumen final es menor que el que hay.
      final r = contar.calcular(cuentas: [10, 10, 10, 10]);
      expect(r.porMl, closeTo(100000, 1e-6));
      expect(r.volumenFinal, closeTo(400, 1e-6));
      expect(r.volumenAnadir, closeTo(-600, 1e-6));
      expect(r.hayQueConcentrar, isTrue);
    });

    test('Otras cámaras y otros volúmenes', () {
      // Fuchs-Rosenthal: un cuadro son 0,64 µL
      const fuchs = PasoRecuento(titulo: 'Contar', volumenCuadro: 0.64, cuadros: 1);
      expect(fuchs.calcular(cuentas: [64]).porMl, closeTo(100000, 1e-6));

      // Resuspendido en 500 µL en vez de 1 mL: la mitad de células totales
      final r = contar.calcular(cuentas: [20], volumenSuspension: 500);
      expect(r.porMl, closeTo(200000, 1e-6));
      expect(r.total, closeTo(100000, 1e-6));
    });

    test('Sin densidad objetivo, solo cuenta', () {
      const soloContar = PasoRecuento(titulo: 'Contar', cuadros: 1);
      final r = soloContar.calcular(cuentas: [20]);
      expect(r.porMl, closeTo(200000, 1e-6));
      expect(r.volumenFinal, isNull);
      expect(r.volumenAnadir, isNull);
      expect(r.alicuotas, isNull);
      expect(soloContar.problemas(), isEmpty);
    });

    test('Como se escribe en los protocolos', () {
      expect(formatearCelulas(250000), '2.5 × 10⁵');
      expect(formatearCelulas(2300000), '2.3 × 10⁶');
      expect(formatearCelulas(1000000), '1 × 10⁶'); // sin "10 × 10⁵"
      expect(formatearCelulas(5e4), '5 × 10⁴');
      expect(formatearCelulas(1.25e8), '1.25 × 10⁸');
      expect(formatearCelulas(250), '250'); // por debajo de mil, tal cual
      expect(formatearCelulas(0), '0');
    });
  });

  group('Lo que se teclea', () {
    test('Los cuadros a medias no impiden ver la densidad', () {
      // Dos cuadros contados de cuatro: la media es de esos dos
      final r = recuentoIntroducido(contar, valoresDe(['20', '30']));
      expect(r!.media, closeTo(25, 1e-9));
      // Pero no se puede avanzar hasta contarlos todos
      expect(problemaRecuento(contar, valoresDe(['20', '30'])), contains('llevas 2'));
      expect(recuentoCompleto(contar, valoresDe(['20', '30', '25', '26'])), isTrue);
    });

    test('Sin ningún cuadro no hay nada que mostrar', () {
      expect(recuentoIntroducido(contar, const {}), isNull);
      expect(recuentoCompleto(contar, const {}), isFalse);
      // Texto que no es un número: como si no estuviera
      expect(recuentoIntroducido(contar, valoresDe(['no sé'])), isNull);
    });

    test('Cero células no es un recuento válido', () {
      expect(
        problemaRecuento(contar, valoresDe(['0', '0', '0', '0'])),
        contains('ninguna célula'),
      );
    });

    test('La dilución y el volumen valen lo del protocolo si se dejan vacíos', () {
      expect(dilucionIntroducida(contar, const {}), 1);
      expect(volumenIntroducido(contar, const {}), 1000);
      // Una dilución de 0 sería una división por cero: se toma como 1
      expect(dilucionIntroducida(contar, valoresDe([], dilucion: '0')), 1);
      expect(dilucionIntroducida(contar, valoresDe([], dilucion: '10')), 10);
      expect(volumenIntroducido(contar, valoresDe([], volumen: '500')), 500);
    });

    test('Dos recuentos en el mismo protocolo no se mezclan', () {
      const otro = PasoRecuento(titulo: 'Contar al final');
      expect(contar.claveCuadro(0), isNot(otro.claveCuadro(0)));
      expect(contar.claveCuadro(0), 'Contar los protoplastos · Cuadro 1');
    });
  });

  test('Mal configurado: lo dice el editor', () {
    expect(
      const PasoRecuento(titulo: 'x', volumenCuadro: 0).problemas().single,
      contains('volumen del cuadro'),
    );
    expect(
      const PasoRecuento(titulo: 'x', cuadros: 0).problemas().single,
      contains('al menos un cuadro'),
    );
    expect(
      const PasoRecuento(titulo: 'x', volumenAlicuota: 200).problemas().single,
      contains('hace falta una densidad objetivo'),
    );
    expect(
      const PasoRecuento(titulo: 'x', densidadObjetivo: 1000, disolvente: ' ').problemas().single,
      contains('con qué se diluye'),
    );
  });

  test('El archivo sube a formato 5 si hay un recuento', () {
    expect(jsonDecode(exportarProtocolo(conRecuento))['formato'], 5);
    expect(jsonDecode(exportarProtocolo(pcrEstandar))['formato'], 1);

    final leido = importarProtocolo(exportarProtocolo(conRecuento)).pasos.first as PasoRecuento;
    expect(leido.densidadObjetivo, 250000);
    expect(leido.volumenAlicuota, 200);
    expect(leido.volumenCuadro, 0.1);
    expect(leido.disolvente, 'MMG');

    // Lo opcional no viaja si no está
    const soloContar = PasoRecuento(titulo: 'Contar');
    expect(soloContar.toJson().containsKey('densidadObjetivo'), isFalse);
    expect(PasoRecuento.fromJson(soloContar.toJson()).densidadObjetivo, isNull);
  });

  group('Al ejecutarlo', () {
    late AlmacenEnMemoria almacenFalso;
    setUp(() {
      almacenFalso = AlmacenEnMemoria([conRecuento]);
      almacen = almacenFalso;
      avisos = AvisosDePrueba();
    });

    testWidgets('Contar, ver la densidad y que quede en el cuaderno', (tester) async {
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(theme: temaAeris(), home: PantallaEjecucion(protocolo: conRecuento)));
      await tester.pumpAndSettle();

      // Sin contar nada no se puede avanzar
      expect(find.textContaining('En cuanto apuntes un cuadro'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 1 de 2'), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await tester.enterText(find.byKey(ValueKey('recuento-${contar.claveCuadro(i)}')), '23');
        await tester.pump();
      }
      await tester.enterText(find.byKey(ValueKey('recuento-${contar.claveDilucion}')), '10');
      await tester.pumpAndSettle();

      // 23 por cuadro, 1:10 → 2,3 × 10⁶ /mL, y 8,2 mL de MMG para bajar a 2,5 × 10⁵
      expect(find.text('2.3 × 10⁶ /mL'), findsOneWidget);
      expect(find.text('8.2 mL'), findsOneWidget);
      expect(find.textContaining('46 alícuotas'), findsOneWidget);

      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Paso 2 de 2'), findsOneWidget);

      // Lo contado queda apuntado, no solo el resultado
      final guardada = almacenFalso.ejecuciones.values.single;
      expect(guardada.valoresIntroducidos[contar.claveCuadro(0)], '23');
      expect(guardada.valoresIntroducidos[contar.claveDilucion], '10');
    });
  });
}
