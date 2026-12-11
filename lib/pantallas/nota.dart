// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/marcas.dart';
import 'package:aeris/modelos/nota.dart';
import 'package:aeris/pantallas/cuaderno.dart';
import 'package:aeris/pantallas/widgets/calendario.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/pantallas/widgets/texto_formato.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/tema.dart';

/// Escribir o retocar una nota del cuaderno.
///
/// El texto es Markdown y se escribe con un campo normal más una barra de
/// formato: así se puede seguir escribiendo con el teclado del sistema, el
/// resultado se ve con el mismo renderizador que los pasos, y lo guardado es
/// texto plano que se lee en cualquier parte.
class PantallaNota extends StatefulWidget {
  /// null = nota nueva.
  final Nota? nota;

  const PantallaNota({super.key, this.nota});

  @override
  State<PantallaNota> createState() => _PantallaNotaState();
}

class _PantallaNotaState extends State<PantallaNota> {
  late Nota _nota = widget.nota ?? Nota.nueva(DateTime.now());
  late final _titulo = TextEditingController(text: _nota.titulo);
  late final _texto = TextEditingController(text: _nota.texto);
  final _focoTexto = FocusNode();
  bool _verPrevia = false;
  bool _guardando = false;

  bool get _esNueva => widget.nota?.id == null;

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    _focoTexto.dispose();
    super.dispose();
  }

  Nota get _actual => _nota.copiar(titulo: _titulo.text, texto: _texto.text);

  // ---------- Acciones ----------

  void _marcar(Marca marca) {
    _texto.value = aplicarMarca(_texto.value, marca);
    // El campo pierde el foco al tocar la barra: hay que devolverlo, o el
    // cursor que acabamos de colocar no sirve de nada
    _focoTexto.requestFocus();
    setState(() {});
  }

  Future<void> _elegirFecha() async {
    // El calendario propio en vez de showDatePicker: sale en español sin
    // añadir el paquete de idiomas, y es el mismo que el del cuaderno
    final elegida = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Día que anotas'),
        content: SizedBox(
          width: Medida.anchoLectura,
          child: Calendario(
            todosLosDias: true,
            elegido: _nota.fecha,
            mesInicial: _nota.fecha,
            onElegir: (dia) => Navigator.pop(dialogContext, dia),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      // Se mantiene la hora: lo que cambia es el día del trabajo
      _nota = _nota.copiar(
        fecha: DateTime(
          elegida.year,
          elegida.month,
          elegida.day,
          _nota.fecha.hour,
          _nota.fecha.minute,
        ),
      );
    });
  }

  Future<void> _guardar() async {
    final nota = _actual;
    final problemas = nota.problemas();
    if (problemas.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(
            Icons.error_outline,
            size: Medida.iconoAviso,
            color: Theme.of(dialogContext).colorScheme.error,
          ),
          title: const Text('Falta algo'),
          content: Text([for (final problema in problemas) '• $problema'].join('\n')),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => _guardando = true);
    final guardada = nota.copiar(modificada: DateTime.now());
    final id = widget.nota?.id;
    if (id == null) {
      await almacen.crearNota(guardada);
    } else {
      await almacen.actualizarNota(id, guardada);
    }
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _borrar() async {
    final id = widget.nota?.id;
    if (id == null) return;
    final seguro = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.delete_outline,
          size: Medida.iconoAviso,
          color: Theme.of(dialogContext).colorScheme.error,
        ),
        title: const Text('¿Borrar esta nota?'),
        content: const Text('No se puede deshacer.'),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (seguro != true || !mounted) return;
    await almacen.borrarNota(id);
    if (mounted) Navigator.pop(context, true);
  }

  // ---------- Pantalla ----------

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_esNueva ? 'Nota nueva' : 'Nota'),
        actions: [
          if (!_esNueva)
            IconButton(
              onPressed: _guardando ? null : _borrar,
              icon: const Icon(Icons.delete_outline),
              iconSize: Medida.icono,
              tooltip: 'Borrar',
            ),
          IconButton(
            onPressed: () => setState(() => _verPrevia = !_verPrevia),
            icon: Icon(_verPrevia ? Icons.edit_outlined : Icons.visibility_outlined),
            iconSize: Medida.icono,
            tooltip: _verPrevia ? 'Escribir' : 'Ver cómo queda',
          ),
        ],
      ),
      body: Papel(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Medida.anchoLectura),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Espacio.normal),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _titulo,
                          decoration: const InputDecoration(labelText: 'Título'),
                          textCapitalization: TextCapitalization.sentences,
                          style: tema.textTheme.titleLarge,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: Espacio.pequeno),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Día que anotas: ${formatearFecha(_nota.fecha)}',
                                style: tema.textTheme.bodyMedium,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _elegirFecha,
                              icon: const Icon(Icons.event),
                              label: const Text('Cambiar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!_verPrevia) BarraMarcas(onMarca: _marcar),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Espacio.normal),
                      child: _verPrevia ? _previa(tema) : _editor(),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(Espacio.normal),
                      child: FilledButton(
                        onPressed: _guardando ? null : _guardar,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(Medida.botonPrincipal),
                          padding: EdgeInsets.zero,
                        ),
                        child: const ContenidoBoton(icono: Icons.save, texto: 'Guardar nota'),
                      ),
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

  Widget _editor() => TextField(
        controller: _texto,
        focusNode: _focoTexto,
        decoration: const InputDecoration(
          hintText: 'Lo que ha pasado hoy…',
          border: InputBorder.none,
        ),
        style: EstiloTexto.paso.copyWith(fontSize: 20),
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
      );

  Widget _previa(ThemeData tema) {
    final texto = _texto.text.trim();
    return SingleChildScrollView(
      child: texto.isEmpty
          ? Text(
              'La nota está vacía.',
              style: tema.textTheme.bodyLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            )
          : TextoConFormato(texto: _texto.text, estilo: EstiloTexto.paso.copyWith(fontSize: 20)),
    );
  }
}

/// La barra de formato. Se desplaza en horizontal: en un móvil no caben los
/// siete botones a la vez, y quitar botones según el ancho los esconde.
class BarraMarcas extends StatelessWidget {
  final ValueChanged<Marca> onMarca;

  const BarraMarcas({super.key, required this.onMarca});

  static const _iconos = {
    Marca.negrita: Icons.format_bold,
    Marca.cursiva: Icons.format_italic,
    Marca.codigo: Icons.code,
    Marca.titulo: Icons.title,
    Marca.lista: Icons.format_list_bulleted,
    Marca.numerada: Icons.format_list_numbered,
    Marca.cita: Icons.warning_amber,
  };

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colores.outlineVariant),
          bottom: BorderSide(color: colores.outlineVariant),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final marca in Marca.values)
              IconButton(
                onPressed: () => onMarca(marca),
                icon: Icon(_iconos[marca]),
                iconSize: Medida.icono,
                tooltip: marca.etiqueta,
              ),
          ],
        ),
      ),
    );
  }
}
