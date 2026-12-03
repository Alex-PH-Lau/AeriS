// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/tema.dart';

/// Hoja de cuaderno: papel cuadriculado con la raya roja del margen.
///
/// Se pone en el `body` de cada Scaffold, no una sola vez para toda la app:
/// así cada pantalla lleva su hoja, y en la animación al cambiar de pantalla
/// la nueva tapa a la anterior en vez de verse las dos superpuestas.
class Papel extends StatelessWidget {
  final Widget child;

  /// Con margen, el contenido empieza a la derecha de la raya roja.
  /// Sin él (p. ej. una lista que ya ocupa todo el ancho), solo cuadrícula.
  final bool conMargen;

  const Papel({super.key, required this.child, this.conMargen = true});

  /// Lado de cada cuadro, en píxeles lógicos.
  static const lado = 24.0;

  /// Distancia de la raya del margen al borde izquierdo.
  static const posicionMargen = 20.0;

  @override
  Widget build(BuildContext context) {
    final cuaderno = EstiloCuaderno.of(context);
    return CustomPaint(
      // RepaintBoundary: la cuadrícula no se repinta cada vez que cambia el
      // contenido (el temporizador redibuja una vez por segundo)
      painter: _PintorPapel(cuaderno, conMargen: conMargen),
      child: RepaintBoundary(
        child: Padding(
          padding: EdgeInsets.only(left: conMargen ? posicionMargen + 2 : 0),
          child: child,
        ),
      ),
    );
  }
}

class _PintorPapel extends CustomPainter {
  final EstiloCuaderno cuaderno;
  final bool conMargen;

  _PintorPapel(this.cuaderno, {required this.conMargen});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = cuaderno.papel);

    final linea = Paint()
      ..color = cuaderno.cuadricula
      ..strokeWidth = 1;
    for (var x = Papel.lado; x < size.width; x += Papel.lado) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linea);
    }
    for (var y = Papel.lado; y < size.height; y += Papel.lado) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linea);
    }

    if (conMargen) {
      final margen = Paint()
        ..color = cuaderno.margen
        ..strokeWidth = 1.5;
      canvas.drawLine(
        const Offset(Papel.posicionMargen, 0),
        Offset(Papel.posicionMargen, size.height),
        margen,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorPapel antiguo) =>
      antiguo.cuaderno != cuaderno || antiguo.conMargen != conMargen;
}

/// Cantidad importante marcada con fosforito ("Preparar 15 mL", el volumen
/// de cada reactivo). Como en papel: el color va detrás del texto.
class Fosforito extends StatelessWidget {
  final String texto;
  final TextStyle? estilo;

  const Fosforito(this.texto, {super.key, this.estilo});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: EstiloCuaderno.of(context).fosforito,
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Espacio.minimo),
        child: Text(texto, style: estilo),
      ),
    );
  }
}

/// Título de sección con el subrayado fino de los encabezados del cuaderno.
class TituloSubrayado extends StatelessWidget {
  final String texto;
  final TextStyle? estilo;

  const TituloSubrayado(this.texto, {super.key, this.estilo});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.only(bottom: Espacio.minimo),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tema.colorScheme.onSurface.withValues(alpha: 0.6)),
        ),
      ),
      child: Text(texto, style: estilo ?? tema.textTheme.headlineSmall),
    );
  }
}

/// Aviso escrito en el cuaderno: recuadro rojo fino sobre el papel, sin fondo
/// de color. Para alertas, errores de cálculo y los "> Importante" del texto.
class RecuadroAviso extends StatelessWidget {
  final Widget child;

  const RecuadroAviso({super.key, required this.child});

  /// La misma decoración, para quien la necesite suelta (el Markdown).
  static BoxDecoration decoracion(BuildContext context) => BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: radioCuaderno,
        border: Border.all(color: EstiloCuaderno.of(context).aviso, width: 1.5),
      );

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: decoracion(context),
      child: Padding(padding: const EdgeInsets.all(Espacio.normal), child: child),
    );
  }
}
