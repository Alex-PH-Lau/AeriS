// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// Pinta [hijo] dentro de una app con el tema de AeriS.
Future<void> pintar(WidgetTester tester, Widget hijo, {Brightness brillo = Brightness.light}) {
  return tester.pumpWidget(MaterialApp(
    theme: temaAeris(brillo: brillo),
    home: Scaffold(body: Center(child: hijo)),
  ));
}

void main() {
  testWidgets('Un botón normal, sin estilo propio, ya es grande para usar con guantes',
      (tester) async {
    await pintar(tester, FilledButton(onPressed: () {}, child: const Text('OK')));

    final tamano = tester.getSize(find.byType(FilledButton));
    expect(tamano.height, greaterThanOrEqualTo(Medida.boton));
    expect(tamano.width, greaterThanOrEqualTo(120));
  });

  testWidgets('Los botones de solo icono también tienen un tamaño mínimo', (tester) async {
    await pintar(tester, IconButton(onPressed: () {}, icon: const Icon(Icons.delete)));

    final tamano = tester.getSize(find.byType(IconButton));
    expect(tamano.height, greaterThanOrEqualTo(Medida.botonIcono));
  });

  testWidgets('Un Text sin estilo usa el tamaño de texto normal de la app', (tester) async {
    await pintar(tester, const Text('Hola'));

    final estilo = DefaultTextStyle.of(tester.element(find.text('Hola'))).style;
    expect(estilo.fontSize, 18);
  });

  test('Los campos de texto llevan borde sin tener que pedirlo', () {
    expect(temaAeris().inputDecorationTheme.border, isA<OutlineInputBorder>());
  });

  test('El tema oscuro es otra paleta con los mismos tamaños', () {
    final claro = temaAeris();
    final oscuro = temaAeris(brillo: Brightness.dark);

    expect(oscuro.brightness, Brightness.dark);
    expect(oscuro.colorScheme.primary, isNot(claro.colorScheme.primary));
    // Los tamaños no cambian con el modo oscuro
    expect(oscuro.textTheme.bodyMedium?.fontSize, claro.textTheme.bodyMedium?.fontSize);
  });

  group('Cuaderno', () {
    test('Los dos temas llevan los colores del cuaderno', () {
      expect(temaAeris().extension<EstiloCuaderno>(), EstiloCuaderno.claro);
      expect(temaAeris(brillo: Brightness.dark).extension<EstiloCuaderno>(), EstiloCuaderno.oscuro);
      // El fondo de las pantallas es el papel
      expect(temaAeris().scaffoldBackgroundColor, EstiloCuaderno.claro.papel);
    });

    test('Tinta azul y avisos en rojo', () {
      final colores = temaAeris().colorScheme;
      expect(colores.primary, const Color(0xFF1E2A44));
      expect(colores.onSurface, const Color(0xFF1E2A44));
      expect(colores.error, const Color(0xFFA93226));
    });

    test('Los títulos van en serif; el texto, no', () {
      final textos = temaAeris().textTheme;
      expect(textos.headlineSmall?.fontFamily, fuenteTitulos);
      expect(textos.titleLarge?.fontFamily, fuenteTitulos);
      expect(textos.bodyLarge?.fontFamily, isNot(fuenteTitulos));
      expect(EstiloTexto.paso.fontFamily, isNull); // los pasos, en imprenta
    });

    testWidgets('Los botones son rectos, no píldoras', (tester) async {
      await pintar(tester, FilledButton(onPressed: () {}, child: const Text('OK')));
      final material = tester.widget<Material>(
        find.descendant(of: find.byType(FilledButton), matching: find.byType(Material)),
      );
      expect(material.shape, isA<RoundedRectangleBorder>());
      expect((material.shape! as RoundedRectangleBorder).borderRadius, radioCuaderno);
    });

    testWidgets('El papel deja el contenido a la derecha del margen', (tester) async {
      await pintar(tester, const SizedBox(width: 300, height: 200, child: Papel(child: Text('Hola'))));
      final papel = tester.getTopLeft(find.byType(Papel));
      final texto = tester.getTopLeft(find.text('Hola'));
      expect(texto.dx - papel.dx, greaterThan(Papel.posicionMargen));
    });

    testWidgets('El fosforito pinta el fondo del texto', (tester) async {
      await pintar(tester, const Fosforito('15 mL'));
      final caja = tester.widget<DecoratedBox>(
        find.ancestor(of: find.text('15 mL'), matching: find.byType(DecoratedBox)).first,
      );
      expect((caja.decoration as BoxDecoration).color, EstiloCuaderno.claro.fosforito);
    });
  });
}
