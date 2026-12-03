// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/pantallas/cuaderno.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// Página del cuaderno de una ejecución terminada: solo lectura.
class PantallaDetalleEjecucion extends StatelessWidget {
  final EntradaCuaderno entrada;

  const PantallaDetalleEjecucion({super.key, required this.entrada});

  /// El primer paso de cálculo del protocolo, si lo hay.
  PasoCalculo? get _pasoCalculo {
    for (final paso in entrada.protocolo.pasos) {
      if (paso is PasoCalculo) return paso;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ejecucion = entrada.ejecucion;
    final protocolo = entrada.protocolo;
    final fin = ejecucion.fin;
    final paso = _pasoCalculo;
    final valores = ejecucion.valoresIntroducidos.entries
        .where((valor) => valor.value.trim().isNotEmpty)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(protocolo.nombreCompleto),
      ),
      body: Papel(child: ListView(
        padding: const EdgeInsets.all(Espacio.grande),
        children: [
          Text('Inicio: ${formatearFechaHora(ejecucion.inicio)}'),
          if (fin != null) Text('Fin: ${formatearFechaHora(fin)}'),
          Text('Estado: ${ejecucion.estado.etiqueta}'),

          // ---------- Muestras: se recalcula lo que se pipeteó ----------
          if (paso != null && ejecucion.muestras.isNotEmpty) ...[
            const SizedBox(height: Espacio.grande),
            Text('Muestras', style: tema.textTheme.titleLarge),
            const SizedBox(height: Espacio.pequeno),
            for (final resultado in paso.calcular(ejecucion.muestras).muestras)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Espacio.minimo),
                child: Text(_describirMuestra(resultado, paso)),
              ),
          ],

          // ---------- Datos de la ejecución ----------
          if (valores.isNotEmpty) ...[
            const SizedBox(height: Espacio.grande),
            Text('Datos', style: tema.textTheme.titleLarge),
            const SizedBox(height: Espacio.pequeno),
            for (final valor in valores) Text('${valor.key}: ${valor.value}'),
          ],

          // ---------- Pasos completados ----------
          const SizedBox(height: Espacio.grande),
          Text('Pasos completados', style: tema.textTheme.titleLarge),
          const SizedBox(height: Espacio.pequeno),
          for (final registro in ejecucion.registros)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Espacio.minimo),
              child: Text(
                '${formatearFechaHora(registro.completadoEn)} · '
                '${registro.indicePaso < protocolo.numeroPasos ? protocolo.pasos[registro.indicePaso].titulo : 'Paso ${registro.indicePaso + 1}'}'
                '${registro.nota != null ? '\n   Nota: ${registro.nota}' : ''}'
              ),
            ),
        ],
      )),
    );
  }

  String _describirMuestra(ResultadoMuestra resultado, PasoCalculo paso) {
    final muestra = resultado.muestra;
    final concentracion = muestra.concentracion;
    final cabecera = concentracion == null
        ? '${muestra.codigo} (${muestra.tipo})'
        : '${muestra.codigo} (${muestra.tipo}, ${formatearNumero(concentracion)} ng/µL)';
    final dna = resultado.volumenDna.toStringAsFixed(2);
    final agua = resultado.volumenAgua.toStringAsFixed(2);
    final factor = resultado.factorDilucion;

    return switch (resultado.estado) {
      EstadoMuestra.correcta => '$cabecera: $dna µL de DNA + $agua µL de agua',
      EstadoMuestra.diluir => factor == null
          ? '$cabecera: demasiado concentrada'
          : '$cabecera: diluida 1:$factor; $dna µL de DNA + $agua µL de agua',
      EstadoMuestra.huecoCompleto =>
        '$cabecera: hueco completo, ${formatearNumero(resultado.ngReales ?? 0)} ng '
            'en vez de ${formatearNumero(paso.ngObjetivo ?? 0)} ng',
      EstadoMuestra.sinConcentracion => '$cabecera: sin concentración',
    };
  }
}
