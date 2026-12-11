// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/modelos/nota.dart';
import 'package:aeris/pantallas/detalle_ejecucion.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/pantallas/nota.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/archivos.dart';
import 'package:aeris/servicios/copia_seguridad.dart';
import 'package:aeris/pantallas/widgets/calendario.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// "22/11/2026"
String formatearFecha(DateTime fecha) {
  String dos(int numero) => numero.toString().padLeft(2, '0');
  return '${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year}';
}

/// "22/11/2026 10:30"
String formatearFechaHora(DateTime fecha) {
  String dos(int numero) => numero.toString().padLeft(2, '0');
  return '${formatearFecha(fecha)} ${dos(fecha.hour)}:${dos(fecha.minute)}';
}

class PantallaCuaderno extends StatefulWidget {
  const PantallaCuaderno({super.key});

  @override
  State<PantallaCuaderno> createState() => _PantallaCuadernoState();
}

class _PantallaCuadernoState extends State<PantallaCuaderno> {
  late Future<List<ItemCuaderno>> _items = _leer();
  FiltroCuaderno _filtro = const FiltroCuaderno();
  bool _verCalendario = false;
  final _buscador = TextEditingController();

  /// El cuaderno es la mezcla de las dos clases de apunte: las ejecuciones de
  /// protocolos y las notas escritas a mano.
  Future<List<ItemCuaderno>> _leer() async =>
      mezclarCuaderno(await almacen.cuaderno(), await almacen.notas());

  void _recargar() {
    setState(() {
      _items = _leer();
    });
  }

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  void _elegirDia(DateTime dia) {
    setState(() {
      // Tocar el día que ya estaba elegido lo quita: así se vuelve a verlo
      // todo sin buscar un botón aparte
      final mismo = _filtro.dia == soloElDia(dia);
      _filtro = _filtro.conDia(mismo ? null : dia);
      if (!mismo) _verCalendario = false; // a la lista, a ver lo de ese día
    });
  }

  // ---------- Copia de seguridad ----------

  Future<void> _guardarCopia(Rect? origen) async {
    try {
      final ahora = DateTime.now();
      await archivos.compartirTexto(
        nombreArchivo: nombreArchivoCopia(ahora),
        contenido: await crearCopia(almacen, ahora: ahora),
        origen: origen,
      );
    } catch (error) {
      if (mounted) _avisar('No se pudo crear la copia: $error');
    }
  }

  Future<void> _restaurar() async {
    try {
      final texto = await archivos.elegirTexto();
      if (texto == null) return; // cancelado
      final resumen = await restaurarCopia(texto, almacen);
      if (!mounted) return;
      _recargar();
      await _mostrarResumen(resumen);
    } on FormatException catch (error) {
      if (mounted) {
        await _mostrarMensaje(
          icono: Icons.error_outline,
          titulo: 'No se pudo restaurar',
          lineas: [error.message],
        );
      }
    }
  }

  Future<void> _mostrarResumen(ResumenRestauracion resumen) {
    return _mostrarMensaje(
      icono: resumen.sinCambios ? Icons.info_outline : Icons.restore,
      titulo: resumen.sinCambios ? 'No había nada nuevo' : 'Copia restaurada',
      lineas: resumen.sinCambios && resumen.lineas.isEmpty
          ? ['La copia estaba vacía.']
          : resumen.lineas,
    );
  }

  Future<void> _mostrarMensaje({
    required IconData icono,
    required String titulo,
    required List<String> lineas,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(icono, size: Medida.iconoAviso),
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final linea in lineas)
              Padding(
                padding: const EdgeInsets.only(bottom: Espacio.pequeno),
                child: Text(linea),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  void _avisar(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // ---------- Entradas ----------

  Future<void> _abrir(EntradaCuaderno entrada) async {
    // En espera también se continúa: está aparcada, no terminada
    final enProceso = entrada.ejecucion.estado != EstadoEjecucion.completada;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => enProceso
            ? PantallaEjecucion(protocolo: entrada.protocolo, continuar: entrada)
            : PantallaDetalleEjecucion(entrada: entrada),
      ),
    );
    if (!mounted) return;
    _recargar(); // al volver puede haber cambiado (paso nuevo, terminada…)
  }

  /// Abre el editor de notas; al volver, recarga si guardó o borró.
  Future<void> _abrirNota(Nota? nota) async {
    final cambio = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PantallaNota(nota: nota)),
    );
    if (cambio == true && mounted) _recargar();
  }

  Future<void> _descartar(EntradaCuaderno entrada) async {
    final colores = Theme.of(context).colorScheme;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_forever, size: Medida.iconoAviso, color: colores.error),
        title: const Text('¿Descartar esta ejecución?'),
        content: const Text(
          'Se borrará del cuaderno y no se podrá recuperar.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colores.error,
              foregroundColor: colores.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    await almacen.borrarEjecucion(entrada.id);
    if (!mounted) return;
    _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuaderno de laboratorio'),
        actions: [
          IconButton(
            onPressed: () => setState(() => _verCalendario = !_verCalendario),
            icon: Icon(_verCalendario ? Icons.view_list : Icons.calendar_month),
            iconSize: Medida.icono,
            tooltip: _verCalendario ? 'Ver la lista' : 'Ver el calendario',
          ),
          // Builder: context del botón, para que en iPad el menú apunte a él
          Builder(
            builder: (contextoBoton) => PopupMenuButton<String>(
              tooltip: 'Copia de seguridad',
              icon: const Icon(Icons.backup),
              onSelected: (opcion) {
                if (opcion == 'restaurar') {
                  _restaurar();
                } else {
                  final caja = contextoBoton.findRenderObject() as RenderBox?;
                  _guardarCopia(caja == null ? null : caja.localToGlobal(Offset.zero) & caja.size);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'guardar',
                  height: Medida.fila,
                  child: ListTile(
                    leading: Icon(Icons.upload_file),
                    title: Text('Guardar copia de seguridad'),
                    subtitle: Text('Protocolos y cuaderno en un archivo'),
                  ),
                ),
                PopupMenuItem(
                  value: 'restaurar',
                  height: Medida.fila,
                  child: ListTile(
                    leading: Icon(Icons.settings_backup_restore),
                    title: Text('Restaurar una copia'),
                    subtitle: Text('Añade lo que falte; no borra nada'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirNota(null),
        icon: const Icon(Icons.note_add),
        label: const Text('Añadir nota'),
      ),
      body: Papel(child: FutureBuilder<List<ItemCuaderno>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('No se pudo leer el cuaderno: ${snapshot.error}'));
          }
          final items = snapshot.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(Espacio.extra),
                child: Text(
                  'El cuaderno está vacío. Aquí aparecerán los protocolos que '
                  'ejecutes y las notas que escribas.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          // El calendario se marca con TODO el cuaderno, no con lo filtrado:
          // si no, al elegir un día se quedaría un solo día marcado
          final porDia = apuntesPorDia(items);
          final encontrados = filtrarCuaderno(items, _filtro);

          return Column(
            children: [
              _Buscador(
                controlador: _buscador,
                filtro: _filtro,
                onTexto: (texto) => setState(() => _filtro = _filtro.conTexto(texto)),
                onQuitarDia: () => setState(() => _filtro = _filtro.conDia(null)),
              ),
              if (_verCalendario)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Espacio.normal),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: Medida.anchoLectura),
                        child: Calendario(
                          apuntes: porDia,
                          elegido: _filtro.dia,
                          mesInicial: _filtro.dia ?? items.first.fecha,
                          onElegir: _elegirDia,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Expanded(child: _lista(encontrados)),
            ],
          );
        },
      )),
    );
  }

  /// La lista en orden cronológico, con una cabecera por día.

  Widget _lista(List<ItemCuaderno> encontrados) {
    if (encontrados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Espacio.extra),
          child: Text(
            _filtro.dia == null
                ? 'No hay nada que coincida con lo que buscas.'
                : 'Ese día no hay nada que coincida con lo que buscas.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final dias = agruparPorDia(encontrados);
    return ListView.builder(
      // Hueco al final para que el botón no tape la última tarjeta
      padding: const EdgeInsets.fromLTRB(
        Espacio.normal,
        Espacio.pequeno,
        Espacio.normal,
        Medida.botonGrande,
      ),
      itemCount: dias.length,
      itemBuilder: (context, indice) {
        final dia = dias[indice];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: Espacio.medio, bottom: Espacio.pequeno),
              child: TituloSubrayado(
                formatearDiaLargo(dia.dia),
                estilo: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final item in dia.items)
              switch (item) {
                ItemEjecucion(:final entrada) => _TarjetaEntrada(
                    entrada: entrada,
                    onAbrir: () => _abrir(entrada),
                    onDescartar: () => _descartar(entrada),
                  ),
                ItemNota(:final nota) => _TarjetaNota(
                    nota: nota,
                    onAbrir: () => _abrirNota(nota),
                  ),
              },
          ],
        );
      },
    );
  }
}

class _TarjetaEntrada extends StatelessWidget {
  final EntradaCuaderno entrada;
  final VoidCallback onAbrir;
  final VoidCallback onDescartar;

  const _TarjetaEntrada({
    required this.entrada,
    required this.onAbrir,
    required this.onDescartar,
  });

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final ejecucion = entrada.ejecucion;
    final estado = ejecucion.estado;
    final terminada = estado == EstadoEjecucion.completada;
    final enEspera = estado == EstadoEjecucion.enEspera;
    final volverEl = ejecucion.volverEl;
    final numMuestras = ejecucion.muestras.length;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Espacio.grande, vertical: Espacio.medio),
        leading: Icon(
          switch (estado) {
            EstadoEjecucion.enProceso => Icons.pending_actions,
            EstadoEjecucion.enEspera => Icons.event_available,
            EstadoEjecucion.completada => Icons.task_alt,
          },
          size: Medida.iconoGrande,
          color: terminada ? colores.primary : Colors.orange.shade800,
        ),
        title: Text(entrada.protocolo.nombreCompleto),
        subtitle: Text(
          '${formatearFechaHora(ejecucion.inicio)} · ${estado.etiqueta}'
          // Lo que de verdad importa de una aparcada: cuándo hay que volver
          '${enEspera && volverEl != null ? ' hasta el ${formatearFecha(volverEl)}' : ''}'
          '${numMuestras > 0 ? ' · $numMuestras muestras' : ''}',
        ),
        trailing: !terminada
            ? IconButton(
                tooltip: 'Descartar',
                onPressed: onDescartar,
                icon: const Icon(Icons.delete_outline),
              )
            : const Icon(Icons.chevron_right, size: Medida.iconoGrande),
        onTap: onAbrir,
      ),
    );
  }
}

/// Una nota en la lista del cuaderno. Se distingue de una ejecución por el
/// icono y por el resumen del texto, en vez del estado y las muestras.
/// El buscador, con la etiqueta del día elegido cuando hay uno.
class _Buscador extends StatelessWidget {
  final TextEditingController controlador;
  final FiltroCuaderno filtro;
  final ValueChanged<String> onTexto;
  final VoidCallback onQuitarDia;

  const _Buscador({
    required this.controlador,
    required this.filtro,
    required this.onTexto,
    required this.onQuitarDia,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Espacio.normal,
        Espacio.pequeno,
        Espacio.normal,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controlador,
            decoration: InputDecoration(
              labelText: 'Buscar en el cuaderno',
              hintText: 'Un título, un lote, una muestra…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: filtro.texto.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controlador.clear();
                        onTexto('');
                      },
                    ),
            ),
            onChanged: onTexto,
          ),
          if (filtro.dia case final dia?)
            Padding(
              padding: const EdgeInsets.only(top: Espacio.pequeno),
              child: InputChip(
                avatar: const Icon(Icons.event, size: Medida.icono),
                label: Text(formatearDiaCorto(dia)),
                onDeleted: onQuitarDia,
                deleteIcon: const Icon(Icons.close),
                deleteButtonTooltipMessage: 'Ver todos los días',
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaNota extends StatelessWidget {
  final Nota nota;
  final VoidCallback onAbrir;

  const _TarjetaNota({required this.nota, required this.onAbrir});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Espacio.grande,
          vertical: Espacio.medio,
        ),
        leading: Icon(Icons.sticky_note_2_outlined, size: Medida.iconoGrande, color: colores.secondary),
        title: Text(nota.titulo),
        subtitle: Text(
          '${formatearFecha(nota.fecha)}'
          '${nota.retocada ? ' · retocada el ${formatearFecha(nota.modificada)}' : ''}'
          '\n${nota.resumen}',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right, size: Medida.iconoGrande),
        onTap: onAbrir,
      ),
    );
  }
}
