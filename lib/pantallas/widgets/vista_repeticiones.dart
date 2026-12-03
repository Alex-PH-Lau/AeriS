// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/tema.dart';

/// Una casilla grande por cada vez: "Lavado 1 ✓", "Lavado 2 ✓", "Lavado 3".
///
/// Se marcan EN ORDEN: tocar la 3 marca la 1, la 2 y la 3, porque no tiene
/// sentido haber hecho el tercer lavado sin el segundo. Tocar la última
/// marcada la desmarca, por si se tocó sin querer (con guantes pasa).
class VistaRepeticiones extends StatelessWidget {
  final Repeticion repeticion;
  final int hechas;
  final ValueChanged<int> onCambio;

  const VistaRepeticiones({
    super.key,
    required this.repeticion,
    required this.hechas,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${repeticion.nombre}: $hechas de ${repeticion.veces}',
          style: tema.textTheme.titleLarge,
        ),
        const SizedBox(height: Espacio.medio),
        Wrap(
          spacing: Espacio.medio,
          runSpacing: Espacio.medio,
          children: [
            for (var i = 1; i <= repeticion.veces; i++)
              _Casilla(
                texto: '${repeticion.nombre} $i',
                hecha: i <= hechas,
                // Solo la siguiente pendiente se resalta: es la que toca ahora
                siguiente: i == hechas + 1,
                onTap: () => onCambio(i == hechas ? i - 1 : i),
                colores: colores,
              ),
          ],
        ),
      ],
    );
  }
}

class _Casilla extends StatelessWidget {
  final String texto;
  final bool hecha;
  final bool siguiente;
  final VoidCallback onTap;
  final ColorScheme colores;

  const _Casilla({
    required this.texto,
    required this.hecha,
    required this.siguiente,
    required this.onTap,
    required this.colores,
  });

  @override
  Widget build(BuildContext context) {
    final icono = Icon(hecha ? Icons.check_circle : Icons.radio_button_unchecked);
    final etiqueta = Text(texto);
    // Semantics: para un lector de pantalla, es una casilla marcada o no
    return Semantics(
      checked: hecha,
      child: SizedBox(
        height: Medida.botonGrande,
        child: hecha
            ? FilledButton.icon(onPressed: onTap, icon: icono, label: etiqueta)
            : OutlinedButton.icon(
                onPressed: onTap,
                icon: icono,
                label: etiqueta,
                style: siguiente
                    ? OutlinedButton.styleFrom(side: BorderSide(color: colores.primary, width: 3))
                    : null,
              ),
      ),
    );
  }
}
