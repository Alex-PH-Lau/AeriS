// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// El recuento en la cámara: los cuadros que se cuentan y, debajo, la densidad
/// que sale y cuánto hay que diluir para llegar a la que pide el protocolo.
class VistaRecuento extends StatelessWidget {
  final PasoRecuento paso;

  /// Lo introducido hasta ahora, con las claves del paso.
  final Map<String, String> valores;

  /// null = vista previa del editor: se ve la forma, pero no se puede escribir.
  final void Function(String clave, String valor)? onCambioValor;

  const VistaRecuento({
    super.key,
    required this.paso,
    required this.valores,
    this.onCambioValor,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final onCambio = onCambioValor;

    // Un paso mal configurado (un archivo importado a mano, por ejemplo) no se
    // pinta: con 200 cuadros serían 200 casillas que no llevan a ninguna parte
    final problemas = paso.problemas();
    if (problemas.isNotEmpty) {
      return RecuadroAviso(
        child: Text(
          '${problemas.first} Revisa el paso en el editor.',
          style: tema.textTheme.bodyLarge,
        ),
      );
    }

    final resultado = recuentoIntroducido(paso, valores);

    Widget campo(String clave, String etiqueta, {String? pista}) => TextFormField(
          key: ValueKey('recuento-$clave'),
          initialValue: valores[clave],
          enabled: onCambio != null,
          decoration: InputDecoration(labelText: etiqueta, hintText: pista),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: onCambio == null ? null : (texto) => onCambio(clave, texto),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSubrayado('En la cámara', estilo: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.pequeno),
        Text(
          // formatearVolumen redondea a 2 decimales y el cuadro central de la
          // Neubauer son 0,004 µL: aquí hace falta el número tal cual
          'Cuenta ${paso.cuadros} ${paso.cuadros == 1 ? 'cuadro' : 'cuadros'} de '
          '${formatearNumero(paso.volumenCuadro)} µL y apunta cada uno.',
          style: tema.textTheme.bodyLarge,
        ),
        const SizedBox(height: Espacio.normal),

        // Los cuadros, en una rejilla: en la tablet caben varios por fila
        LayoutBuilder(
          builder: (context, restricciones) {
            final porFila = (restricciones.maxWidth / 180).floor().clamp(1, paso.cuadros);
            final ancho = restricciones.maxWidth / porFila - Espacio.pequeno;
            return Wrap(
              spacing: Espacio.pequeno,
              runSpacing: Espacio.pequeno,
              children: [
                for (var i = 0; i < paso.cuadros; i++)
                  SizedBox(
                    width: ancho,
                    child: campo(paso.claveCuadro(i), 'Cuadro ${i + 1}'),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: Espacio.normal),
        campo(paso.claveDilucion, 'Dilución del recuento', pista: '1 (sin diluir)'),
        const SizedBox(height: Espacio.normal),
        campo(
          paso.claveVolumen,
          'Volumen de la suspensión (µL)',
          pista: formatearVolumen(paso.volumenSuspension),
        ),

        if (resultado == null) ...[
          const SizedBox(height: Espacio.grande),
          Text(
            'En cuanto apuntes un cuadro aparece la densidad.',
            style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ] else
          _Resultado(paso: paso, resultado: resultado),
      ],
    );
  }
}

class _Resultado extends StatelessWidget {
  final PasoRecuento paso;
  final ResultadoRecuento resultado;

  const _Resultado({required this.paso, required this.resultado});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final volumenFinal = resultado.volumenFinal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Espacio.grande),
        TituloSubrayado('La suspensión', estilo: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.normal),

        _Dato('Media por cuadro', _redondearMedia(resultado.media)),
        _Dato('Densidad', '${formatearCelulas(resultado.porMl)} /mL', destacado: true),
        _Dato('En total', '${formatearCelulas(resultado.total)} protoplastos'),

        if (volumenFinal != null) ...[
          const SizedBox(height: Espacio.grande),
          TituloSubrayado(
            'Para ${formatearCelulas(paso.densidadObjetivo!)} /mL',
            estilo: tema.textTheme.titleLarge,
          ),
          const SizedBox(height: Espacio.normal),
          if (paso.ajuste == ModoAjuste.resuspender)
            // Se cambia de tampón: añadir el nuevo sobre el viejo no deja a
            // los protoplastos en el nuevo, así que siempre se resuspende
            _Dato(
              'Resuspende en ${paso.disolvente}',
              formatearVolumen(volumenFinal),
              destacado: true,
            )
          else if (resultado.hayQueConcentrar)
            // Más concentrada de lo que hace falta sería raro, pero pasa si se
            // resuspendió en poco: decir "añade -3 mL" no ayudaría a nadie
            RecuadroAviso(
              child: Text(
                'La suspensión está más diluida que el objetivo. Centrifuga y '
                'resuspende en ${formatearVolumen(volumenFinal)} de ${paso.disolvente}.',
                style: tema.textTheme.bodyLarge,
              ),
            )
          else ...[
            _Dato(
              'Añade ${paso.disolvente}',
              formatearVolumen(resultado.volumenAnadir!),
              destacado: true,
            ),
            _Dato('Volumen final', formatearVolumen(volumenFinal)),
          ],
          if (resultado.alicuotas case final alicuotas?) ...[
            const SizedBox(height: Espacio.normal),
            Text(
              alicuotas == 0
                  ? 'No llega ni para una alícuota de ${formatearVolumen(paso.volumenAlicuota!)}.'
                  : 'Salen $alicuotas alícuotas de ${formatearVolumen(paso.volumenAlicuota!)}, '
                      'con ${formatearCelulas(resultado.celulasPorAlicuota!)} protoplastos cada una.',
              style: tema.textTheme.bodyLarge,
            ),
          ],
        ],
      ],
    );
  }

  /// La media de un recuento no da para decimales: 23,25 células por cuadro
  /// es 23,2. Más precisión sería fingida.
  static String _redondearMedia(double media) {
    final texto = media.toStringAsFixed(1);
    return texto.endsWith('.0') ? texto.substring(0, texto.length - 2) : texto;
  }
}

/// Una línea de "etiqueta ———— valor", como las anotaciones del cuaderno.
class _Dato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool destacado;

  const _Dato(this.etiqueta, this.valor, {this.destacado = false});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final estilo = tema.textTheme.titleMedium;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espacio.pequeno),
      child: Row(
        children: [
          Expanded(child: Text(etiqueta, style: estilo)),
          const SizedBox(width: Espacio.medio),
          if (destacado) Fosforito(valor, estilo: estilo) else Text(valor, style: estilo),
        ],
      ),
    );
  }
}
