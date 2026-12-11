// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/pantallas/editor/editor_calculo.dart';
import 'package:aeris/pantallas/editor/editor_recuento.dart';
import 'package:aeris/pantallas/editor/editor_solucion.dart';
import 'package:aeris/pantallas/editor/editor_texto.dart';
import 'package:aeris/tema.dart';


/// Formulario de un paso. No sabe si está en la mitad derecha de una tablet
/// o en una pantalla de móvil: eso lo decide quien lo contiene.
class EditorPaso extends StatelessWidget {
  final Paso paso;
  final ValueChanged<Paso> onCambio;

  const EditorPaso({super.key, required this.paso, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    return switch (paso) {
      PasoInstrucciones p => _EditorInstrucciones(paso: p, onCambio: onCambio),
      PasoCalculo p => EditorCalculo(paso: p, onCambio: onCambio),
      PasoSolucion p => EditorSolucion(paso: p, onCambio: onCambio),
      PasoRecuento p => EditorRecuento(paso: p, onCambio: onCambio),
    };
  }
}

class _EditorInstrucciones extends StatelessWidget {
  final PasoInstrucciones paso;
  final ValueChanged<Paso> onCambio;

  const _EditorInstrucciones({required this.paso, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampoTitulo(titulo: paso.titulo, onCambio: (t) => onCambio(paso.copiar(titulo: t))),
        const SizedBox(height: Espacio.normal),
        EditorTextoFormato(
          texto: paso.texto,
          onCambio: (texto) => onCambio(paso.copiar(texto: texto)),
        ),
        const SizedBox(height: Espacio.extra),
        EditorCasillas(
          casillas: paso.casillas,
          onCambio: (casillas) => onCambio(paso.copiar(casillas: casillas)),
        ),
        const SizedBox(height: Espacio.extra),
        SeccionHerramientas(
          temporizador: paso.temporizador,
          alerta: paso.alerta,
          repeticion: paso.repeticion,
          espera: paso.espera,
          onTemporizador: (t) => onCambio(
            t == null ? paso.copiar(sinTemporizador: true) : paso.copiar(temporizador: t),
          ),
          onAlerta: (a) => onCambio(
            a == null ? paso.copiar(sinAlerta: true) : paso.copiar(alerta: a),
          ),
          onRepeticion: (r) => onCambio(
            r == null ? paso.copiar(sinRepeticion: true) : paso.copiar(repeticion: r),
          ),
          onEspera: (e) => onCambio(
            e == null ? paso.copiar(sinEspera: true) : paso.copiar(espera: e),
          ),
        ),
      ],
    );
  }
}

/// Campo del título, igual en todos los tipos de paso.
class CampoTitulo extends StatelessWidget {
  final String titulo;
  final ValueChanged<String> onCambio;

  const CampoTitulo({super.key, required this.titulo, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: titulo,
      decoration: const InputDecoration(
        labelText: 'Título del paso',
      ),
      onChanged: onCambio,
    );
  }
}

/// Temporizador y alerta: las herramientas que puede llevar cualquier paso.
/// Avisa con null cuando se quita una herramienta.
class SeccionHerramientas extends StatelessWidget {
  final Temporizador? temporizador;
  final Alerta? alerta;
  final Repeticion? repeticion;
  final Espera? espera;
  final ValueChanged<Temporizador?> onTemporizador;
  final ValueChanged<Alerta?> onAlerta;
  final ValueChanged<Repeticion?> onRepeticion;
  final ValueChanged<Espera?> onEspera;

  const SeccionHerramientas({
    super.key,
    required this.temporizador,
    required this.alerta,
    required this.repeticion,
    required this.espera,
    required this.onTemporizador,
    required this.onAlerta,
    required this.onRepeticion,
    required this.onEspera,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final temporizador = this.temporizador;
    final alerta = this.alerta;
    final repeticion = this.repeticion;
    final espera = this.espera;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Herramientas del paso', style: tema.textTheme.titleLarge),
        const SizedBox(height: Espacio.pequeno),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.timer, size: Medida.icono),
          title: const Text('Temporizador'),
          subtitle: const Text('Minutos u horas, con la app delante'),
          value: temporizador != null,
          // Son excluyentes: encender uno apaga el otro
          onChanged: espera != null
              ? null
              : (activar) => onTemporizador(
                    activar ? const Temporizador(Duration(minutes: 5)) : null,
                  ),
        ),
        if (temporizador != null)
          _CamposDuracion(
            duracion: temporizador.duracion,
            onCambio: (duracion) => onTemporizador(Temporizador(duracion)),
          ),
        const SizedBox(height: Espacio.pequeno),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.event_available, size: Medida.icono),
          title: const Text('Espera de días'),
          subtitle: const Text('Aparca el protocolo y te avisa el día que toca volver'),
          value: espera != null,
          onChanged: temporizador != null
              ? null
              : (activar) => onEspera(activar ? const Espera(Duration(days: 14)) : null),
        ),
        if (espera != null) _CamposEspera(espera: espera, onCambio: onEspera),
        const SizedBox(height: Espacio.pequeno),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(Icons.warning_amber_rounded, size: Medida.icono, color: tema.colorScheme.error),
          title: const Text('Alerta'),
          subtitle: const Text('Ventana que no deja seguir sin pulsar "Entendido"'),
          value: alerta != null,
          onChanged: (activar) => onAlerta(activar ? const Alerta('') : null),
        ),
        if (alerta != null)
          TextFormField(
            initialValue: alerta.mensaje,
            decoration: const InputDecoration(
              labelText: 'Mensaje de la alerta',
              hintText: 'Por ejemplo: mantén la enzima en hielo',
            ),
            maxLines: null,
            onChanged: (texto) => onAlerta(Alerta(texto)),
          ),
        const SizedBox(height: Espacio.pequeno),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.repeat, size: Medida.icono),
          title: const Text('Repetir el paso'),
          subtitle: const Text(
            'Por ejemplo, "lavar tres veces": cada vez se marca al ejecutar. '
            'Con una espera, son varias vueltas: los subcultivos cada 14 días',
          ),
          value: repeticion != null,
          onChanged: (activar) => onRepeticion(activar ? const Repeticion(3, nombre: 'Lavado') : null),
        ),
        if (repeticion != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  initialValue: repeticion.nombre,
                  decoration: const InputDecoration(labelText: 'Cada vez se llama', hintText: 'Lavado'),
                  onChanged: (texto) => onRepeticion(Repeticion(repeticion.veces, nombre: texto)),
                ),
              ),
              const SizedBox(width: Espacio.normal),
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: '${repeticion.veces}',
                  decoration: const InputDecoration(labelText: 'Veces'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (texto) {
                    final veces = leerEntero(texto);
                    if (veces != null) onRepeticion(Repeticion(veces, nombre: repeticion.nombre));
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Minutos y segundos de un temporizador.
class _CamposDuracion extends StatelessWidget {
  final Duration duracion;
  final ValueChanged<Duration> onCambio;

  const _CamposDuracion({required this.duracion, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final minutos = duracion.inMinutes;
    final segundos = duracion.inSeconds % 60;

    Widget campo(String etiqueta, int valor, ValueChanged<int> alCambiar) {
      return TextFormField(
        initialValue: '$valor',
        decoration: InputDecoration(labelText: etiqueta),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (texto) => alCambiar(leerEntero(texto) ?? 0),
      );
    }

    return Padding(
      // Sangría para alinearse con el texto del interruptor, no con su icono
      padding: const EdgeInsets.only(left: Medida.botonIcono, bottom: Espacio.pequeno),
      child: Row(
        children: [
          Expanded(
            child: campo('Minutos', minutos, (m) {
              onCambio(Duration(minutes: m, seconds: segundos));
            }),
          ),
          const SizedBox(width: Espacio.normal),
          Expanded(
            child: campo('Segundos', segundos, (s) {
              onCambio(Duration(minutes: minutos, seconds: s));
            }),
          ),
        ],
      ),
    );
  }
}

/// Campo para un número con decimales (acepta coma o punto).
/// Solo avisa cuando el texto es un número válido; si no, lo marca en rojo.
class CampoNumero extends StatelessWidget {
  final String etiqueta;
  final double? valor;
  final ValueChanged<double> onCambio;
  final String? ayuda;

  const CampoNumero({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.onCambio,
    this.ayuda,
  });

  @override
  Widget build(BuildContext context) {
    final valor = this.valor;
    return TextFormField(
      initialValue: valor == null ? '' : formatearNumero(valor),
      decoration: InputDecoration(
        labelText: etiqueta,
        helperText: ayuda,
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (texto) => leerNumero(texto) == null ? 'Escribe un número' : null,
      onChanged: (texto) {
        final numero = leerNumero(texto);
        if (numero != null) onCambio(numero);
      },
    );
  }
}


/// La lista de cosas que se van tachando al ejecutar el paso: los reactivos
/// que hay que sacar, el material a esterilizar, los controles a montar.
///
/// Con estado propio porque cada línea es un campo de texto: hace falta una
/// clave estable para que al quitar una no se le cambie el texto a las demás.
class EditorCasillas extends StatefulWidget {
  final List<String> casillas;
  final ValueChanged<List<String>> onCambio;

  const EditorCasillas({super.key, required this.casillas, required this.onCambio});

  @override
  State<EditorCasillas> createState() => _EditorCasillasState();
}

class _EditorCasillasState extends State<EditorCasillas> {
  int _contador = 0;
  late final List<_Casilla> _casillas = [
    for (final texto in widget.casillas) _Casilla(_contador++, texto),
  ];

  void _cambiar(VoidCallback cambio) {
    setState(cambio);
    widget.onCambio([for (final casilla in _casillas) casilla.texto]);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Lista para tachar (opcional)', style: tema.textTheme.titleLarge),
        Text(
          'Al ejecutar el paso aparece con casillas, y AeriS avisa si pasas al '
          'siguiente con algo sin marcar.',
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: Espacio.medio),
        for (var i = 0; i < _casillas.length; i++)
          Padding(
            key: ValueKey(_casillas[i].clave),
            padding: const EdgeInsets.only(bottom: Espacio.pequeno),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _casillas[i].texto,
                    decoration: InputDecoration(labelText: 'Casilla ${i + 1}'),
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (texto) => _cambiar(() => _casillas[i].texto = texto),
                  ),
                ),
                IconButton(
                  onPressed: () => _cambiar(() => _casillas.removeAt(i)),
                  icon: const Icon(Icons.delete_outline),
                  iconSize: Medida.icono,
                  tooltip: 'Quitar la casilla ${i + 1}',
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _cambiar(() => _casillas.add(_Casilla(_contador++, ''))),
            icon: const Icon(Icons.add),
            label: const Text('Añadir casilla'),
          ),
        ),
      ],
    );
  }
}

class _Casilla {
  final int clave;
  String texto;
  _Casilla(this.clave, this.texto);
}


/// Los días (o las horas) que dura una espera.
class _CamposEspera extends StatelessWidget {
  final Espera espera;
  final ValueChanged<Espera?> onCambio;

  const _CamposEspera({required this.espera, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    final enHoras = espera.duracion.inHours < 24;
    final cantidad = enHoras ? espera.duracion.inHours : espera.duracion.inDays;

    void emitir(int valor, bool horas) {
      if (valor <= 0) return;
      onCambio(Espera(horas ? Duration(hours: valor) : Duration(days: valor)));
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: TextFormField(
            key: ValueKey('espera-${enHoras ? 'h' : 'd'}'),
            initialValue: '$cantidad',
            decoration: const InputDecoration(labelText: 'Cuánto'),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (texto) {
              final valor = leerEntero(texto);
              if (valor != null) emitir(valor, enHoras);
            },
          ),
        ),
        const SizedBox(width: Espacio.normal),
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.only(top: Espacio.pequeno),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Días')),
                ButtonSegment(value: true, label: Text('Horas')),
              ],
              selected: {enHoras},
              showSelectedIcon: false,
              onSelectionChanged: (s) => emitir(cantidad, s.first),
            ),
          ),
        ),
      ],
    );
  }
}
