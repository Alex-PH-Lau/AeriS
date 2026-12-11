// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';
import 'package:aeris/modelos/filtro_cuaderno.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

/// Alerta de un paso crítico: ventana muy visible que no se cierra
/// hasta pulsar "Entendido" (ni tocando fuera, ni con el botón atrás).
Future<void> mostrarAlerta(BuildContext context, Alerta alerta) {
  final colores = Theme.of(context).colorScheme;
  final textos = Theme.of(context).textTheme;

  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false, // el botón atrás de Android no la cierra
      child: AlertDialog(
        backgroundColor: colores.errorContainer,
        // Recuadro rojo, más grueso que el de los diálogos normales
        shape: RoundedRectangleBorder(
          borderRadius: radioCuaderno,
          side: BorderSide(color: colores.error, width: 2),
        ),
        icon: Icon(Icons.warning_amber_rounded, size: Medida.iconoAlerta, color: colores.error),
        title: Text(
          '¡Atención!',
          style: textos.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colores.onErrorContainer,
          ),
        ),
        content: Text(
          alerta.mensaje,
          textAlign: TextAlign.center,
          style: textos.headlineSmall?.copyWith(color: colores.onErrorContainer),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colores.error,
              foregroundColor: colores.onError,
              minimumSize: const Size(double.infinity, Medida.botonGrande),
              textStyle: textos.headlineSmall,
            ),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    ),
  );
}

/// Aviso de que un temporizador ha terminado.
Future<void> mostrarFinTemporizador(BuildContext context, String tituloPaso) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.alarm, size: Medida.iconoAlerta),
      title: const Text('¡Tiempo!'),
      content: Text(
        'Ha terminado el temporizador de "$tituloPaso".',
        textAlign: TextAlign.center,
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, Medida.botonPrincipal)),
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

/// Pregunta si se quiere avanzar con un temporizador en marcha.
/// Devuelve true si el usuario elige avanzar.
Future<bool> confirmarAvanceConTemporizador(BuildContext context) async {
  final respuesta = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.timer, size: Medida.iconoAviso),
      title: const Text('El temporizador sigue en marcha'),
      content: const Text(
        '¿Quieres pasar al siguiente paso igualmente? '
        'El temporizador seguirá contando y te avisará al terminar.',
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Quedarme'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Avanzar igualmente'),
        ),
      ],
    ),
  );
  return respuesta ?? false; // si se cierra tocando fuera, no avanzar
}

/// Avanzar sin haber marcado todas las repeticiones.
Future<bool> confirmarAvanceConRepeticiones(
  BuildContext context, {
  required Repeticion repeticion,
  required int hechas,
}) async {
  final nombre = repeticion.nombre.toLowerCase();
  final respuesta = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.repeat, size: Medida.iconoAviso),
      title: Text('Llevas $hechas de ${repeticion.veces}'),
      content: Text('Faltan ${repeticion.veces - hechas} ($nombre). ¿Pasar al siguiente paso igualmente?'),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Quedarme'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Avanzar igualmente'),
        ),
      ],
    ),
  );
  return respuesta ?? false;
}

/// Avisa de que el protocolo se queda aparcado y de cuándo hay que volver.
///
/// Es informativo: no hay nada que decidir, porque la espera la marca el
/// protocolo. Lo que importa es que la fecha se lea bien.
Future<void> mostrarEnEspera(
  BuildContext context, {
  required DateTime volverEl,
  required String titulo,
  ({int hechas, int de})? vuelta,
}) async {
  final dias = soloElDia(volverEl).difference(soloElDia(DateTime.now())).inDays;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final tema = Theme.of(dialogContext);
      return AlertDialog(
        icon: const Icon(Icons.event_available, size: Medida.iconoAviso),
        title: const Text('El protocolo queda en espera'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('"$titulo" ha quedado anotado.', style: tema.textTheme.bodyLarge),
            const SizedBox(height: Espacio.normal),
            Align(
              alignment: Alignment.centerLeft,
              child: Fosforito(
                'Vuelve el ${formatearDiaLargo(volverEl)}',
                estilo: tema.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: Espacio.pequeno),
            Text(
              dias <= 0 ? 'Es hoy mismo.' : 'Dentro de $dias días.',
              style: tema.textTheme.bodyMedium,
            ),
            if (vuelta != null) ...[
              const SizedBox(height: Espacio.pequeno),
              Text('Vuelta ${vuelta.hechas} de ${vuelta.de}.', style: tema.textTheme.bodyMedium),
            ],
            const SizedBox(height: Espacio.normal),
            Text(
              'Lo encontrarás en el cuaderno, en espera. El aviso del móvil es '
              'un extra: a tantos días vista puede no llegar, así que lo que '
              'manda es el cuaderno.',
              style: tema.textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      );
    },
  );
}

/// Pregunta antes de salir de un paso con casillas sin marcar: los reactivos
/// de un mastermix o de un tampón, o la lista de un paso de instrucciones.
/// Devuelve true si hay que avanzar.
Future<bool> confirmarAvanceConCasillas(
  BuildContext context, {
  required List<String> sinMarcar,
}) async {
  final respuesta = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.checklist, size: Medida.iconoAviso),
      title: const Text('Quedan casillas sin marcar'),
      content: Text('Sin marcar: ${sinMarcar.join(', ')}. ¿Pasar al siguiente paso igualmente?'),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Quedarme'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Avanzar igualmente'),
        ),
      ],
    ),
  );
  return respuesta ?? false;
}

/// Recordatorio permanente de la alerta dentro del paso, para poder releerla.
class RecordatorioAlerta extends StatelessWidget {
  final Alerta alerta;

  const RecordatorioAlerta({super.key, required this.alerta});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;

    return RecuadroAviso(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: Medida.icono, color: colores.error),
            const SizedBox(width: Espacio.medio),
            Expanded(
              child: Text(
                alerta.mensaje,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colores.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
    );
  }
}
