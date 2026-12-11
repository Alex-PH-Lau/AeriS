// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// Una fila de la receta: qué, con qué detalle y cuánto.
class FilaReceta {
  final String clave; // la que se guarda en el cuaderno al marcarla
  final String nombre;
  final String detalle; // concentración, "1 M → 150 mM"…
  /// La cantidad de la derecha. Vacía en una lista de cosas que solo se
  /// tachan, sin nada que pipetear ni pesar.
  final String volumen;
  final bool marcable; // la fila del total, por ejemplo, no se marca

  /// Marca de qué hay que hacer: la balanza en lo que se pesa. null = pipetear,
  /// que es lo normal y no necesita icono.
  final IconData? icono;

  const FilaReceta({
    required this.clave,
    required this.nombre,
    this.detalle = '',
    this.volumen = '',
    this.marcable = true,
    this.icono,
  });
}

/// La receta calculada (mastermix o tampón) como lista para ir marcando al
/// pipetear, como se tacha en un cuaderno de papel.
///
/// Sin [onMarcar] (la vista previa del editor) se ve la misma lista sin casillas.
class ListaParaMarcar extends StatelessWidget {
  final List<FilaReceta> filas;
  final Set<String> marcados;
  final ValueChanged<String>? onMarcar;

  const ListaParaMarcar({
    super.key,
    required this.filas,
    this.marcados = const {},
    this.onMarcar,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final conCasillas = onMarcar != null;
    final marcables = filas.where((f) => f.marcable).toList();
    final hechas = marcables.where((f) => marcados.contains(f.clave)).length;
    // La primera sin marcar se resalta: es la que toca pipetear ahora
    final siguiente = conCasillas
        ? marcables.where((f) => !marcados.contains(f.clave)).firstOrNull?.clave
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (conCasillas)
          Padding(
            padding: const EdgeInsets.only(bottom: Espacio.pequeno),
            child: Text(
              hechas == marcables.length
                  ? 'Todo añadido ($hechas de ${marcables.length})'
                  : '$hechas de ${marcables.length} añadidos',
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
        for (final fila in filas)
          _Fila(
            fila: fila,
            conCasilla: conCasillas && fila.marcable,
            marcada: marcados.contains(fila.clave),
            esLaSiguiente: fila.clave == siguiente,
            onTap: conCasillas && fila.marcable ? () => onMarcar!(fila.clave) : null,
          ),
      ],
    );
  }
}

class _Fila extends StatelessWidget {
  final FilaReceta fila;
  final bool conCasilla;
  final bool marcada;
  final bool esLaSiguiente;
  final VoidCallback? onTap;

  const _Fila({
    required this.fila,
    required this.conCasilla,
    required this.marcada,
    required this.esLaSiguiente,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final esTotal = !fila.marcable;

    // Marcada: tachada y atenuada, como en papel. El total, en negrita.
    final estilo = tema.textTheme.bodyLarge!.copyWith(
      fontWeight: esTotal ? FontWeight.bold : null,
      color: marcada ? colores.outline : null,
      decoration: marcada ? TextDecoration.lineThrough : null,
    );

    final contenido = Padding(
      padding: const EdgeInsets.symmetric(vertical: Espacio.medio, horizontal: Espacio.pequeno),
      child: Row(
        children: [
          if (conCasilla) ...[
            Icon(
              marcada ? Icons.check_box : Icons.check_box_outline_blank,
              size: Medida.iconoGrande,
              color: marcada ? colores.outline : colores.primary,
            ),
            const SizedBox(width: Espacio.medio),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fila.nombre, style: estilo),
                if (fila.detalle.isNotEmpty)
                  Text(
                    fila.detalle,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: colores.onSurfaceVariant,
                      decoration: marcada ? TextDecoration.lineThrough : null,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Espacio.medio),
          if (fila.icono case final icono?)
            Padding(
              padding: const EdgeInsets.only(right: Espacio.minimo),
              child: Icon(
                icono,
                size: Medida.icono,
                color: marcada ? colores.outline : colores.onSurfaceVariant,
              ),
            ),
          // Lo que queda por pipetear, en fosforito; lo hecho, ya no
          if (fila.volumen.isEmpty)
            const SizedBox.shrink()
          else if (fila.marcable && !marcada)
            Fosforito(fila.volumen, estilo: estilo)
          else
            Text(fila.volumen, style: estilo),
        ],
      ),
    );

    return Semantics(
      checked: conCasilla ? marcada : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: esLaSiguiente ? EstiloCuaderno.of(context).resaltado : null,
          border: Border(
            // El total, separado del resto con una línea más gruesa
            top: esTotal ? BorderSide(color: colores.onSurface, width: 1.5) : BorderSide.none,
            bottom: BorderSide(color: tema.dividerColor),
          ),
        ),
        // InkWell en toda la fila: con guantes, mejor una zona grande que una casilla pequeña
        child: onTap == null ? contenido : InkWell(onTap: onTap, child: contenido),
      ),
    );
  }
}
