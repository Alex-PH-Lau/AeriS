// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/pantallas/editor/editor_paso.dart';
import 'package:aeris/pantallas/editor/editor_solucion.dart';
import 'package:aeris/pantallas/widgets/vista_recuento.dart';
import 'package:aeris/tema.dart';

/// Cámaras de recuento habituales, con el volumen de un cuadro.
/// La lista evita tener que recordar los 0,1 µL de la Neubauer.
const camaras = <String, double>{
  'Neubauer, cuadro grande (0,1 µL)': 0.1,
  'Neubauer, cuadro central (0,004 µL)': 0.004,
  'Fuchs-Rosenthal (0,64 µL)': 0.64,
};

class EditorRecuento extends StatefulWidget {
  final PasoRecuento paso;
  final ValueChanged<Paso> onCambio;

  const EditorRecuento({super.key, required this.paso, required this.onCambio});

  @override
  State<EditorRecuento> createState() => _EditorRecuentoState();
}

class _EditorRecuentoState extends State<EditorRecuento> {
  /// true = el volumen del cuadro se escribe a mano ("Otra cámara").
  ///
  /// Hace falta recordarlo: un volumen escrito a mano puede coincidir con el
  /// de una cámara de la lista, y sin esto el desplegable saltaría solo a ella
  /// y el campo desaparecería mientras se escribe.
  late bool _manual = !camaras.values.any((v) => (v - widget.paso.volumenCuadro).abs() < 1e-9);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final paso = widget.paso;
    final onCambio = widget.onCambio;
    // La entrada de la lista que coincide con el volumen guardado, si hay una
    final camara = _manual
        ? null
        : camaras.entries.where((e) => (e.value - paso.volumenCuadro).abs() < 1e-9).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoTitulo(titulo: paso.titulo, onCambio: (t) => onCambio(paso.copiar(titulo: t))),

        // ---------- La cámara ----------
        const SizedBox(height: Espacio.extra),
        Text('La cámara', style: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.medio),
        Text('Cámara', style: tema.textTheme.bodyMedium),
        DropdownButton<double?>(
          value: camara?.value,
          isExpanded: true,
          items: [
            for (final entrada in camaras.entries)
              DropdownMenuItem(value: entrada.value, child: Text(entrada.key)),
            const DropdownMenuItem(value: null, child: Text('Otra (escribir el volumen)')),
          ],
          onChanged: (v) {
            // "Otra" (v == null) no cambia el volumen: abre el campo para escribirlo
            setState(() => _manual = v == null);
            if (v != null) onCambio(paso.copiar(volumenCuadro: v));
          },
        ),
        // Si la cámara no está en la lista, el volumen se escribe a mano
        if (camara == null) ...[
          const SizedBox(height: Espacio.normal),
          CampoNumero(
            key: const ValueKey('volumenCuadro'),
            etiqueta: 'Volumen de un cuadro (µL)',
            ayuda: 'Lado × lado × profundidad de la cuadrícula',
            valor: paso.volumenCuadro,
            onCambio: (v) => onCambio(paso.copiar(volumenCuadro: v)),
          ),
        ],
        const SizedBox(height: Espacio.normal),
        CampoNumero(
          key: const ValueKey('cuadros'),
          etiqueta: 'Cuadros que se cuentan',
          ayuda: 'De los que se hace la media. Como mucho $maxCuadrosRecuento',
          valor: paso.cuadros.toDouble(),
          // Se guarda lo que se escriba, aunque no valga: si está fuera de
          // rango lo dice la vista previa. Descartarlo aquí sin avisar dejaba
          // el campo con un número y el paso con otro
          onCambio: (v) => onCambio(paso.copiar(cuadros: v.round())),
        ),
        const SizedBox(height: Espacio.normal),
        CampoVolumen(
          key: const ValueKey('volumenSuspension'),
          etiqueta: 'Volumen de la suspensión',
          ayuda: 'En lo que se resuspendió. Se puede cambiar al ejecutar',
          valor: paso.volumenSuspension,
          onCambio: (v) {
            if (v != null) onCambio(paso.copiar(volumenSuspension: v));
          },
        ),

        // ---------- El objetivo ----------
        const SizedBox(height: Espacio.extra),
        Text('Qué densidad hace falta', style: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.pequeno),
        Text(
          'Si lo dejas en blanco, el paso solo cuenta y apunta la densidad.',
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: Espacio.medio),
        _CampoDensidad(
          key: const ValueKey('densidad'),
          valor: paso.densidadObjetivo,
          onCambio: (v) =>
              onCambio(v == null ? paso.copiar(sinDensidad: true) : paso.copiar(densidadObjetivo: v)),
        ),
        if (paso.densidadObjetivo != null) ...[
          const SizedBox(height: Espacio.normal),
          TextFormField(
            key: const ValueKey('disolvente'),
            initialValue: paso.disolvente,
            decoration: const InputDecoration(
              labelText: 'Se diluye con',
              helperText: 'Lo que se añade para bajar la densidad: MMG, W5…',
            ),
            onChanged: (t) => onCambio(paso.copiar(disolvente: t)),
          ),
          const SizedBox(height: Espacio.normal),
          Text('Cómo se llega a esa densidad', style: tema.textTheme.bodyMedium),
          SegmentedButton<ModoAjuste>(
            segments: const [
              ButtonSegment(value: ModoAjuste.diluir, label: Text('Añadir')),
              ButtonSegment(value: ModoAjuste.resuspender, label: Text('Resuspender')),
            ],
            selected: {paso.ajuste},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onCambio(paso.copiar(ajuste: s.first)),
          ),
          const SizedBox(height: Espacio.minimo),
          Text(
            paso.ajuste == ModoAjuste.diluir
                ? 'Se añade ${paso.disolvente} a lo que ya hay. Vale si la '
                    'suspensión se queda en el mismo tampón.'
                : 'Se centrifuga y se resuspende en ${paso.disolvente}. Es lo que '
                    'hay que hacer al cambiar de tampón: añadir ${paso.disolvente} '
                    'sobre el anterior no deja los protoplastos en ${paso.disolvente}.',
            style: tema.textTheme.bodySmall,
          ),
          const SizedBox(height: Espacio.normal),
          CampoVolumen(
            key: const ValueKey('volumenAlicuota'),
            etiqueta: 'Volumen de cada alícuota (opcional)',
            ayuda: 'Una transfección, un pocillo… para saber cuántas salen',
            valor: paso.volumenAlicuota,
            opcional: true,
            onCambio: (v) =>
                onCambio(v == null ? paso.copiar(sinAlicuota: true) : paso.copiar(volumenAlicuota: v)),
          ),
        ],

        // ---------- Vista previa ----------
        const SizedBox(height: Espacio.extra),
        _VistaPrevia(paso: paso),

        // ---------- Herramientas ----------
        const SizedBox(height: Espacio.extra),
        SeccionHerramientas(
          temporizador: paso.temporizador,
          alerta: paso.alerta,
          repeticion: paso.repeticion,
          espera: paso.espera,
          onTemporizador: (t) =>
              onCambio(t == null ? paso.copiar(sinTemporizador: true) : paso.copiar(temporizador: t)),
          onAlerta: (a) => onCambio(a == null ? paso.copiar(sinAlerta: true) : paso.copiar(alerta: a)),
          onRepeticion: (r) =>
              onCambio(r == null ? paso.copiar(sinRepeticion: true) : paso.copiar(repeticion: r)),
          onEspera: (e) => onCambio(
            e == null ? paso.copiar(sinEspera: true) : paso.copiar(espera: e),
          ),
        ),
      ],
    );
  }
}

/// La densidad se escribe como en los protocolos: una mantisa y un exponente.
/// Teclear "250000" en un móvil es pedir un cero de más.
class _CampoDensidad extends StatefulWidget {
  final double? valor;
  final ValueChanged<double?> onCambio;

  const _CampoDensidad({super.key, required this.valor, required this.onCambio});

  @override
  State<_CampoDensidad> createState() => _CampoDensidadState();
}

class _CampoDensidadState extends State<_CampoDensidad> {
  late int _exponente = _exponenteDe(widget.valor);

  static int _exponenteDe(double? valor) {
    if (valor == null || valor <= 0) return 5; // lo más habitual con protoplastos
    final exponente = (valor.abs().toStringAsFixed(0).length - 1).clamp(3, 9);
    return exponente;
  }

  /// La mantisa que corresponde al exponente elegido: 250000 con 10⁵ → 2,5.
  double? get _mantisa {
    final valor = widget.valor;
    if (valor == null) return null;
    final mantisa = valor / _potencia(_exponente);
    return (mantisa * 1000).round() / 1000;
  }

  static double _potencia(int exponente) {
    var resultado = 1.0;
    for (var i = 0; i < exponente; i++) {
      resultado *= 10;
    }
    return resultado;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: TextFormField(
            key: ValueKey('densidad-$_exponente'),
            initialValue: _mantisa == null ? '' : formatearNumero(_mantisa!),
            decoration: const InputDecoration(
              labelText: 'Densidad objetivo',
              helperText: 'células/mL',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (texto) =>
                texto == null || texto.trim().isEmpty || leerNumero(texto) != null ? null : 'Escribe un número',
            onChanged: (texto) {
              if (texto.trim().isEmpty) return widget.onCambio(null);
              final numero = leerNumero(texto);
              if (numero != null) widget.onCambio(numero * _potencia(_exponente));
            },
          ),
        ),
        const SizedBox(width: Espacio.pequeno),
        Padding(
          padding: const EdgeInsets.only(top: Espacio.normal),
          child: Text('× 10', style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(width: Espacio.pequeno),
        Padding(
          padding: const EdgeInsets.only(top: Espacio.pequeno),
          child: DropdownButton<int>(
            value: _exponente,
            items: [
              for (var e = 3; e <= 9; e++) DropdownMenuItem(value: e, child: Text('$e')),
            ],
            onChanged: (e) {
              if (e == null) return;
              final mantisa = _mantisa;
              setState(() => _exponente = e);
              // Se mantiene la mantisa: cambiar el exponente cambia el valor
              if (mantisa != null) widget.onCambio(mantisa * _potencia(e));
            },
          ),
        ),
      ],
    );
  }
}

class _VistaPrevia extends StatelessWidget {
  final PasoRecuento paso;
  const _VistaPrevia({required this.paso});

  /// Un recuento de ejemplo, para que la vista previa muestre números.
  /// 20 células por cuadro sin diluir: un valor cualquiera, pero realista.
  Map<String, String> get _ejemplo => {
        for (var i = 0; i < paso.cuadros; i++) paso.claveCuadro(i): '20',
      };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final problemas = paso.problemas();

    return Card(
      color: tema.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(Espacio.normal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.preview, size: Medida.icono),
                const SizedBox(width: Espacio.pequeno),
                Expanded(
                  child: Text(
                    'Vista previa (20 por cuadro de ejemplo)',
                    style: tema.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Espacio.pequeno),
            if (problemas.isNotEmpty) ...[
              Text('Para calcular, falta:', style: tema.textTheme.titleMedium),
              for (final problema in problemas)
                Padding(
                  padding: const EdgeInsets.only(top: Espacio.minimo),
                  child: Text('• $problema', style: TextStyle(color: tema.colorScheme.error)),
                ),
            ] else
              VistaRecuento(paso: paso, valores: _ejemplo),
          ],
        ),
      ),
    );
  }
}
