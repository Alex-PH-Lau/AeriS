// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/lista_para_marcar.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// La receta de una solución, ya calculada: qué volumen de cada componente.
class VistaSolucion extends StatelessWidget {
  final PasoSolucion paso;
  final int muestras;

  /// Si se da, y el paso es por muestra y no hay ninguna, se ofrece añadirlas.
  final VoidCallback? onAnadirMuestras;

  /// Componentes ya añadidos, y qué hacer al tocar uno (null = sin casillas).
  final Set<String> marcados;
  final ValueChanged<String>? onMarcar;

  /// Solo en modo por cantidad: lo medido al empezar el paso, con la clave del
  /// paso. Sin [onCambioValor] el campo se ve pero no se puede escribir.
  final Map<String, String> valores;
  final void Function(String clave, String valor)? onCambioValor;

  const VistaSolucion({
    super.key,
    required this.paso,
    required this.muestras,
    this.onAnadirMuestras,
    this.marcados = const {},
    this.onMarcar,
    this.valores = const {},
    this.onCambioValor,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final porMuestra = paso.modo == ModoVolumen.porMuestra;
    final porCantidad = paso.modo == ModoVolumen.porCantidad;
    final anadir = onAnadirMuestras;
    if (porMuestra && muestras < 1 && anadir != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Este tampón se prepara según el número de muestras, y todavía no hay ninguna.',
            style: tema.textTheme.bodyLarge,
          ),
          const SizedBox(height: Espacio.normal),
          FilledButton.icon(
            onPressed: anadir,
            icon: const Icon(Icons.groups),
            label: const Text('Añadir muestras'),
          ),
        ],
      );
    }
    // En la vista previa del editor no hay muestras reales: se calcula para una
    final n = muestras < 1 ? 1 : muestras;
    // Lo medido hoy. Sin nada escrito se calcula para 1, igual que con las
    // muestras: así se ve la forma de la receta antes de pesar el tejido
    final medido = leerNumero(valores[paso.claveCantidad]);
    final cantidad = medido == null || medido <= 0 ? null : medido;
    final resultado = paso.calcular(muestras: n, cantidad: cantidad ?? 1);
    final onCambio = onCambioValor;

    if (!resultado.esValido) {
      return RecuadroAviso(
        child: Text(
          'Las concentraciones no caben en el volumen: revisa el protocolo en el editor.',
          style: tema.textTheme.bodyLarge?.copyWith(color: colores.onErrorContainer),
        ),
      );
    }

    final margenYMinimo = '${paso.margen > 1 ? ' + ${((paso.margen - 1) * 100).round()} % de margen' : ''}'
        '${resultado.porMinimo ? ' → se aplica el mínimo' : ''}';
    final explicacion = switch (paso.modo) {
      ModoVolumen.fijo => 'Volumen fijo',
      ModoVolumen.porMuestra => '${formatearVolumen(paso.volumen)} por muestra × $n$margenYMinimo',
      ModoVolumen.porCantidad => '${formatearVolumen(paso.volumen)} por ${paso.unidadCantidad} × '
          '${cantidad == null ? '1' : formatearNumero(cantidad)} ${paso.unidadCantidad}$margenYMinimo',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Lo que se mide hoy, antes de la receta: es de donde sale todo
        if (porCantidad) ...[
          TextFormField(
            key: ValueKey('cantidad-${paso.claveCantidad}'),
            initialValue: valores[paso.claveCantidad],
            enabled: onCambio != null,
            decoration: InputDecoration(
              labelText: 'Cantidad (${paso.unidadCantidad})',
              helperText: 'Lo que has medido: de aquí salen todos los volúmenes',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: onCambio == null ? null : (texto) => onCambio(paso.claveCantidad, texto),
          ),
          const SizedBox(height: Espacio.normal),
          if (cantidad == null)
            Text(
              'Apunta la cantidad para tener la receta de hoy. '
              'Abajo, la de 1 ${paso.unidadCantidad}.',
              style: tema.textTheme.bodyMedium?.copyWith(color: colores.onSurfaceVariant),
            ),
          const SizedBox(height: Espacio.pequeno),
        ],
        // Lo primero que hay que saber, en fosforito
        Align(
          alignment: Alignment.centerLeft,
          child: Fosforito('Preparar ${formatearVolumen(resultado.volumenTotal)}',
              estilo: tema.textTheme.headlineSmall),
        ),
        const SizedBox(height: Espacio.minimo),
        Text(explicacion, style: tema.textTheme.bodyMedium),
        const SizedBox(height: Espacio.normal),
        ListaParaMarcar(
          marcados: marcados,
          onMarcar: onMarcar,
          filas: [
            for (var i = 0; i < paso.componentes.length; i++)
              if (resultado.masas[i] case final masa?)
                // Se pesa: gramos en la balanza, no µL en la pipeta
                FilaReceta(
                  clave: paso.componentes[i].nombre,
                  nombre: paso.componentes[i].nombre,
                  detalle: 'pesar · ${paso.componentes[i].final_}',
                  volumen: formatearMasa(masa),
                  icono: Icons.scale,
                )
              else
                FilaReceta(
                  clave: paso.componentes[i].nombre,
                  nombre: paso.componentes[i].nombre,
                  detalle: '${paso.componentes[i].stock} → ${paso.componentes[i].final_}',
                  volumen: formatearVolumen(resultado.volumenes[i]),
                ),
            // El disolvente, el último: se enrasa cuando ya está todo lo demás
            if (resultado.volumenDisolvente > 1e-9)
              FilaReceta(
                clave: paso.disolvente,
                nombre: paso.disolvente,
                volumen: 'hasta ${formatearVolumen(resultado.volumenTotal)}',
              ),
          ],
        ),
        const SizedBox(height: Espacio.pequeno),
        Text(
          '(${paso.disolvente}: ${formatearVolumen(resultado.volumenDisolvente)})',
          textAlign: TextAlign.right,
          style: tema.textTheme.bodySmall,
        ),
      ],
    );
  }
}
