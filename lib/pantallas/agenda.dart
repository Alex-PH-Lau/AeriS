// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/cita.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/pantallas/ejecucion.dart';
import 'package:aeris/pantallas/widgets/calendario.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/tema.dart';

/// Lo que toca hacer: los protocolos aparcados por una espera y las citas que
/// programas tú, por días. En lista o en calendario, como el cuaderno.
class PantallaAgenda extends StatefulWidget {
  const PantallaAgenda({super.key});

  @override
  State<PantallaAgenda> createState() => _PantallaAgendaState();
}

class _PantallaAgendaState extends State<PantallaAgenda> {
  late Future<_DatosAgenda> _datos = _leer();
  bool _verCalendario = false;

  /// Día elegido en el calendario, si hay alguno.
  DateTime? _dia;

  Future<_DatosAgenda> _leer() async => (
        items: mezclarAgenda(await almacen.cuaderno(), await almacen.citas()),
        protocolos: await almacen.ultimasVersiones(),
      );

  // Con cuerpo de llaves a propósito: `=> _datos = _leer()` haría que la
  // closure devolviera el Future de la asignación, y setState lo rechaza
  void _recargar() {
    setState(() {
      _datos = _leer();
    });
  }

  void _elegirDia(DateTime dia) {
    setState(() {
      final mismo = _dia == dia;
      _dia = mismo ? null : dia;
      if (!mismo) _verCalendario = false; // a la lista, a ver lo de ese día
    });
  }

  // ---------- Acciones ----------

  Future<void> _continuar(EntradaCuaderno entrada) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PantallaEjecucion(
          protocolo: entrada.protocolo,
          continuar: entrada,
        ),
      ),
    );
    if (mounted) _recargar();
  }

  Future<void> _editarCita(Cita? cita, List<Protocolo> protocolos) async {
    final guardada = await mostrarEditorCita(
      context,
      cita: cita,
      protocolos: protocolos,
      diaPorDefecto: _dia,
    );
    if (guardada == null || !mounted) return;

    final id = cita?.id;
    if (id == null) {
      await almacen.crearCita(guardada);
    } else {
      await almacen.actualizarCita(id, guardada);
    }
    if (mounted) _recargar();
  }

  Future<void> _hecha(Cita cita) async {
    await almacen.actualizarCita(cita.id!, cita.copiar(hecha: DateTime.now()));
    _recargar();
  }

  Future<void> _borrar(Cita cita) async {
    await almacen.borrarCita(cita.id!);
    _recargar();
  }

  /// Si la cita apunta a un protocolo, lo ejecuta y la da por hecha.
  Future<void> _ejecutarCita(Cita cita, List<Protocolo> protocolos) async {
    final protocolo = protocolos.where((p) => p.id == cita.protocoloId).firstOrNull;
    if (protocolo == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PantallaEjecucion(protocolo: protocolo)),
    );
    if (!mounted) return;
    await _hecha(cita);
  }

  // ---------- Pantalla ----------

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          IconButton(
            onPressed: () => setState(() => _verCalendario = !_verCalendario),
            icon: Icon(_verCalendario ? Icons.view_list : Icons.calendar_month),
            iconSize: Medida.icono,
            tooltip: _verCalendario ? 'Ver la lista' : 'Ver el calendario',
          ),
          // El botón de añadir: lo último de la fila, donde cae el pulgar
          FutureBuilder<_DatosAgenda>(
            future: _datos,
            builder: (context, snapshot) {
              final datos = snapshot.data;
              return IconButton(
                // Apagado mientras carga: sin los protocolos, el desplegable
                // del editor saldría vacío
                onPressed: datos == null ? null : () => _editarCita(null, datos.protocolos),
                icon: const Icon(Icons.add),
                iconSize: Medida.icono,
                tooltip: 'Programar algo',
              );
            },
          ),
          const SizedBox(width: Espacio.pequeno),
        ],
      ),
      body: Papel(child: FutureBuilder<_DatosAgenda>(
        future: _datos,
        builder: (context, snapshot) {
          final datos = snapshot.data;
          if (datos == null) return const Center(child: CircularProgressIndicator());

          final grupos = agruparAgenda(datos.items, ahora);
          final dia = _dia;
          // El filtro del día se aplica sobre los grupos ya hechos: así una
          // fecha límite sale en el día en el que de verdad la vas a ver
          final visibles = dia == null
              ? grupos
              : [for (final grupo in grupos) if (grupo.dia == dia) grupo];

          return Column(
            children: [
              if (dia != null)
                _ChipDelDia(dia: dia, onQuitar: () => setState(() => _dia = null)),
              if (_verCalendario)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Espacio.normal),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: Medida.anchoLectura),
                        child: Calendario(
                          apuntes: agendaPorDia(datos.items, ahora),
                          elegido: _dia,
                          mesInicial: _dia ?? ahora,
                          onElegir: _elegirDia,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Expanded(child: _lista(visibles, datos.protocolos, ahora)),
            ],
          );
        },
      )),
    );
  }

  Widget _lista(List<GrupoAgenda> grupos, List<Protocolo> protocolos, DateTime ahora) {
    if (grupos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Espacio.extra),
          child: Text(
            _dia == null
                ? 'No hay nada pendiente. Con el + de arriba programas algo '
                    'para un día, y aquí aparecen también los protocolos en espera.'
                : 'Ese día no hay nada.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(Espacio.normal),
      itemCount: grupos.length,
      itemBuilder: (context, indice) {
        final grupo = grupos[indice];
        final atrasado = grupo.dia == null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: Espacio.medio, bottom: Espacio.pequeno),
              child: TituloSubrayado(
                cabeceraDeDia(grupo.dia, ahora),
                estilo: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: atrasado ? Theme.of(context).colorScheme.error : null,
                    ),
              ),
            ),
            for (final item in grupo.items)
              switch (item) {
                ItemEspera(:final entrada) => _TarjetaEspera(
                    entrada: entrada,
                    ahora: ahora,
                    onContinuar: () => _continuar(entrada),
                  ),
                ItemCita(:final cita) => _TarjetaCita(
                    cita: cita,
                    ahora: ahora,
                    protocolos: protocolos,
                    onAbrir: () => _editarCita(cita, protocolos),
                    onHecha: () => _hecha(cita),
                    onBorrar: () => _borrar(cita),
                    onEjecutar: () => _ejecutarCita(cita, protocolos),
                  ),
              },
          ],
        );
      },
    );
  }
}

typedef _DatosAgenda = ({List<ItemAgenda> items, List<Protocolo> protocolos});

class _ChipDelDia extends StatelessWidget {
  final DateTime dia;
  final VoidCallback onQuitar;

  const _ChipDelDia({required this.dia, required this.onQuitar});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Espacio.normal, Espacio.pequeno, Espacio.normal, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            label: Text(formatearDiaCorto(dia)),
            avatar: const Icon(Icons.event, size: Medida.icono),
            onDeleted: onQuitar,
            deleteIcon: const Icon(Icons.close, size: Medida.icono),
          ),
        ),
      );
}

/// "mañana", "en 3 días", "hace 2 días": lo que se lee de un vistazo.
String cuandoToca(DateTime cuando, DateTime ahora) {
  final dias = soloElDia(cuando).difference(soloElDia(ahora)).inDays;
  return switch (dias) {
    0 => 'hoy',
    1 => 'mañana',
    -1 => 'ayer',
    < 0 => 'hace ${-dias} días',
    _ => 'en $dias días',
  };
}

/// Lo que se lee debajo del título de una cita.
String pieDeCita(Cita cita, DateTime ahora) {
  final cuando = '${cita.tipo.preposicion} ${formatearDiaCorto(cita.cuando)}';
  if (cita.tipo == TipoFecha.eseDia) return '$cuando, ${cuandoToca(cita.cuando, ahora)}';
  // En una fecha límite lo que importa es lo que queda, no el día
  final dias = soloElDia(cita.cuando).difference(soloElDia(ahora)).inDays;
  return switch (dias) {
    < 0 => '$cuando · se pasó ${cuandoToca(cita.cuando, ahora)}',
    0 => '$cuando · hoy es el último día',
    1 => '$cuando · queda hoy y mañana',
    _ => '$cuando · quedan $dias días',
  };
}

class _TarjetaEspera extends StatelessWidget {
  final EntradaCuaderno entrada;
  final DateTime ahora;
  final VoidCallback onContinuar;

  const _TarjetaEspera({required this.entrada, required this.ahora, required this.onContinuar});

  @override
  Widget build(BuildContext context) {
    final cuando = entrada.ejecucion.volverEl!;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Espacio.grande,
          vertical: Espacio.medio,
        ),
        leading: const Icon(Icons.event_available, size: Medida.iconoGrande),
        title: Text(entrada.protocolo.nombre),
        subtitle: Text('En espera · El ${formatearDiaCorto(cuando)}, '
            '${cuandoToca(cuando, ahora)}'),
        trailing: const Icon(Icons.play_arrow, size: Medida.iconoGrande),
        onTap: onContinuar,
      ),
    );
  }
}

class _TarjetaCita extends StatelessWidget {
  final Cita cita;
  final DateTime ahora;
  final List<Protocolo> protocolos;
  final VoidCallback onAbrir;
  final VoidCallback onHecha;
  final VoidCallback onBorrar;
  final VoidCallback onEjecutar;

  const _TarjetaCita({
    required this.cita,
    required this.ahora,
    required this.protocolos,
    required this.onAbrir,
    required this.onHecha,
    required this.onBorrar,
    required this.onEjecutar,
  });

  @override
  Widget build(BuildContext context) {
    final protocolo = protocolos.where((p) => p.id == cita.protocoloId).firstOrNull;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: Espacio.grande,
              vertical: Espacio.medio,
            ),
            // El reloj de arena distingue una fecha límite de un día exacto
            leading: Icon(
              cita.tipo == TipoFecha.antesDe ? Icons.hourglass_bottom : Icons.push_pin_outlined,
              size: Medida.iconoGrande,
            ),
            title: Text(cita.titulo),
            subtitle: Text(
              '${pieDeCita(cita, ahora)}'
              // Si el protocolo se borró, la cita sigue como recordatorio
              '${protocolo != null ? ' · ${protocolo.nombre}' : ''}'
              '${cita.nota.isEmpty ? '' : '\n${cita.nota}'}',
            ),
            isThreeLine: cita.nota.isNotEmpty,
            onTap: onAbrir,
          ),
          Padding(
            padding: const EdgeInsets.only(right: Espacio.pequeno, bottom: Espacio.pequeno),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Quitar de la agenda',
                  onPressed: onBorrar,
                  icon: const Icon(Icons.delete_outline),
                ),
                IconButton(
                  tooltip: 'Marcar como hecha',
                  onPressed: onHecha,
                  icon: const Icon(Icons.check),
                ),
                if (protocolo != null)
                  FilledButton.icon(
                    onPressed: onEjecutar,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Ejecutar'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Crea o retoca una cita. Devuelve null si se cancela.
Future<Cita?> mostrarEditorCita(
  BuildContext context, {
  Cita? cita,
  required List<Protocolo> protocolos,
  DateTime? diaPorDefecto,
}) =>
    showDialog<Cita>(
      context: context,
      builder: (context) => _EditorCita(
        cita: cita,
        protocolos: protocolos,
        diaPorDefecto: diaPorDefecto,
      ),
    );

class _EditorCita extends StatefulWidget {
  final Cita? cita;
  final List<Protocolo> protocolos;
  final DateTime? diaPorDefecto;

  const _EditorCita({this.cita, required this.protocolos, this.diaPorDefecto});

  @override
  State<_EditorCita> createState() => _EditorCitaState();
}

class _EditorCitaState extends State<_EditorCita> {
  late Cita _cita = widget.cita ??
      Cita(
        // Si venías de un día del calendario, ese; si no, mañana
        cuando: widget.diaPorDefecto ?? soloElDia(DateTime.now()).add(const Duration(days: 1)),
        titulo: '',
      );
  late final _titulo = TextEditingController(text: _cita.titulo);
  late final _nota = TextEditingController(text: _cita.nota);
  bool _eligiendoDia = false;

  @override
  void dispose() {
    _titulo.dispose();
    _nota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return AlertDialog(
      title: Text(widget.cita == null ? 'Programar algo' : 'Cambiar la cita'),
      content: SizedBox(
        width: Medida.anchoLectura,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_eligiendoDia)
                Calendario(
                  todosLosDias: true,
                  elegido: _cita.cuando,
                  mesInicial: _cita.cuando,
                  onElegir: (dia) => setState(() {
                    _cita = _cita.copiar(cuando: dia);
                    _eligiendoDia = false;
                  }),
                )
              else ...[
                TextField(
                  controller: _titulo,
                  decoration: const InputDecoration(
                    labelText: 'Qué toca',
                    hintText: 'Subcultivar los callos',
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (texto) => setState(() => _cita = _cita.copiar(titulo: texto)),
                ),
                const SizedBox(height: Espacio.normal),
                // Día exacto o fecha límite: cambia el día en que sale en la
                // lista, así que va justo encima de la fecha
                Text('Cuándo', style: tema.textTheme.bodyMedium),
                DropdownButton<TipoFecha>(
                  value: _cita.tipo,
                  isExpanded: true,
                  items: [
                    for (final tipo in TipoFecha.values)
                      DropdownMenuItem(value: tipo, child: Text(tipo.etiqueta)),
                  ],
                  onChanged: (elegido) => setState(
                    () => _cita = _cita.copiar(tipo: elegido ?? TipoFecha.eseDia),
                  ),
                ),
                Text(
                  _cita.tipo == TipoFecha.eseDia
                      ? 'Sale en la lista ese día y ninguno más.'
                      : 'Sale cada día, desde hoy, hasta que lo marques.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: Espacio.pequeno),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_cita.tipo.preposicion} ${formatearDiaLargo(_cita.cuando)}',
                        style: tema.textTheme.bodyLarge,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() => _eligiendoDia = true),
                      icon: const Icon(Icons.event),
                      label: const Text('Cambiar'),
                    ),
                  ],
                ),
                const SizedBox(height: Espacio.normal),
                Text('Protocolo (opcional)', style: tema.textTheme.bodyMedium),
                DropdownButton<String?>(
                  value: _cita.protocoloId,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Solo un recordatorio')),
                    for (final protocolo in widget.protocolos)
                      DropdownMenuItem(value: protocolo.id, child: Text(protocolo.nombre)),
                  ],
                  onChanged: (id) => setState(() => _cita = id == null
                      ? _cita.copiar(sinProtocolo: true)
                      : _cita.copiar(protocoloId: id)),
                ),
                const SizedBox(height: Espacio.normal),
                TextField(
                  controller: _nota,
                  decoration: const InputDecoration(labelText: 'Nota (opcional)'),
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (texto) => _cita = _cita.copiar(nota: texto),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _cita.titulo.trim().isEmpty
              ? null // sin título no hay nada que leer en la agenda
              : () => Navigator.pop(context, _cita.copiar(nota: _nota.text)),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
