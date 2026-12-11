// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';

/// Un paso dentro del editor, con una clave que no cambia aunque se edite o
/// se mueva. Las listas de Flutter la necesitan para saber qué fila es cuál.
class ElementoPaso {
  final String clave;
  final Paso paso;

  const ElementoPaso({required this.clave, required this.paso});
}

/// Protocolo en edición. Como [CuentaAtras], es un controlador que CAMBIA;
/// al guardar se convierte en un [Protocolo] normal, inmutable.
class BorradorProtocolo {
  final Protocolo? original; // null = protocolo nuevo
  final List<ElementoPaso> _pasos = [];
  String _nombre;
  bool _modificado = false;
  int _contadorClaves = 0;

  BorradorProtocolo({this.original}) : _nombre = original?.nombre ?? '' {
    final base = original;
    if (base != null) {
      for (final paso in base.pasos) {
        _pasos.add(ElementoPaso(clave: _nuevaClave(), paso: paso));
      }
    }
  }

  String _nuevaClave() => 'paso-${_contadorClaves++}';

  bool get esNuevo => original == null;

  /// ¿Hay algo sin guardar?
  bool get modificado => _modificado;

  String get nombre => _nombre;

  set nombre(String valor) {
    _nombre = valor;
    _modificado = true;
  }

  /// Lista de solo lectura: los cambios se hacen con los métodos de abajo.
  List<ElementoPaso> get pasos => List.unmodifiable(_pasos);

  int indiceDe(String clave) => _pasos.indexWhere((elemento) => elemento.clave == clave);

  /// Añade un paso de instrucciones vacío al final y devuelve su clave.
  String anadirInstrucciones() {
    final elemento = ElementoPaso(
      clave: _nuevaClave(),
      paso: const PasoInstrucciones(titulo: '', texto: ''),
    );
    _pasos.add(elemento);
    _modificado = true;
    return elemento.clave;
  }

  /// ¿Hay ya un paso de cálculo? Por ahora solo se permite uno por protocolo.
  bool get tieneCalculo => _pasos.any((elemento) => elemento.paso is PasoCalculo);

  /// Añade un paso de cálculo con valores habituales de una PCR y devuelve su clave.
  String anadirCalculo() {
    final elemento = ElementoPaso(
      clave: _nuevaClave(),
      paso: const PasoCalculo(
        titulo: 'Preparar el mastermix',
        volumenReaccion: 25,
        volumenMolde: 5,
        ngObjetivo: 50,
        reactivos: [],
        tiposTubo: [
          TipoTubo(nombre: 'Muestra', conDna: true),
          TipoTubo(nombre: 'Control negativo', seAnade: 'agua', cantidadFija: 1),
        ],
      ),
    );
    _pasos.add(elemento);
    _modificado = true;
    return elemento.clave;
  }

  /// Un tampón vacío de 10 mL. Puede haber tantos como haga falta: a
  /// diferencia del mastermix, no tienen tabla de muestras propia.
  String anadirSolucion() {
    final elemento = ElementoPaso(
      clave: _nuevaClave(),
      paso: const PasoSolucion(titulo: 'Preparar un tampón', volumen: 10000, componentes: []),
    );
    _pasos.add(elemento);
    _modificado = true;
    return elemento.clave;
  }

  String anadirRecuento() {
    final elemento = ElementoPaso(
      clave: _nuevaClave(),
      // Los valores de partida son los de un recuento de protoplastos en
      // Neubauer: lo más habitual, y así el paso nace ya calculando
      paso: const PasoRecuento(
        titulo: 'Contar los protoplastos',
        densidadObjetivo: 250000,
      ),
    );
    _pasos.add(elemento);
    _modificado = true;
    return elemento.clave;
  }

  void reemplazar(String clave, Paso paso) {
    final indice = indiceDe(clave);
    if (indice < 0) return;
    _pasos[indice] = ElementoPaso(clave: clave, paso: paso);
    _modificado = true;
  }

  void eliminar(String clave) {
    _pasos.removeWhere((elemento) => elemento.clave == clave);
    _modificado = true;
  }

  /// Mueve un paso. Usa la misma convención que ReorderableListView: si se
  /// mueve hacia abajo, [hasta] cuenta el hueco que deja el propio paso.
  void mover(int desde, int hasta) {
    var destino = hasta;
    if (destino > desde) destino -= 1;
    if (destino == desde) return;
    final elemento = _pasos.removeAt(desde);
    _pasos.insert(destino, elemento);
    _modificado = true;
  }

  /// Lo que falta para poder guardar. Vacía si está todo bien.
  List<String> problemas() {
    final lista = <String>[];
    if (_nombre.trim().isEmpty) lista.add('El protocolo necesita un nombre.');
    if (_pasos.isEmpty) lista.add('Añade al menos un paso.');

    for (var i = 0; i < _pasos.length; i++) {
      final paso = _pasos[i].paso;
      final numero = i + 1;
      if (paso.titulo.trim().isEmpty) lista.add('Paso $numero: falta el título.');
      if (paso is PasoInstrucciones && paso.texto.trim().isEmpty) {
        lista.add('Paso $numero: falta el texto.');
      }
      final temporizador = paso.temporizador;
      if (temporizador != null && temporizador.duracion <= Duration.zero) {
        lista.add('Paso $numero: el temporizador tiene que durar más de 0 segundos.');
      }
      final espera = paso.espera;
      if (espera != null && espera.duracion <= Duration.zero) {
        lista.add('Paso $numero: la espera tiene que durar más de 0.');
      }
      if (paso.temporizador != null && espera != null) {
        // Son cosas distintas: el temporizador cuenta minutos con la app
        // abierta; la espera aparca el protocolo días y te avisa otro día
        lista.add('Paso $numero: no puede tener temporizador y espera a la vez.');
      }
      final alerta = paso.alerta;
      if (alerta != null && alerta.mensaje.trim().isEmpty) {
        lista.add('Paso $numero: la alerta no tiene mensaje.');
      }
      final repeticion = paso.repeticion;
      if (repeticion != null) {
        if (repeticion.veces < 2) lista.add('Paso $numero: para repetir, al menos 2 veces.');
        if (repeticion.nombre.trim().isEmpty) {
          lista.add('Paso $numero: ponle nombre a cada repetición (por ejemplo, "Lavado").');
        }
      }
      // Cada tipo de paso con cálculo sabe qué le falta
      final problemasDelPaso = switch (paso) {
        PasoCalculo p => p.problemas(),
        PasoSolucion p => p.problemas(),
        PasoRecuento p => p.problemas(),
        PasoInstrucciones p => p.problemas(),
      };
      for (final problema in problemasDelPaso) {
        lista.add('Paso $numero: $problema');
      }
    }

    // Solo el mastermix está limitado: sus tipos de tubo definen la tabla de
    // muestras, y una ejecución tiene UNA tabla. Soluciones, todas las que se quiera.
    final pasosCalculo = _pasos.where((elemento) => elemento.paso is PasoCalculo).length;
    if (pasosCalculo > 1) {
      lista.add('Por ahora, un protocolo solo puede tener un paso de cálculo de reactivos.');
    }
    return lista;
  }

  /// Crea el protocolo para guardar: V.1 si es nuevo, o la versión siguiente.
  Protocolo construir() {
    final pasos = [for (final elemento in _pasos) elemento.paso];
    final nombre = _nombre.trim();
    final base = original;

    if (base == null) {
      final ahora = DateTime.now();
      return Protocolo(
        id: 'p-${ahora.microsecondsSinceEpoch}', // único en este dispositivo
        nombre: nombre,
        version: 1,
        creado: ahora,
        pasos: pasos,
      );
    }
    return base.nuevaVersion(nombre: nombre, pasos: pasos);
  }
}
