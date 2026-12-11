// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/editor/editor_paso.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/tema.dart';

/// Muestras con las que se calcula la vista previa de un paso "por muestra".
const muestrasEjemplo = 4;

/// Una fila con clave estable (como en el editor del mastermix, lección 14).
class _Fila<T> {
  final int clave;
  T valor;
  _Fila(this.clave, this.valor);
}

class EditorSolucion extends StatefulWidget {
  final PasoSolucion paso;
  final ValueChanged<Paso> onCambio;

  const EditorSolucion({super.key, required this.paso, required this.onCambio});

  @override
  State<EditorSolucion> createState() => _EditorSolucionState();
}

class _EditorSolucionState extends State<EditorSolucion> {
  int _contador = 0;
  late final List<_Fila<Componente>> componentes = [
    for (final componente in widget.paso.componentes) _Fila(_contador++, componente),
  ];

  void _emitir([PasoSolucion? base]) {
    widget.onCambio((base ?? widget.paso).copiar(
      componentes: [for (final fila in componentes) fila.valor],
    ));
  }

  void _cambiarLista(VoidCallback cambio) {
    setState(cambio);
    _emitir();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final paso = widget.paso;
    final porCantidad = paso.modo == ModoVolumen.porCantidad;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoTitulo(titulo: paso.titulo, onCambio: (t) => _emitir(paso.copiar(titulo: t))),

        // ---------- Cuánto se prepara ----------
        const SizedBox(height: Espacio.extra),
        Text('Cuánto se prepara', style: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.medio),
        // Tres opciones ya no caben con iconos en un móvil: solo texto
        SegmentedButton<ModoVolumen>(
          segments: const [
            ButtonSegment(value: ModoVolumen.fijo, label: Text('Fijo')),
            ButtonSegment(value: ModoVolumen.porMuestra, label: Text('Por muestra')),
            ButtonSegment(value: ModoVolumen.porCantidad, label: Text('Por cantidad')),
          ],
          selected: {paso.modo},
          showSelectedIcon: false,
          onSelectionChanged: (s) => _emitir(paso.copiar(modo: s.first)),
        ),
        const SizedBox(height: Espacio.normal),
        if (porCantidad) ...[
          TextFormField(
            key: const ValueKey('unidadCantidad'),
            initialValue: paso.unidadCantidad,
            decoration: const InputDecoration(
              labelText: 'Cantidad de qué',
              helperText: 'La unidad de lo que se mide: g de tejido, 10⁶ células…',
            ),
            onChanged: (t) => _emitir(paso.copiar(unidadCantidad: t)),
          ),
          const SizedBox(height: Espacio.normal),
        ],
        CampoVolumen(
          // Otra clave al cambiar de modo: el campo se reconstruye con su texto
          key: ValueKey('volumen-${paso.modo.name}'),
          etiqueta: switch (paso.modo) {
            ModoVolumen.fijo => 'Volumen total',
            ModoVolumen.porMuestra => 'Volumen por muestra',
            ModoVolumen.porCantidad => 'Volumen por ${paso.unidadCantidad}',
          },
          valor: paso.volumen,
          onCambio: (v) {
            if (v != null) _emitir(paso.copiar(volumen: v));
          },
        ),
        if (paso.modo != ModoVolumen.fijo) ...[
          const SizedBox(height: Espacio.normal),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CampoNumero(
                  key: const ValueKey('margen'),
                  etiqueta: 'Margen (%)',
                  ayuda: 'Extra por pérdidas al pipetear',
                  valor: ((paso.margen - 1) * 100 * 1000).round() / 1000,
                  onCambio: (v) => _emitir(paso.copiar(margen: 1 + v / 100)),
                ),
              ),
              const SizedBox(width: Espacio.normal),
              Expanded(
                child: CampoVolumen(
                  key: const ValueKey('minimo'),
                  etiqueta: 'Mínimo (opcional)',
                  ayuda: 'Nunca se prepara menos que esto',
                  valor: paso.minimo,
                  opcional: true,
                  onCambio: (v) => _emitir(v == null ? paso.copiar(sinMinimo: true) : paso.copiar(minimo: v)),
                ),
              ),
            ],
          ),
        ],

        // ---------- Componentes ----------
        const SizedBox(height: Espacio.extra),
        Text('Componentes', style: tema.textTheme.titleLarge),
        Text(
          'Los que se pipetean llevan la concentración del stock y la que se '
          'quiere. Los que se pesan (enzimas, sacarosa, agar) solo la final.',
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: Espacio.medio),
        for (var i = 0; i < componentes.length; i++)
          _FilaComponente(
            key: ValueKey(componentes[i].clave),
            componente: componentes[i].valor,
            onCambio: (c) => _cambiarLista(() => componentes[i].valor = c),
            onQuitar: () => _cambiarLista(() => componentes.removeAt(i)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _cambiarLista(() {
              // Lo más habitual: stock molar → final milimolar
              componentes.add(_Fila(
                _contador++,
                const Componente(
                  nombre: '',
                  stock: Concentracion(0, UnidadConcentracion.molar),
                  final_: Concentracion(0, UnidadConcentracion.milimolar),
                ),
              ));
            }),
            icon: const Icon(Icons.add),
            label: const Text('Añadir componente'),
          ),
        ),
        const SizedBox(height: Espacio.grande),
        TextFormField(
          initialValue: paso.disolvente,
          decoration: const InputDecoration(
            labelText: 'Se completa con',
            helperText: 'Hasta el volumen total: ddH₂O, otro tampón, Laemmli…',
          ),
          onChanged: (t) => _emitir(paso.copiar(disolvente: t)),
        ),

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
              _emitir(t == null ? paso.copiar(sinTemporizador: true) : paso.copiar(temporizador: t)),
          onAlerta: (a) => _emitir(a == null ? paso.copiar(sinAlerta: true) : paso.copiar(alerta: a)),
          onRepeticion: (r) => _emitir(
            r == null ? paso.copiar(sinRepeticion: true) : paso.copiar(repeticion: r),
          ),
          onEspera: (e) => _emitir(
            e == null ? paso.copiar(sinEspera: true) : paso.copiar(espera: e),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

/// Un volumen con su unidad (µL o mL). Guarda siempre µL.
///
/// Es StatefulWidget porque recuerda la unidad elegida y el texto: al cambiar
/// de µL a mL se mantiene el número que escribiste ("15" sigue siendo "15",
/// ahora en mL) y se avisa del volumen nuevo.
class CampoVolumen extends StatefulWidget {
  final String etiqueta;
  final double? valor; // µL
  final ValueChanged<double?> onCambio; // null solo si [opcional] y está vacío
  final bool opcional;
  final String? ayuda;

  const CampoVolumen({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.onCambio,
    this.opcional = false,
    this.ayuda,
  });

  @override
  State<CampoVolumen> createState() => _CampoVolumenState();
}

class _CampoVolumenState extends State<CampoVolumen> {
  // A partir de 1 mL, se muestra en mL: nadie escribe "15000 µL"
  late bool _enMl = (widget.valor ?? 0) >= 1000;
  late final _texto = TextEditingController(
    text: widget.valor == null ? '' : formatearNumero(_enMl ? widget.valor! / 1000 : widget.valor!),
  );

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _emitir() {
    final numero = leerNumero(_texto.text);
    if (numero == null) {
      if (widget.opcional && _texto.text.trim().isEmpty) widget.onCambio(null);
      return;
    }
    widget.onCambio(_enMl ? numero * 1000 : numero);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            controller: _texto,
            decoration: InputDecoration(labelText: widget.etiqueta, helperText: widget.ayuda),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (texto) {
              if (widget.opcional && (texto ?? '').trim().isEmpty) return null;
              return leerNumero(texto) == null ? 'Escribe un número' : null;
            },
            onChanged: (_) => _emitir(),
          ),
        ),
        const SizedBox(width: Espacio.pequeno),
        Padding(
          padding: const EdgeInsets.only(top: Espacio.minimo),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('µL')),
              ButtonSegment(value: true, label: Text('mL')),
            ],
            selected: {_enMl},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() => _enMl = s.first);
              _emitir();
            },
          ),
        ),
      ],
    );
  }
}

/// Número + unidad de concentración.
class _CampoConcentracion extends StatelessWidget {
  final String etiqueta;
  final Concentracion concentracion;
  final ValueChanged<Concentracion> onCambio;

  /// Para los componentes que se pesan: solo las unidades que son masa.
  final bool soloPesables;

  const _CampoConcentracion({
    required this.etiqueta,
    required this.concentracion,
    required this.onCambio,
    this.soloPesables = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CampoNumero(
            etiqueta: etiqueta,
            valor: concentracion.valor == 0 ? null : concentracion.valor,
            onCambio: (v) => onCambio(Concentracion(v, concentracion.unidad)),
          ),
        ),
        const SizedBox(width: Espacio.pequeno),
        Padding(
          padding: const EdgeInsets.only(top: Espacio.pequeno),
          child: DropdownButton<UnidadConcentracion>(
            value: concentracion.unidad,
            items: [
              for (final unidad in UnidadConcentracion.values)
                if (!soloPesables || unidad.sePuedePesar)
                  DropdownMenuItem(value: unidad, child: Text(unidad.simbolo)),
            ],
            onChanged: (unidad) {
              if (unidad != null) onCambio(Concentracion(concentracion.valor, unidad));
            },
          ),
        ),
      ],
    );
  }
}

class _FilaComponente extends StatelessWidget {
  final Componente componente;
  final ValueChanged<Componente> onCambio;
  final VoidCallback onQuitar;

  const _FilaComponente({
    super.key,
    required this.componente,
    required this.onCambio,
    required this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    Componente con({
      String? nombre,
      Concentracion? stock,
      Concentracion? final_,
      bool sinStock = false,
      double? masaMolar,
      bool sinMasaMolar = false,
    }) =>
        Componente(
          nombre: nombre ?? componente.nombre,
          stock: sinStock ? null : (stock ?? componente.stock),
          final_: final_ ?? componente.final_,
          masaMolar: sinMasaMolar ? null : (masaMolar ?? componente.masaMolar),
        );

    final sePesa = componente.sePesa;

    /// Pipetear ↔ pesar. Al cambiar hay que arreglar las unidades: no se puede
    /// pesar en mM, ni pipetear desde un stock de otra familia que la final.
    void cambiarModo(bool pesar) {
      final unidadFinal = componente.final_.unidad;
      if (pesar) {
        onCambio(con(
          sinStock: true,
          final_: unidadFinal.sePuedePesar
              ? componente.final_
              : Concentracion(componente.final_.valor, UnidadConcentracion.gramosLitro),
        ));
      } else {
        // Un stock de la misma familia que la final, para que el cálculo
        // valga. La masa molar se va: para pipetear no sirve de nada
        onCambio(con(stock: Concentracion(0, unidadFinal), sinMasaMolar: true));
      }
    }

    final modo = SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: false, label: Text('Pipetear'), icon: Icon(Icons.colorize)),
        ButtonSegment(value: true, label: Text('Pesar'), icon: Icon(Icons.scale)),
      ],
      selected: {sePesa},
      showSelectedIcon: false,
      onSelectionChanged: (seleccion) => cambiarModo(seleccion.first),
    );

    final stock = _CampoConcentracion(
      etiqueta: 'Stock',
      concentracion: componente.stock ?? const Concentracion(0, UnidadConcentracion.molar),
      onCambio: (c) => onCambio(con(stock: c)),
    );
    final finalCampo = _CampoConcentracion(
      etiqueta: sePesa ? 'Concentración final' : 'Final',
      concentracion: componente.final_,
      // Al salir de la molaridad, la masa molar deja de usarse: se borra, que
      // un dato que no se usa acaba contradiciendo al resto
      onCambio: (c) => onCambio(con(final_: c, sinMasaMolar: !c.unidad.necesitaMasaMolar)),
      soloPesables: sePesa,
    );

    return Card(
      margin: const EdgeInsets.only(bottom: Espacio.medio),
      child: Padding(
        padding: const EdgeInsets.all(Espacio.medio),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: componente.nombre,
                    decoration: const InputDecoration(labelText: 'Componente', isDense: true),
                    onChanged: (t) => onCambio(con(nombre: t)),
                  ),
                ),
                IconButton(
                  tooltip: 'Quitar componente',
                  onPressed: onQuitar,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Align(alignment: Alignment.centerLeft, child: modo),
            const SizedBox(height: Espacio.pequeno),
            // Pesar: solo la concentración final, no hay stock del que partir
            if (sePesa) ...[
              finalCampo,
              // En molaridad no basta con la concentración: para pasar de mol
              // a gramos hace falta la masa molar del compuesto
              if (componente.final_.unidad.necesitaMasaMolar) ...[
                const SizedBox(height: Espacio.pequeno),
                _CampoMasaMolar(
                  componente: componente,
                  onCambio: (v) =>
                      onCambio(v == null ? con(sinMasaMolar: true) : con(masaMolar: v)),
                ),
              ],
            ]
            // En una pantalla estrecha, uno debajo de otro; si cabe, en una fila
            else
              LayoutBuilder(
                builder: (context, restricciones) => restricciones.maxWidth < 520
                    ? Column(children: [stock, const SizedBox(height: Espacio.pequeno), finalCampo])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: stock),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(Espacio.pequeno, Espacio.normal, Espacio.pequeno, 0),
                            child: Icon(Icons.arrow_forward),
                          ),
                          Expanded(child: finalCampo),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VistaPrevia extends StatelessWidget {
  final PasoSolucion paso;
  const _VistaPrevia({required this.paso});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final problemas = paso.problemas();
    final porMuestra = paso.modo == ModoVolumen.porMuestra;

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
                    switch (paso.modo) {
                      ModoVolumen.porMuestra => 'Vista previa ($muestrasEjemplo muestras de ejemplo)',
                      ModoVolumen.porCantidad => 'Vista previa (1 ${paso.unidadCantidad} de ejemplo)',
                      ModoVolumen.fijo => 'Vista previa',
                    },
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
              VistaSolucion(paso: paso, muestras: muestrasEjemplo),
          ],
        ),
      ),
    );
  }
}

/// La masa molar de un componente que se pesa en molaridad, con la cuenta
/// hecha debajo: así se ve de un vistazo si el número es el correcto.
class _CampoMasaMolar extends StatelessWidget {
  final Componente componente;
  final ValueChanged<double?> onCambio;

  const _CampoMasaMolar({required this.componente, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final porLitro = componente.gramosPorLitro;
    return TextFormField(
      key: ValueKey('masaMolar-${componente.nombre}'),
      initialValue: componente.masaMolar == null ? '' : formatearNumero(componente.masaMolar!),
      decoration: InputDecoration(
        labelText: 'Masa molar (g/mol)',
        helperText: porLitro == null
            ? 'Hace falta para pasar de ${componente.final_.unidad.simbolo} a gramos'
            : '${componente.final_} × ${formatearNumero(componente.masaMolar!)} g/mol '
                '= ${formatearNumero(porLitro)} g/L',
        helperMaxLines: 2,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (texto) =>
          texto == null || texto.trim().isEmpty || (leerNumero(texto) ?? 0) > 0 ? null : 'Escribe un número',
      onChanged: (texto) {
        if (texto.trim().isEmpty) return onCambio(null);
        final numero = leerNumero(texto);
        if (numero != null && numero > 0) onCambio(numero);
      },
    );
  }
}
