// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/tema.dart';

/// Un mes en cuadrícula, con la semana empezando en lunes.
///
/// Se usa en dos sitios: en el cuaderno, marcando los días que tienen trabajo
/// apuntado, y al fechar una nota, con todos los días disponibles. Es propio y
/// no el selector de Material porque hace falta lo primero (marcar los días
/// con apuntes) y porque así sale en español sin añadir el paquete de idiomas.
class Calendario extends StatefulWidget {
  /// Cuántos apuntes tiene cada día. Los días que no están aquí salen
  /// apagados y no se pueden tocar, salvo con [todosLosDias].
  final Map<DateTime, int> apuntes;

  /// Para fechar una nota: cualquier día vale, y no se marca ninguno.
  final bool todosLosDias;

  /// El día que está elegido ahora, si hay alguno.
  final DateTime? elegido;

  /// El mes que se ve al abrirlo.
  final DateTime mesInicial;

  final ValueChanged<DateTime> onElegir;

  const Calendario({
    super.key,
    this.apuntes = const {},
    this.todosLosDias = false,
    this.elegido,
    required this.mesInicial,
    required this.onElegir,
  });

  @override
  State<Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<Calendario> {
  late DateTime _mes = DateTime(widget.mesInicial.year, widget.mesInicial.month);

  void _mover(int meses) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + meses));
  }

  /// Los días del mes, precedidos por los huecos hasta el primer lunes.
  List<DateTime?> get _casillas {
    final primero = DateTime(_mes.year, _mes.month);
    final diasDelMes = DateTime(_mes.year, _mes.month + 1, 0).day;
    return [
      for (var i = 1; i < primero.weekday; i++) null, // weekday: lunes = 1
      for (var dia = 1; dia <= diasDelMes; dia++) DateTime(_mes.year, _mes.month, dia),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final hoy = soloElDia(DateTime.now());

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => _mover(-1),
              icon: const Icon(Icons.chevron_left),
              iconSize: Medida.icono,
              tooltip: 'Mes anterior',
            ),
            Expanded(
              child: Text(
                formatearMes(_mes),
                textAlign: TextAlign.center,
                style: tema.textTheme.titleLarge,
              ),
            ),
            IconButton(
              onPressed: () => _mover(1),
              icon: const Icon(Icons.chevron_right),
              iconSize: Medida.icono,
              tooltip: 'Mes siguiente',
            ),
          ],
        ),
        const SizedBox(height: Espacio.pequeno),
        Row(
          children: [
            for (final letra in ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Text(
                  letra,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.labelLarge?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Espacio.minimo),
        // Siete columnas, cuadradas: la cuadrícula del papel, en grande
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final dia in _casillas)
              if (dia == null)
                const SizedBox.shrink()
              else
                _Casilla(
                  // Clave estable: la usan los tests para tocar un día
                  key: ValueKey('dia-${dia.toIso8601String().substring(0, 10)}'),
                  dia: dia,
                  apuntes: widget.apuntes[dia] ?? 0,
                  elegido: widget.elegido != null && soloElDia(widget.elegido!) == dia,
                  esHoy: dia == hoy,
                  // Fechando una nota vale cualquier día; en el cuaderno solo
                  // los que tienen algo que ver
                  onElegir: widget.todosLosDias || widget.apuntes.containsKey(dia)
                      ? () => widget.onElegir(dia)
                      : null,
                ),
          ],
        ),
      ],
    );
  }
}

class _Casilla extends StatelessWidget {
  final DateTime dia;
  final int apuntes;
  final bool elegido;
  final bool esHoy;
  final VoidCallback? onElegir;

  const _Casilla({
    super.key,
    required this.dia,
    required this.apuntes,
    required this.elegido,
    required this.esHoy,
    this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final cuaderno = EstiloCuaderno.of(context);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        selected: elegido,
        button: onElegir != null,
        label: '${formatearDiaCorto(dia)}'
            '${apuntes > 0 ? ', $apuntes ${apuntes == 1 ? 'apunte' : 'apuntes'}' : ''}',
        child: Material(
          color: elegido
              ? colores.primary
              : apuntes > 0
                  ? cuaderno.fosforito
                  : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radioCuaderno,
            side: BorderSide(
              color: esHoy ? colores.primary : colores.outlineVariant,
              width: esHoy ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            onTap: onElegir,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${dia.day}',
                    style: tema.textTheme.bodyLarge?.copyWith(
                      color: elegido
                          ? colores.onPrimary
                          : onElegir == null
                              ? colores.outline // apagado: ese día no hay nada
                              : colores.onSurface,
                      fontWeight: apuntes > 0 ? FontWeight.bold : null,
                    ),
                  ),
                  if (apuntes > 0)
                    Text(
                      '$apuntes',
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: elegido ? colores.onPrimary : colores.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
