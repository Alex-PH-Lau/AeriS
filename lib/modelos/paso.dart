// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/json.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/modelos/solucion.dart';

/// Una espera de días o semanas: "60 días en oscuridad", "subcultivar a los
/// 14 días". No es un temporizador: nadie mira una cuenta atrás de 60 días y
/// la app no va a estar abierta. Lo que hace es **aparcar la ejecución** con
/// una fecha de vuelta, y de esa fecha salen el aviso y la agenda.
class Espera {
  final Duration duracion;
  const Espera(this.duracion);

  /// Los días enteros, que es como se escriben estos protocolos.
  int get dias => duracion.inDays;

  /// "14 días", "6 semanas", "16 horas".
  String get etiqueta {
    if (duracion.inHours < 24) {
      final horas = duracion.inHours;
      return '$horas ${horas == 1 ? 'hora' : 'horas'}';
    }
    final dias = duracion.inDays;
    if (dias % 7 == 0 && dias >= 14) {
      final semanas = dias ~/ 7;
      return '$semanas semanas';
    }
    return '$dias ${dias == 1 ? 'día' : 'días'}';
  }

  /// Cuándo hay que volver, contando desde que se termina el paso. Se cuenta
  /// desde el momento real, no desde que empezó el protocolo: si la digestión
  /// se alargó dos horas, los 14 días corren desde que acabó de verdad.
  DateTime vueltaDesde(DateTime fin) => fin.add(duracion);

  Map<String, dynamic> toJson() => {'segundos': duracion.inSeconds};

  factory Espera.fromJson(Map<String, dynamic> json) =>
      Espera(Duration(seconds: json['segundos'] as int));
}

class Temporizador {
  final Duration duracion;
  const Temporizador(this.duracion);

  Map<String, dynamic> toJson() => {'segundos': duracion.inSeconds};

  factory Temporizador.fromJson(Map<String, dynamic> json) =>
      Temporizador(Duration(seconds: json['segundos'] as int));
}

class Alerta {
  final String mensaje;
  const Alerta(this.mensaje);

  Map<String, dynamic> toJson() => {'mensaje': mensaje};

  factory Alerta.fromJson(Map<String, dynamic> json) => Alerta(json['mensaje'] as String);
}

/// "Lavar tres veces": el paso se hace [veces] veces y cada una se marca al
/// ejecutar. [nombre] es cómo se llama cada vez: "Lavado", "Centrifugación"…
class Repeticion {
  final int veces;
  final String nombre;

  const Repeticion(this.veces, {this.nombre = 'Repetición'});

  Map<String, dynamic> toJson() => {'veces': veces, 'nombre': nombre};

  factory Repeticion.fromJson(Map<String, dynamic> json) =>
      Repeticion(json['veces'] as int, nombre: json['nombre'] as String? ?? 'Repetición');
}

sealed class Paso {
  final String titulo;
  final Temporizador? temporizador; // como máximo uno
  final Alerta? alerta; // como máximo una
  final Repeticion? repeticion; // null = se hace una vez
  final Espera? espera; // null = se sigue al momento

  const Paso({
    required this.titulo,
    this.temporizador,
    this.alerta,
    this.repeticion,
    this.espera,
  });

  /// Cada tipo de paso sabe convertirse en JSON. El campo 'tipo' dice cuál es.
  Map<String, dynamic> toJson();

  /// Mira el campo 'tipo' y crea el paso concreto que corresponde.
  factory Paso.fromJson(Map<String, dynamic> json) {
    final tipo = json['tipo'];
    return switch (tipo) {
      'instrucciones' => PasoInstrucciones.fromJson(json),
      'calculo' => PasoCalculo.fromJson(json),
      'solucion' => PasoSolucion.fromJson(json), // formato 3
      'recuento' => PasoRecuento.fromJson(json), // formato 5
      _ => throw FormatException('Tipo de paso desconocido: $tipo'),
    };
  }

  /// Campos comunes a todos los pasos.
  Map<String, dynamic> _comunesJson() {
    final temporizador = this.temporizador;
    final alerta = this.alerta;
    final repeticion = this.repeticion;
    // En una variable local, como los demás: a un campo que puede ser null
    // Dart no le descarta el null dentro del if
    final espera = this.espera;
    return {
      'titulo': titulo,
      if (temporizador != null) 'temporizador': temporizador.toJson(),
      if (alerta != null) 'alerta': alerta.toJson(),
      // Campo nuevo y OPCIONAL: una AeriS antigua lo ignora y el paso sigue
      // funcionando (sin las casillas). Por eso no hace falta subir el formato.
      if (repeticion != null) 'repeticion': repeticion.toJson(),
      // La espera SÍ sube el formato (lección 37): una AeriS antigua la
      // ignoraría y seguiría al paso siguiente el mismo día
      if (espera != null) 'espera': espera.toJson(),
    };
  }

  static Temporizador? _leerTemporizador(Map<String, dynamic> json) {
    final datos = json['temporizador'] as Map<String, dynamic>?;
    return datos == null ? null : Temporizador.fromJson(datos);
  }

  static Espera? _leerEspera(Map<String, dynamic> json) {
    final datos = json['espera'] as Map<String, dynamic>?;
    return datos == null ? null : Espera.fromJson(datos);
  }

  static Repeticion? _leerRepeticion(Map<String, dynamic> json) {
    final datos = json['repeticion'] as Map<String, dynamic>?;
    return datos == null ? null : Repeticion.fromJson(datos);
  }

  static Alerta? _leerAlerta(Map<String, dynamic> json) {
    final datos = json['alerta'] as Map<String, dynamic>?;
    return datos == null ? null : Alerta.fromJson(datos);
  }
}

class PasoInstrucciones extends Paso {
  final String texto; // Markdown

  /// Cosas que ir tachando mientras se hace el paso: los reactivos que hay
  /// que sacar de la nevera, el material a esterilizar, los controles a
  /// montar. Vacía = el paso es solo texto.
  final List<String> casillas;

  const PasoInstrucciones({
    required super.titulo,
    required this.texto,
    this.casillas = const [],
    super.temporizador,
    super.alerta,
    super.repeticion,
    super.espera,
  });

  /// Lo que falta para que el paso valga.
  List<String> problemas() {
    final lista = <String>[];
    final vistas = <String>{};
    for (var i = 0; i < casillas.length; i++) {
      final texto = casillas[i].trim();
      if (texto.isEmpty) {
        lista.add('Casilla ${i + 1}: falta el texto.');
      } else if (!vistas.add(texto.toLowerCase())) {
        // Lo marcado se guarda por su texto: dos iguales serían la misma
        lista.add('Casilla ${i + 1}: "$texto" está repetida.');
      }
    }
    return lista;
  }

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'instrucciones',
        ..._comunesJson(),
        'texto': texto,
        if (casillas.isNotEmpty) 'casillas': casillas,
      };

  /// Copia con cambios. Como `null` ya significa "no cambiar", para QUITAR
  /// el temporizador o la alerta hacen falta los parámetros sinTemporizador y sinAlerta.
  PasoInstrucciones copiar({
    String? titulo,
    String? texto,
    List<String>? casillas,
    Temporizador? temporizador,
    Alerta? alerta,
    Repeticion? repeticion,
    Espera? espera,
    bool sinTemporizador = false,
    bool sinAlerta = false,
    bool sinRepeticion = false,
    bool sinEspera = false,
  }) {
    return PasoInstrucciones(
      titulo: titulo ?? this.titulo,
      texto: texto ?? this.texto,
      casillas: casillas ?? this.casillas,
      temporizador: sinTemporizador ? null : (temporizador ?? this.temporizador),
      alerta: sinAlerta ? null : (alerta ?? this.alerta),
      repeticion: sinRepeticion ? null : (repeticion ?? this.repeticion),
      espera: sinEspera ? null : (espera ?? this.espera),
    );
  }

  factory PasoInstrucciones.fromJson(Map<String, dynamic> json) => PasoInstrucciones(
        titulo: json['titulo'] as String,
        texto: json['texto'] as String,
        casillas: switch (json['casillas']) {
          final List lista => [for (final casilla in lista) casilla as String],
          _ => const [], // protocolos de antes de la lección 36
        },
        temporizador: Paso._leerTemporizador(json),
        alerta: Paso._leerAlerta(json),
        repeticion: Paso._leerRepeticion(json),
        espera: Paso._leerEspera(json),
      );
}

class PasoCalculo extends Paso {
  final double volumenReaccion; // µL por tubo
  final double volumenMolde; // hueco para DNA + agua en cada tubo (µL)
  final double margen; // 1.1 = +10 %
  final ModoMolde modo;
  final double? ngObjetivo; // ng de DNA por reacción (modo normalizado)
  final double volumenMinimo; // µL mínimos que se pueden pipetear con precisión
  final List<Reactivo> reactivos;
  final List<TipoTubo> tiposTubo;
  final List<ParametroEntrada> parametros; // datos de la ejecución: lotes, equipo…

  static const factoresDilucion = [2, 5, 10, 20, 50, 100];

  // Margen para comparar decimales sin que un 0.9999999 cuente como menor que 1
  static const _tolerancia = 1e-9;

  const PasoCalculo({
    required super.titulo,
    required this.volumenReaccion,
    required this.volumenMolde,
    this.margen = 1.1,
    this.modo = ModoMolde.normalizado,
    this.ngObjetivo,
    this.volumenMinimo = 1.0,
    required this.reactivos,
    required this.tiposTubo,
    this.parametros = const [],
    super.temporizador,
    super.alerta,
    super.repeticion,
    super.espera,
  });

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'calculo',
        ..._comunesJson(),
        'volumenReaccion': volumenReaccion,
        'volumenMolde': volumenMolde,
        'margen': margen,
        'modo': modo.name,
        if (ngObjetivo != null) 'ngObjetivo': ngObjetivo,
        'volumenMinimo': volumenMinimo,
        'reactivos': [for (final reactivo in reactivos) reactivo.toJson()],
        'tiposTubo': [for (final tipo in tiposTubo) tipo.toJson()],
        'parametros': [for (final parametro in parametros) parametro.toJson()],
      };

  factory PasoCalculo.fromJson(Map<String, dynamic> json) => PasoCalculo(
        titulo: json['titulo'] as String,
        volumenReaccion: leerDouble(json['volumenReaccion']),
        volumenMolde: leerDouble(json['volumenMolde']),
        margen: leerDoubleOpcional(json['margen']) ?? 1.1,
        modo: ModoMolde.values.byName(json['modo'] as String? ?? 'normalizado'),
        ngObjetivo: leerDoubleOpcional(json['ngObjetivo']),
        volumenMinimo: leerDoubleOpcional(json['volumenMinimo']) ?? 1.0,
        reactivos: leerLista(json['reactivos'], Reactivo.fromJson),
        tiposTubo: leerLista(json['tiposTubo'], TipoTubo.fromJson),
        parametros: leerLista(json['parametros'], ParametroEntrada.fromJson),
        temporizador: Paso._leerTemporizador(json),
        alerta: Paso._leerAlerta(json),
        repeticion: Paso._leerRepeticion(json),
        espera: Paso._leerEspera(json),
      );

  /// Copia con cambios (ver [PasoInstrucciones.copiar] para los parámetros sin…).
  PasoCalculo copiar({
    String? titulo,
    double? volumenReaccion,
    double? volumenMolde,
    double? margen,
    ModoMolde? modo,
    double? ngObjetivo,
    double? volumenMinimo,
    List<Reactivo>? reactivos,
    List<TipoTubo>? tiposTubo,
    List<ParametroEntrada>? parametros,
    Temporizador? temporizador,
    Alerta? alerta,
    Repeticion? repeticion,
    Espera? espera,
    bool sinTemporizador = false,
    bool sinAlerta = false,
    bool sinRepeticion = false,
    bool sinEspera = false,
  }) {
    return PasoCalculo(
      titulo: titulo ?? this.titulo,
      volumenReaccion: volumenReaccion ?? this.volumenReaccion,
      volumenMolde: volumenMolde ?? this.volumenMolde,
      margen: margen ?? this.margen,
      modo: modo ?? this.modo,
      ngObjetivo: ngObjetivo ?? this.ngObjetivo,
      volumenMinimo: volumenMinimo ?? this.volumenMinimo,
      reactivos: reactivos ?? this.reactivos,
      tiposTubo: tiposTubo ?? this.tiposTubo,
      parametros: parametros ?? this.parametros,
      temporizador: sinTemporizador ? null : (temporizador ?? this.temporizador),
      alerta: sinAlerta ? null : (alerta ?? this.alerta),
      repeticion: sinRepeticion ? null : (repeticion ?? this.repeticion),
      espera: sinEspera ? null : (espera ?? this.espera),
    );
  }

  /// Lo que está mal configurado en este paso. Vacía si está todo bien.
  List<String> problemas() {
    final lista = <String>[];

    // ---------- Volúmenes ----------
    if (volumenReaccion <= 0) {
      lista.add('El volumen de reacción tiene que ser mayor que 0.');
    }
    if (volumenMolde <= 0) {
      lista.add(modo == ModoMolde.normalizado
          ? 'El hueco para DNA + agua tiene que ser mayor que 0.'
          : 'El volumen de DNA por tubo tiene que ser mayor que 0.');
    }
    if (margen < 1) lista.add('El margen no puede ser negativo.');
    if (modo == ModoMolde.normalizado) {
      final ng = ngObjetivo;
      if (ng == null || ng <= 0) lista.add('Indica los ng de DNA por reacción.');
      if (volumenMinimo <= 0) {
        lista.add('El volumen mínimo pipeteable tiene que ser mayor que 0.');
      } else if (volumenMinimo > volumenMolde + _tolerancia) {
        lista.add('El volumen mínimo pipeteable no puede ser mayor que el hueco.');
      }
    }

    // ---------- Reactivos ----------
    if (reactivos.isEmpty) lista.add('Añade al menos un reactivo.');
    final nombresReactivos = <String>{};
    for (final reactivo in reactivos) {
      final nombre = reactivo.nombre.trim();
      if (nombre.isEmpty) {
        lista.add('Hay un reactivo sin nombre.');
        continue;
      }
      if (nombre.toLowerCase() == 'agua') {
        lista.add('"Agua" no puede ser un reactivo: AeriS la calcula sola.');
      }
      if (!nombresReactivos.add(nombre.toLowerCase())) {
        lista.add('El reactivo "$nombre" está repetido.');
      }
      if (reactivo.volPorReaccion <= 0) {
        lista.add('El reactivo "$nombre" necesita un volumen mayor que 0.');
      }
    }
    if (volumenReaccion - sumaReactivos - volumenMolde < -_tolerancia) {
      lista.add('Los reactivos y el hueco suman más que el volumen de reacción.');
    }

    // ---------- Tipos de tubo ----------
    if (!tiposTubo.any((tipo) => tipo.filasLibres)) {
      lista.add('Falta un tipo de tubo con DNA y sin cantidad fija (las muestras).');
    }
    final nombresTubos = <String>{};
    for (final tipo in tiposTubo) {
      final nombre = tipo.nombre.trim();
      if (nombre.isEmpty) {
        lista.add('Hay un tipo de tubo sin nombre.');
        continue;
      }
      if (!nombresTubos.add(nombre.toLowerCase())) {
        lista.add('El tipo de tubo "$nombre" está repetido.');
      }
      final cantidad = tipo.cantidadFija;
      if (cantidad != null && cantidad <= 0) {
        lista.add('"$nombre": la cantidad tiene que ser mayor que 0.');
      }
      if (!tipo.conDna) {
        if (cantidad == null) lista.add('"$nombre": indica cuántos tubos hay.');
        if (tipo.seAnade.trim().isEmpty) {
          lista.add('"$nombre": indica qué se añade en lugar de DNA.');
        }
      }
    }

    // ---------- Datos de la ejecución ----------
    for (final parametro in parametros) {
      if (parametro.nombre.trim().isEmpty) {
        lista.add('Hay un dato de la ejecución sin nombre.');
      }
    }
    return lista;
  }

  double get sumaReactivos {
    double suma = 0;
    for (final reactivo in reactivos) {
      suma += reactivo.volPorReaccion;
    }
    return suma;
  }

  /// Busca un tipo de tubo por su nombre. Devuelve null si no existe.
  TipoTubo? tipoTubo(String nombre) {
    for (final tipo in tiposTubo) {
      if (tipo.nombre == nombre) return tipo;
    }
    return null;
  }

  ResultadoMastermix calcular(List<Muestra> muestras) {
    // Tubos con DNA: uno por fila de la tabla. Tubos sin DNA: su cantidad fija.
    int totalTubos = muestras.length;
    for (final tipo in tiposTubo) {
      if (!tipo.conDna) totalTubos += tipo.cantidadFija ?? 0;
    }

    final factor = totalTubos * margen;
    final aguaPorTubo = volumenReaccion - sumaReactivos - volumenMolde;

    final volumenes = <String, double>{};
    for (final reactivo in reactivos) {
      volumenes[reactivo.nombre] = reactivo.volumenTotal(factor);
    }
    volumenes['Agua'] = aguaPorTubo * factor;

    final resultados = <ResultadoMuestra>[];
    for (final muestra in muestras) {
      resultados.add(calcularMuestra(muestra));
    }

    return ResultadoMastermix(
      totalTubos: totalTubos,
      factor: factor,
      aguaPorTubo: aguaPorTubo,
      volumenesTotales: volumenes,
      muestras: resultados,
    );
  }

  ResultadoMuestra calcularMuestra(Muestra muestra) {
    // Mismo volumen en todos: el hueco entero es DNA
    if (modo == ModoMolde.volumenFijo) {
      return ResultadoMuestra(
        muestra: muestra,
        estado: EstadoMuestra.correcta,
        volumenDna: volumenMolde,
        volumenAgua: 0,
      );
    }

    final concentracion = muestra.concentracion;
    final objetivo = ngObjetivo;
    if (concentracion == null || concentracion <= 0 || objetivo == null) {
      return ResultadoMuestra(
        muestra: muestra,
        estado: EstadoMuestra.sinConcentracion,
        volumenDna: 0,
        volumenAgua: 0,
      );
    }

    final volumen = objetivo / concentracion;

    // Poco concentrada: no cabe en el hueco → se usa el hueco entero (opción B)
    if (volumen > volumenMolde + _tolerancia) {
      return ResultadoMuestra(
        muestra: muestra,
        estado: EstadoMuestra.huecoCompleto,
        volumenDna: volumenMolde,
        volumenAgua: 0,
        ngReales: volumenMolde * concentracion,
      );
    }

    // Muy concentrada: menos del mínimo pipeteable → buscar una dilución
    if (volumen < volumenMinimo - _tolerancia) {
      for (final factorDilucion in factoresDilucion) {
        final volumenDiluido = volumen * factorDilucion;
        if (volumenDiluido >= volumenMinimo - _tolerancia &&
            volumenDiluido <= volumenMolde + _tolerancia) {
          return ResultadoMuestra(
            muestra: muestra,
            estado: EstadoMuestra.diluir,
            volumenDna: volumenDiluido,
            volumenAgua: volumenMolde - volumenDiluido,
            factorDilucion: factorDilucion,
          );
        }
      }
      // Ni con 1:100 basta
      return ResultadoMuestra(
        muestra: muestra,
        estado: EstadoMuestra.diluir,
        volumenDna: 0,
        volumenAgua: 0,
      );
    }

    return ResultadoMuestra(
      muestra: muestra,
      estado: EstadoMuestra.correcta,
      volumenDna: volumen,
      volumenAgua: volumenMolde - volumen,
    );
  }
}

// ---------------------------------------------------------------------------

/// Preparar una solución (un tampón, un medio…) a partir de soluciones madre.
/// Las cuentas están en solucion.dart; aquí solo los datos del paso.
class PasoSolucion extends Paso {
  final ModoVolumen modo;

  /// µL. Fijo: el total. Por muestra: lo que gasta cada muestra.
  final double volumen;

  /// Solo por muestra: extra por pérdidas (1.1 = +10 %) y volumen mínimo (µL).
  final double margen;
  final double? minimo;

  final List<Componente> componentes;

  /// Lo que completa hasta el volumen total: agua, otro tampón, Laemmli…
  final String disolvente;

  /// Solo en modo por cantidad: de qué se mide ("g" de tejido, "10⁶ células").
  final String unidadCantidad;

  const PasoSolucion({
    required super.titulo,
    this.modo = ModoVolumen.fijo,
    required this.volumen,
    this.margen = 1.1,
    this.minimo,
    required this.componentes,
    this.disolvente = 'ddH₂O',
    this.unidadCantidad = 'g',
    super.temporizador,
    super.alerta,
    super.repeticion,
    super.espera,
  });

  /// Clave con la que se guarda la cantidad medida al ejecutar. Lleva delante
  /// el título, igual que en el recuento, para no mezclar dos pasos.
  String get claveCantidad => '$titulo · Cantidad ($unidadCantidad)';

  /// Lo que hay que pipetear. [muestras] solo cuenta en modo por muestra, y
  /// [cantidad] solo en modo por cantidad; el fijo ignora los dos.
  ResultadoSolucion calcular({int muestras = 1, double cantidad = 1}) => calcularSolucion(
        componentes: componentes,
        modo: modo,
        volumen: volumen,
        margen: margen,
        minimo: minimo,
        muestras: muestras,
        cantidad: cantidad,
      );

  /// Lo que impide calcular. Vacía = todo bien. Igual que en PasoCalculo:
  /// la usan el editor (para avisar) y el borrador (para no dejar guardar).
  List<String> problemas() {
    final lista = <String>[];
    if (volumen <= 0) lista.add('El volumen tiene que ser mayor que 0.');
    if (modo == ModoVolumen.porCantidad && unidadCantidad.trim().isEmpty) {
      lista.add('Indica de qué se mide la cantidad (por ejemplo, g).');
    }
    if (modo != ModoVolumen.fijo) {
      if (margen < 1) lista.add('El margen no puede ser negativo.');
      final minimo = this.minimo;
      if (minimo != null && minimo <= 0) lista.add('El volumen mínimo tiene que ser mayor que 0.');
    }
    if (disolvente.trim().isEmpty) lista.add('Indica con qué se completa (por ejemplo, ddH₂O).');
    if (componentes.isEmpty) lista.add('Añade al menos un componente.');

    final vistos = <String>{};
    for (final componente in componentes) {
      final nombre = componente.nombre.trim();
      final etiqueta = nombre.isEmpty ? 'Un componente' : '"$nombre"';
      if (nombre.isEmpty) {
        lista.add('Todos los componentes necesitan un nombre.');
      } else if (!vistos.add(nombre.toLowerCase())) {
        lista.add('El componente "$nombre" está repetido.');
      }
      final stock = componente.stock;
      if (componente.final_.valor <= 0 || (stock != null && stock.valor <= 0)) {
        lista.add('$etiqueta: las concentraciones tienen que ser mayores que 0.');
      } else if (stock == null) {
        // Se pesa: hay que poder pasar la concentración final a gramos
        final unidad = componente.final_.unidad;
        final masaMolar = componente.masaMolar;
        if (!unidad.sePuedePesar) {
          lista.add(
            '$etiqueta: no se puede pesar en ${unidad.simbolo}. '
            'Usa g/L, % p/v o molaridad, o indica un stock.',
          );
        } else if (unidad.necesitaMasaMolar && masaMolar == null) {
          lista.add(
            '$etiqueta: para pesar en ${unidad.simbolo} hace falta la masa '
            'molar del compuesto.',
          );
        } else if (masaMolar != null && masaMolar <= 0) {
          lista.add('$etiqueta: la masa molar tiene que ser mayor que 0.');
        }
      } else if (stock.unidad.familia != componente.final_.unidad.familia) {
        lista.add(
          '$etiqueta: no se puede pasar de ${stock.unidad.simbolo} '
          'a ${componente.final_.unidad.simbolo} (hace falta la misma clase de unidad).',
        );
      } else if (componente.fraccion > 1 + 1e-9) {
        lista.add('$etiqueta: la concentración final es mayor que la del stock.');
      }
    }

    // Que todo quepa no depende de cuánto se prepare: las fracciones se suman
    // Los que se pesan no ocupan volumen, así que nunca estorban en esta suma
    final calculables = componentes.every(
      (c) => c.sePesa || (c.stock!.valor > 0 && c.stock!.unidad.familia == c.final_.unidad.familia),
    );
    if (calculables && componentes.isNotEmpty) {
      final suma = componentes.fold(0.0, (total, c) => total + c.fraccion);
      if (suma > 1 + 1e-9) {
        lista.add('Los componentes suman más que el volumen total: no queda sitio para el disolvente.');
      }
    }
    return lista;
  }

  PasoSolucion copiar({
    String? titulo,
    ModoVolumen? modo,
    double? volumen,
    double? margen,
    double? minimo,
    bool sinMinimo = false,
    List<Componente>? componentes,
    String? disolvente,
    String? unidadCantidad,
    Temporizador? temporizador,
    Alerta? alerta,
    Repeticion? repeticion,
    Espera? espera,
    bool sinTemporizador = false,
    bool sinAlerta = false,
    bool sinRepeticion = false,
    bool sinEspera = false,
  }) {
    return PasoSolucion(
      titulo: titulo ?? this.titulo,
      modo: modo ?? this.modo,
      volumen: volumen ?? this.volumen,
      margen: margen ?? this.margen,
      minimo: sinMinimo ? null : (minimo ?? this.minimo),
      componentes: componentes ?? this.componentes,
      disolvente: disolvente ?? this.disolvente,
      unidadCantidad: unidadCantidad ?? this.unidadCantidad,
      temporizador: sinTemporizador ? null : (temporizador ?? this.temporizador),
      alerta: sinAlerta ? null : (alerta ?? this.alerta),
      repeticion: sinRepeticion ? null : (repeticion ?? this.repeticion),
      espera: sinEspera ? null : (espera ?? this.espera),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'tipo': 'solucion',
        ..._comunesJson(),
        'modo': modo.name,
        'volumen': volumen,
        if (modo != ModoVolumen.fijo) 'margen': margen,
        if (minimo != null) 'minimo': minimo,
        'componentes': [for (final componente in componentes) componente.toJson()],
        'disolvente': disolvente,
        if (modo == ModoVolumen.porCantidad) 'unidadCantidad': unidadCantidad,
      };

  factory PasoSolucion.fromJson(Map<String, dynamic> json) => PasoSolucion(
        titulo: json['titulo'] as String,
        modo: ModoVolumen.values.byName(json['modo'] as String),
        volumen: leerDouble(json['volumen']),
        margen: leerDoubleOpcional(json['margen']) ?? 1.1,
        minimo: leerDoubleOpcional(json['minimo']),
        componentes: leerLista(json['componentes'], Componente.fromJson),
        disolvente: json['disolvente'] as String? ?? 'ddH₂O',
        unidadCantidad: json['unidadCantidad'] as String? ?? 'g',
        temporizador: Paso._leerTemporizador(json),
        alerta: Paso._leerAlerta(json),
        repeticion: Paso._leerRepeticion(json),
        espera: Paso._leerEspera(json),
      );
}

/// Más cuadros que esto no tiene sentido: la cuadrícula de una Neubauer tiene
/// 9 cuadros grandes y 25 medianos en la zona central, y una Fuchs-Rosenthal
/// tiene 16. Además, cada cuadro es una casilla que hay que teclear a mano.
const maxCuadrosRecuento = 25;

/// Contar protoplastos (o cualquier célula) en la cámara y ajustar la
/// suspensión a la densidad que pide el protocolo.
///
/// Lo que se configura aquí es la cámara y el objetivo; lo que se cuenta se
/// introduce al ejecutar, y queda apuntado en el cuaderno.
class PasoRecuento extends Paso {
  /// µL que cabe en un cuadro de la cámara. Neubauer, cuadro grande:
  /// 1 × 1 × 0,1 mm = 0,1 µL. Fuchs-Rosenthal: 3,2 mm² × 0,2 mm = 0,64 µL.
  final double volumenCuadro;

  /// Cuántos cuadros se cuentan (de los que se hace la media).
  final int cuadros;

  /// Volumen en el que está la suspensión al contarla. Es un valor de partida:
  /// al ejecutar se puede cambiar.
  final double volumenSuspension;

  /// Densidad que pide el protocolo, en células/mL. null = solo contar.
  final double? densidadObjetivo;

  /// Con qué se diluye hasta la densidad objetivo.
  final String disolvente;

  /// Si se añade disolvente o se centrifuga y se resuspende.
  final ModoAjuste ajuste;

  /// µL de cada alícuota (una transfección, un pocillo…). null = no se reparte.
  final double? volumenAlicuota;

  const PasoRecuento({
    required super.titulo,
    this.volumenCuadro = 0.1,
    this.cuadros = 4,
    this.volumenSuspension = 1000,
    this.densidadObjetivo,
    this.disolvente = 'MMG',
    this.ajuste = ModoAjuste.diluir,
    this.volumenAlicuota,
    super.temporizador,
    super.alerta,
    super.repeticion,
    super.espera,
  });

  /// Claves con las que se guardan los datos del recuento en la ejecución.
  /// Llevan delante el título del paso para que un protocolo que cuenta dos
  /// veces no mezcle los dos recuentos.
  String claveCuadro(int indice) => '$titulo · Cuadro ${indice + 1}';
  String get claveDilucion => '$titulo · Dilución';
  String get claveVolumen => '$titulo · Volumen de la suspensión (µL)';

  ResultadoRecuento calcular({
    required List<double> cuentas,
    double dilucion = 1,
    double? volumenSuspension,
  }) =>
      calcularRecuento(
        cuentas: cuentas,
        volumenCuadro: volumenCuadro,
        dilucion: dilucion,
        volumenSuspension: volumenSuspension ?? this.volumenSuspension,
        densidadObjetivo: densidadObjetivo,
        volumenAlicuota: volumenAlicuota,
      );

  List<String> problemas() {
    final lista = <String>[];
    if (volumenCuadro <= 0) lista.add('El volumen del cuadro tiene que ser mayor que 0.');
    if (cuadros < 1) {
      lista.add('Hay que contar al menos un cuadro.');
    } else if (cuadros > maxCuadrosRecuento) {
      lista.add('El número de cuadros es superior a $maxCuadrosRecuento: '
          'ninguna cámara de recuento tiene tantos cuadros que contar.');
    }
    if (volumenSuspension <= 0) lista.add('El volumen de la suspensión tiene que ser mayor que 0.');
    final densidad = densidadObjetivo;
    if (densidad != null) {
      if (densidad <= 0) lista.add('La densidad objetivo tiene que ser mayor que 0.');
      if (disolvente.trim().isEmpty) lista.add('Indica con qué se diluye (por ejemplo, MMG).');
    }
    final alicuota = volumenAlicuota;
    if (alicuota != null) {
      if (alicuota <= 0) lista.add('El volumen de la alícuota tiene que ser mayor que 0.');
      if (densidad == null) {
        lista.add('Para repartir en alícuotas hace falta una densidad objetivo.');
      }
    }
    return lista;
  }

  PasoRecuento copiar({
    String? titulo,
    double? volumenCuadro,
    int? cuadros,
    double? volumenSuspension,
    double? densidadObjetivo,
    bool sinDensidad = false,
    String? disolvente,
    ModoAjuste? ajuste,
    double? volumenAlicuota,
    bool sinAlicuota = false,
    Temporizador? temporizador,
    Alerta? alerta,
    Repeticion? repeticion,
    Espera? espera,
    bool sinTemporizador = false,
    bool sinAlerta = false,
    bool sinRepeticion = false,
    bool sinEspera = false,
  }) {
    return PasoRecuento(
      titulo: titulo ?? this.titulo,
      volumenCuadro: volumenCuadro ?? this.volumenCuadro,
      cuadros: cuadros ?? this.cuadros,
      volumenSuspension: volumenSuspension ?? this.volumenSuspension,
      densidadObjetivo: sinDensidad ? null : (densidadObjetivo ?? this.densidadObjetivo),
      disolvente: disolvente ?? this.disolvente,
      ajuste: ajuste ?? this.ajuste,
      volumenAlicuota: sinAlicuota ? null : (volumenAlicuota ?? this.volumenAlicuota),
      temporizador: sinTemporizador ? null : (temporizador ?? this.temporizador),
      alerta: sinAlerta ? null : (alerta ?? this.alerta),
      repeticion: sinRepeticion ? null : (repeticion ?? this.repeticion),
      espera: sinEspera ? null : (espera ?? this.espera),
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final densidad = densidadObjetivo;
    final alicuota = volumenAlicuota;
    return {
      'tipo': 'recuento',
      ..._comunesJson(),
      'volumenCuadro': volumenCuadro,
      'cuadros': cuadros,
      'volumenSuspension': volumenSuspension,
      if (densidad != null) 'densidadObjetivo': densidad,
      'disolvente': disolvente,
      if (ajuste != ModoAjuste.diluir) 'ajuste': ajuste.name,
      if (alicuota != null) 'volumenAlicuota': alicuota,
    };
  }

  factory PasoRecuento.fromJson(Map<String, dynamic> json) => PasoRecuento(
        titulo: json['titulo'] as String,
        volumenCuadro: leerDoubleOpcional(json['volumenCuadro']) ?? 0.1,
        cuadros: json['cuadros'] as int? ?? 4,
        volumenSuspension: leerDoubleOpcional(json['volumenSuspension']) ?? 1000,
        densidadObjetivo: leerDoubleOpcional(json['densidadObjetivo']),
        disolvente: json['disolvente'] as String? ?? 'MMG',
        ajuste: switch (json['ajuste']) {
          'resuspender' => ModoAjuste.resuspender,
          _ => ModoAjuste.diluir,
        },
        volumenAlicuota: leerDoubleOpcional(json['volumenAlicuota']),
        temporizador: Paso._leerTemporizador(json),
        alerta: Paso._leerAlerta(json),
        repeticion: Paso._leerRepeticion(json),
        espera: Paso._leerEspera(json),
      );
}
