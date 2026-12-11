// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:math';

import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/paso.dart';

/// Clave de la fila del agua del mastermix. No choca con ningún reactivo:
/// la validación no deja llamar "Agua" a un reactivo (lección 14).
const claveAgua = 'Agua';

/// Lo que se va marcando al pipetear en un paso: los reactivos y lo que
/// completa (el agua del mastermix, el disolvente de un tampón). Lo que no
/// se pipetea (volumen 0) no aparece: no tendría sentido marcarlo.
List<String> filasParaMarcar(Paso paso, {required List<Muestra> muestras}) => switch (paso) {
      PasoCalculo p => [
          for (final reactivo in p.reactivos) reactivo.nombre,
          if ((p.calcular(muestras).volumenesTotales[claveAgua] ?? 0) > 1e-9) claveAgua,
        ],
      PasoSolucion p => [
          for (final componente in p.componentes) componente.nombre,
          if (p.calcular(muestras: max(1, muestras.length)).volumenDisolvente > 1e-9) p.disolvente,
        ],
      PasoInstrucciones p => [for (final casilla in p.casillas) casilla.trim()],
  // En un recuento no se añade nada a ningún tubo: nada que marcar
  PasoRecuento() => const [],
    };
