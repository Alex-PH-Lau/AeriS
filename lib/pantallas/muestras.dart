// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// ¿Algún paso del protocolo depende de las muestras del día?
bool necesitaMuestras(Protocolo protocolo) => protocolo.pasos.any(
      (paso) => paso is PasoCalculo || (paso is PasoSolucion && paso.modo == ModoVolumen.porMuestra),
    );

/// ¿Hay que pedir las muestras nada más empezar? Solo si un tampón "por muestra"
/// las necesita: en un protocolo de PCR, la tabla ya está en su paso.
bool pedirMuestrasAlEmpezar(Protocolo protocolo) => protocolo.pasos.any(
      (paso) => paso is PasoSolucion && paso.modo == ModoVolumen.porMuestra,
    );

/// El tipo de las filas que añade el usuario: el primero "libre" del paso de
/// PCR (normalmente "Muestra"), o simplemente "Muestra" si no hay PCR.
String tipoMuestrasNuevas(Protocolo protocolo) {
  for (final paso in protocolo.pasos) {
    if (paso is PasoCalculo) {
      for (final tipo in paso.tiposTubo) {
        if (tipo.filasLibres) return tipo.nombre;
      }
    }
  }
  return 'Muestra';
}

class _Fila {
  final int clave;
  Muestra muestra;
  _Fila(this.clave, this.muestra);
}

/// Lista de las muestras de hoy. Devuelve la lista nueva al salir, también
/// con la flecha atrás: con guantes es fácil volver sin pulsar "Listo", y
/// perder lo escrito sería peor que guardarlo.
class PantallaMuestras extends StatefulWidget {
  final List<Muestra> muestras;
  final String tipoNuevas;

  const PantallaMuestras({super.key, required this.muestras, required this.tipoNuevas});

  @override
  State<PantallaMuestras> createState() => _PantallaMuestrasState();
}

class _PantallaMuestrasState extends State<PantallaMuestras> {
  int _contador = 0;
  late final List<_Fila> _filas = [for (final m in widget.muestras) _Fila(_contador++, m)];
  int? _recienAnadida; // para poner el cursor en la fila nueva

  List<Muestra> get _lista => [for (final fila in _filas) fila.muestra];

  int get _libres => _filas.where((f) => f.muestra.tipo == widget.tipoNuevas).length;

  void _anadir() {
    setState(() {
      final clave = _contador++;
      _filas.add(_Fila(
        clave,
        Muestra(
          // La hora y la clave: no choca con filas de una ejecución reanudada
          id: '${DateTime.now().microsecondsSinceEpoch}-$clave',
          tipo: widget.tipoNuevas,
          codigo: 'M${_libres + 1}', // un código provisional, que se puede cambiar
        ),
      ));
      _recienAnadida = clave;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) Navigator.pop(context, _lista);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Muestras de hoy')),
        body: Papel(child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(Espacio.grande),
                  children: [
                    Text(
                      'Los tampones "por muestra" y el mastermix se calculan con esta lista. '
                      'Puedes cambiarla durante la ejecución con el botón «Muestras».',
                      style: tema.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: Espacio.normal),
                    for (final fila in _filas)
                      Card(
                        key: ValueKey(fila.clave),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Espacio.medio, vertical: Espacio.pequeno),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: fila.muestra.codigo,
                                  autofocus: fila.clave == _recienAnadida,
                                  decoration: InputDecoration(
                                    labelText: 'Código',
                                    // Los controles los pone el protocolo: se ve de qué tipo son
                                    helperText: fila.muestra.tipo == widget.tipoNuevas ? null : fila.muestra.tipo,
                                  ),
                                  onChanged: (codigo) => fila.muestra = Muestra(
                                    id: fila.muestra.id,
                                    tipo: fila.muestra.tipo,
                                    codigo: codigo,
                                    concentracion: fila.muestra.concentracion,
                                  ),
                                ),
                              ),
                              // Solo se quitan las muestras; los controles vienen del protocolo
                              if (fila.muestra.tipo == widget.tipoNuevas)
                                IconButton(
                                  tooltip: 'Quitar muestra',
                                  onPressed: () => setState(() => _filas.remove(fila)),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: Espacio.pequeno),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _anadir,
                        icon: const Icon(Icons.add),
                        label: const Text('Añadir muestra'),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Espacio.grande),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(Medida.botonPrincipal),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => Navigator.pop(context, _lista),
                  child: ContenidoBoton(
                    icono: Icons.check,
                    texto: 'Listo (${_filas.length} ${_filas.length == 1 ? 'muestra' : 'muestras'})',
                  ),
                ),
              ),
            ],
          ),
        )),
      ),
    );
  }
}
