// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:aeris/modelos/calculo.dart';
import 'package:aeris/modelos/cuenta_atras.dart';
import 'package:aeris/modelos/ejecucion.dart';
import 'package:aeris/modelos/marcar.dart';
import 'package:aeris/modelos/entradas.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/pantallas/muestras.dart';
import 'package:aeris/pantallas/widgets/vista_repeticiones.dart';
import 'package:aeris/pantallas/widgets/vista_solucion.dart';
import 'package:aeris/pantallas/widgets/texto_formato.dart';
import 'package:aeris/pantallas/widgets/avisos.dart';
import 'package:aeris/pantallas/widgets/lista_para_marcar.dart';
import 'package:aeris/pantallas/widgets/vista_calculo.dart';
import 'package:aeris/pantallas/widgets/vista_recuento.dart';
import 'package:aeris/pantallas/widgets/vista_temporizador.dart';
import 'package:aeris/servicios/almacen.dart';
import 'package:aeris/servicios/avisos.dart';
import 'package:aeris/pantallas/widgets/papel.dart';
import 'package:aeris/tema.dart';

class PantallaEjecucion extends StatefulWidget {
  final Protocolo protocolo;
  final EntradaCuaderno? continuar; // si se reanuda una ejecución "En proceso"

  const PantallaEjecucion({super.key, required this.protocolo, this.continuar});

  @override
  State<PantallaEjecucion> createState() => _PantallaEjecucionState();
}

class _PantallaEjecucionState extends State<PantallaEjecucion> {
  int pasoActual = 0;

  // Datos introducidos durante esta ejecución. Viven aquí, y no en cada paso,
  // para no perderlos al ir atrás y adelante.
  final Map<String, String> valores = {}; // 'Lote de la Taq' → 'A123'
  List<Muestra> muestras = [];
  int _contadorMuestras = 0; // para dar un id único a cada fila nueva
  final Map<int, int> repeticiones = {}; // índice del paso → veces marcadas
  final Map<int, Set<String>> marcados = {}; // índice del paso → reactivos añadidos

  // La página del cuaderno de esta ejecución y su id en la base de datos
  late Ejecucion _ejecucion;
  late final Future<int> _idEjecucion;

  // Temporizadores y alertas
  final Map<int, CuentaAtras> cuentas = {}; // índice del paso → su cuenta atrás
  final Set<int> alertasVistas = {}; // pasos cuya alerta ya se ha confirmado
  final Set<int> finesAvisados = {}; // temporizadores cuyo fin ya se ha avisado
  Timer? _tic; // despierta la pantalla cada segundo

  @override
  void initState() {
    super.initState();
    final pasos = widget.protocolo.pasos;
    final anterior = widget.continuar;

    if (anterior != null) {
      // Reanudar: recuperar lo que se había guardado
      _ejecucion = anterior.ejecucion;
      _idEjecucion = Future.value(anterior.id);
      valores.addAll(anterior.ejecucion.valoresIntroducidos);
      muestras = List.of(anterior.ejecucion.muestras);
      repeticiones.addAll(anterior.ejecucion.repeticiones);
      // Copias modificables: lo que viene del modelo es inmutable
      for (final MapEntry(:key, :value) in anterior.ejecucion.marcados.entries) {
        marcados[key] = Set.of(value);
      }
      // Si estaba aparcada, vuelve a estar en marcha y se olvida la fecha
      if (anterior.ejecucion.estado == EstadoEjecucion.enEspera) {
        _ejecucion = _ejecucion.reanudar();
        avisos.cancelar(_avisoDeEspera(anterior.id)); // ya has vuelto
        _guardar();
      }
      pasoActual = min(anterior.ejecucion.pasoParaReanudar, pasos.length - 1);
      for (var i = 0; i < pasoActual; i++) {
        alertasVistas.add(i); // las alertas de los pasos ya hechos no se repiten
      }
    } else {
      // Empezar: crear la página del cuaderno
      _ejecucion = Ejecucion(
        protocoloId: widget.protocolo.id,
        protocoloVersion: widget.protocolo.version,
        inicio: DateTime.now(),
      );
      _idEjecucion = almacen.crearEjecucion(_ejecucion);
    }

    // La tabla de muestras empieza con los controles del primer paso de cálculo
    if (muestras.isEmpty) {
      for (final paso in pasos) {
        if (paso is PasoCalculo) {
          muestras = muestrasIniciales(paso);
          break;
        }
      }
    }

    // Una cuenta atrás por cada paso con temporizador
    for (var i = 0; i < pasos.length; i++) {
      final temporizador = pasos[i].temporizador;
      if (temporizador != null) cuentas[i] = CuentaAtras(temporizador.duracion);
    }

    _tic = Timer.periodic(const Duration(seconds: 1), (_) => _alTic());

    // Cuando la pantalla ya está dibujada: primero las muestras, si un tampón
    // las necesita desde el principio, y después la alerta del primer paso
    final empezarPidiendoMuestras = anterior == null && pedirMuestrasAlEmpezar(widget.protocolo);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (empezarPidiendoMuestras) await editarMuestras();
      if (mounted) await _alEntrarEnPaso(pasoActual);
    });
  }

  @override
  void dispose() {
    _tic?.cancel(); // sin esto, el Timer seguiría vivo tras cerrar la pantalla

    // Si se sale del protocolo, los avisos pendientes ya no tienen sentido
    for (final entrada in cuentas.entries) {
      if (entrada.value.enMarcha && !entrada.value.terminado) {
        avisos.cancelar(entrada.key);
      }
    }

    // Guardar lo escrito aunque no se haya avanzado de paso, para poder reanudar
    if (_ejecucion.estado == EstadoEjecucion.enProceso) {
      _ejecucion = _ejecucion.conDatos(
        valoresIntroducidos: Map.of(valores),
        muestras: List.of(muestras),
      );
      _guardar();
    }
    super.dispose();
  }

  // ---------- Cuaderno ----------

  Future<void> _guardar() async {
    final id = await _idEjecucion;
    await almacen.actualizarEjecucion(id, _ejecucion);
  }

  /// Apunta en el cuaderno que el paso actual se ha completado.
  void _registrarPasoActual() {
    _ejecucion = _ejecucion
        .conDatos(valoresIntroducidos: Map.of(valores), muestras: List.of(muestras))
        .completarPaso(pasoActual);
  }

  // ---------- Temporizadores ----------

  void _alTic() {
    // Solo trabajar si hay alguna cuenta corriendo cuyo fin no se ha avisado
    final hayActivas = cuentas.entries.any(
      (entrada) => entrada.value.enMarcha && !finesAvisados.contains(entrada.key),
    );
    if (!hayActivas) return;
    setState(() {}); // redibujar la cuenta atrás

    for (final entrada in cuentas.entries) {
      final indice = entrada.key;
      final cuenta = entrada.value;
      if (cuenta.enMarcha && cuenta.terminado && !finesAvisados.contains(indice)) {
        finesAvisados.add(indice);
        _avisarFin(indice);
      }
    }
  }

  Future<void> _avisarFin(int indice) async {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    await mostrarFinTemporizador(context, widget.protocolo.pasos[indice].titulo);
    // Ya lo has visto en la app: quitar la notificación de la bandeja
    await avisos.cancelar(indice);
  }

  void iniciarTemporizador(int indice) {
    setState(() => cuentas[indice]?.iniciar());
    _programarAviso(indice);
  }

  void pausarTemporizador(int indice) {
    setState(() => cuentas[indice]?.pausar());
    avisos.cancelar(indice); // al reanudar se programará con la nueva hora de fin
  }

  void reiniciarTemporizador(int indice) {
    setState(() {
      cuentas[indice]?.reiniciar();
      finesAvisados.remove(indice);
    });
    avisos.cancelar(indice);
  }

  /// Programa en el sistema la notificación para la hora de fin del temporizador.
  Future<void> _programarAviso(int indice) async {
    final fin = cuentas[indice]?.fin;
    if (fin == null) return;

    final permitido = await avisos.pedirPermiso();
    if (!permitido) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sin permiso de notificaciones: el temporizador solo avisará con AeriS abierta.',
          ),
        ),
      );
      return;
    }

    // Android 14+: sin "Alarmas y recordatorios" el aviso puede llegar tarde.
    // Se explica por qué hace falta ANTES de mandar al usuario a los ajustes:
    // un ajuste que se abre sin explicación parece sospechoso.
    if (await avisos.convienePedirAvisoExacto() && mounted) {
      final abrir = await _explicarAvisoExacto();
      if (abrir) await avisos.pedirAvisoExacto();
    }

    await avisos.programarFinTemporizador(
      id: indice,
      titulo: widget.protocolo.pasos[indice].titulo,
      fin: fin,
    );
  }

  Future<bool> _explicarAvisoExacto() async {
    final respuesta = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.alarm_on, size: Medida.iconoAviso),
        title: const Text('Avisos a la hora exacta'),
        content: const Text(
          'Para que el temporizador te avise justo a su hora aunque bloquees '
          'el móvil, Android necesita que actives el permiso «Alarmas y '
          'recordatorios» para AeriS.\n\n'
          'Sin él, el aviso puede llegar unos minutos tarde. Con AeriS abierta, '
          'el aviso de la pantalla sale siempre a su hora.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Abrir ajustes'),
          ),
        ],
      ),
    );
    return respuesta ?? false;
  }

  /// ¿Hay un temporizador corriendo en este paso que todavía no ha terminado?
  bool _temporizadorPendiente(int indice) {
    final cuenta = cuentas[indice];
    return cuenta != null && cuenta.enMarcha && !cuenta.terminado;
  }

  // ---------- Alertas ----------

  /// Muestra la alerta del paso la primera vez que se llega a él.
  Future<void> _alEntrarEnPaso(int indice) async {
    final alerta = widget.protocolo.pasos[indice].alerta;
    if (alerta == null || alertasVistas.contains(indice)) return;
    alertasVistas.add(indice);
    if (!mounted) return;
    await mostrarAlerta(context, alerta);
  }

  // ---------- Datos del paso de cálculo ----------

  void actualizarValor(String clave, String valor) {
    setState(() {
      valores[clave] = valor;
    });
  }

  // ---------- Repeticiones ----------

  void marcarRepeticiones(int indice, int hechas) {
    setState(() => repeticiones[indice] = hechas);
    // Al cuaderno en cada toque: si la app se cierra a mitad de los lavados,
    // al reanudar sabes cuántos llevabas
    _ejecucion = _ejecucion.conDatos(repeticiones: Map.of(repeticiones));
    _guardar();
  }

  /// ¿Faltan veces por marcar en este paso?
  bool _repeticionesPendientes(int indice) {
    final repeticion = widget.protocolo.pasos[indice].repeticion;
    return repeticion != null && (repeticiones[indice] ?? 0) < repeticion.veces;
  }

  // ---------- Reactivos añadidos ----------

  /// Marca o desmarca un reactivo del paso [indice].
  void marcarReactivo(int indice, String clave) {
    setState(() {
      final delPaso = marcados.putIfAbsent(indice, () => <String>{});
      if (!delPaso.remove(clave)) delPaso.add(clave);
    });
    // Igual que las repeticiones: si se cierra la app a mitad del mix,
    // al volver sabes qué tubos ya llevaban qué
    _ejecucion = _ejecucion.conDatos(
      marcados: {for (final e in marcados.entries) e.key: Set.of(e.value)},
    );
    _guardar();
  }

  /// Casillas del paso [indice] que aún no se han marcado.
  List<String> _reactivosSinMarcar(int indice) {
    final hechos = marcados[indice] ?? const <String>{};
    return [
      for (final clave in filasParaMarcar(widget.protocolo.pasos[indice], muestras: muestras))
        if (!hechos.contains(clave)) clave,
    ];
  }

  /// Abre "Muestras de hoy" y se queda con lo que devuelva.
  Future<void> editarMuestras() async {
    final nuevas = await Navigator.push<List<Muestra>>(
      context,
      MaterialPageRoute(
        builder: (context) => PantallaMuestras(
          muestras: List.of(muestras),
          tipoNuevas: tipoMuestrasNuevas(widget.protocolo),
        ),
      ),
    );
    if (nuevas == null || !mounted) return;
    setState(() => muestras = nuevas);
    // Al cuaderno enseguida: si la app se cierra, las muestras no se pierden
    _ejecucion = _ejecucion.conDatos(valoresIntroducidos: Map.of(valores), muestras: List.of(muestras));
    _guardar();
  }

  void anadirMuestra(String tipo) {
    setState(() {
      _contadorMuestras++;
      // Hora + contador: no choca con las filas de una ejecución reanudada
      final id = '${DateTime.now().microsecondsSinceEpoch}-$_contadorMuestras';
      muestras.add(Muestra(id: id, tipo: tipo));
    });
  }

  void actualizarMuestra(int indice, Muestra muestra) {
    setState(() {
      muestras[indice] = muestra;
    });
  }

  void eliminarMuestra(int indice) {
    setState(() {
      muestras.removeAt(indice);
    });
  }

  // ---------- Navegación entre pasos ----------

  /// ¿Se puede salir del paso actual? Los de cálculo necesitan datos válidos.
  bool get pasoActualCompleto {
    final paso = widget.protocolo.pasos[pasoActual];
    return switch (paso) {
      PasoInstrucciones() => true,
      PasoCalculo p => calculoCompleto(p, muestras, valores),
      // Un tampón por muestra sin muestras no se sabe cuánto es; y uno por
      // cantidad necesita que se haya medido algo
      PasoSolucion p => switch (p.modo) {
          ModoVolumen.fijo => true,
          ModoVolumen.porMuestra => muestras.isNotEmpty,
          ModoVolumen.porCantidad => (leerNumero(valores[p.claveCantidad]) ?? 0) > 0,
        },
      // Sin contar los cuadros no hay densidad que apuntar
      PasoRecuento p => recuentoCompleto(p, valores),
    };
  }

  Future<void> siguiente() async {
    // Seguros: no pasar del último paso ni avanzar con datos incompletos
    if (pasoActual >= widget.protocolo.numeroPasos - 1) return;
    if (!pasoActualCompleto) return;

    if (_temporizadorPendiente(pasoActual)) {
      final avanzar = await confirmarAvanceConTemporizador(context);
      if (!avanzar || !mounted) return;
    }
    // No bloquea (a veces se hace un lavado de menos a propósito), pero avisa.
    // Si el paso tiene espera, las vueltas las cuenta el aparcado (una por
    // cada vuelta del cultivo), así que preguntar aquí no tiene sentido
    final paso = widget.protocolo.pasos[pasoActual];
    final repeticion = paso.espera != null ? null : paso.repeticion;
    if (repeticion != null && _repeticionesPendientes(pasoActual)) {
      final avanzar = await confirmarAvanceConRepeticiones(
        context,
        repeticion: repeticion,
        hechas: repeticiones[pasoActual] ?? 0,
      );
      if (!avanzar || !mounted) return;
    }
    // Lo mismo con los reactivos: avisa, no bloquea
    final sinMarcar = _reactivosSinMarcar(pasoActual);
    if (sinMarcar.isNotEmpty) {
      final avanzar = await confirmarAvanceConCasillas(context, sinMarcar: sinMarcar);
      if (!avanzar || !mounted) return;
    }

    // Una espera aparca el protocolo aquí: la vuelta es otro día
    final espera = paso.espera;
    if (espera != null) {
      await _aparcar(espera);
      return;
    }

    _registrarPasoActual();
    _guardar();
    setState(() {
      pasoActual++;
    });
    await _alEntrarEnPaso(pasoActual);
  }

  /// Deja el protocolo en espera hasta la fecha que toque y sale de la
  /// pantalla. La cuenta sale de AHORA, que es cuando se ha terminado el paso
  /// de verdad, no de cuando empezó el protocolo.
  Future<void> _aparcar(Espera espera) async {
    final paso = widget.protocolo.pasos[pasoActual];
    final vueltas = paso.repeticion?.veces ?? 1;
    final hechas = (repeticiones[pasoActual] ?? 0) + 1;
    final ultima = hechas >= vueltas;

    final volverEl = espera.vueltaDesde(DateTime.now());

    // Si la espera se repite (los subcultivos), cada vuelta cuenta una
    if (paso.repeticion != null) {
      setState(() => repeticiones[pasoActual] = hechas);
      _ejecucion = _ejecucion.conDatos(repeticiones: Map.of(repeticiones));
    }
    // Solo se registra el paso cuando ya no quedan vueltas
    if (ultima) _registrarPasoActual();
    _ejecucion = _ejecucion
        .conDatos(valoresIntroducidos: Map.of(valores), muestras: List.of(muestras))
        .esperarHasta(volverEl);
    await _guardar();

    final id = await _idEjecucion;
    await avisos.programarFinTemporizador(
      id: _avisoDeEspera(id),
      titulo: '${widget.protocolo.nombre} · ${paso.titulo}',
      fin: volverEl,
    );

    if (!mounted) return;
    await mostrarEnEspera(
      context,
      volverEl: volverEl,
      titulo: paso.titulo,
      vuelta: paso.repeticion == null ? null : (hechas: hechas, de: vueltas),
    );
    if (mounted) Navigator.pop(context);
  }

  /// Id del aviso de la espera. Distinto del de los temporizadores del mismo
  /// protocolo, que usan el id de la ejecución tal cual.
  int _avisoDeEspera(int idEjecucion) => 900000 + idEjecucion;

  void anterior() {
    // Seguro: no bajar del primer paso
    if (pasoActual <= 0) return;
    setState(() {
      pasoActual--;
    });
  }

  Future<void> terminar() async {
    if (_temporizadorPendiente(pasoActual)) {
      final avanzar = await confirmarAvanceConTemporizador(context);
      if (!avanzar || !mounted) return;
    }

    _registrarPasoActual();
    _ejecucion = _ejecucion.terminar();
    await _guardar();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false, // no se cierra tocando fuera
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.check_circle, size: 64),
        title: const Text('¡Protocolo completado!'),
        content: Text(
          'Has terminado "${widget.protocolo.nombreCompleto}".',
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, Medida.botonPrincipal),
            ),
            onPressed: () => Navigator.pop(dialogContext), // 1er pop: cierra el diálogo
            child: const Text('Volver'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    Navigator.pop(context); // 2º pop: vuelve a la lista
  }

  // ---------- Pantalla ----------

  @override
  Widget build(BuildContext context) {
    final protocolo = widget.protocolo;
    final total = protocolo.numeroPasos;
    final paso = protocolo.pasos[pasoActual];
    final alerta = paso.alerta;
    final cuenta = cuentas[pasoActual];
    final esPrimero = pasoActual == 0;
    final esUltimo = pasoActual == total - 1;
    final puedeAvanzar = pasoActualCompleto;

    return Scaffold(
      appBar: AppBar(
        title: Text(protocolo.nombreCompleto),
        actions: [
          if (necesitaMuestras(protocolo))
            Padding(
              padding: const EdgeInsets.only(right: Espacio.pequeno),
              child: TextButton.icon(
                onPressed: editarMuestras,
                icon: const Icon(Icons.groups),
                label: Text('Muestras (${muestras.length})'),
              ),
            ),
        ],
      ),
      body: Papel(child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Espacio.grande),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Paso ${pasoActual + 1} de $total',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: Espacio.pequeno),
              LinearProgressIndicator(
                value: (pasoActual + 1) / total,
                minHeight: 12,
              ),
              const SizedBox(height: Espacio.extra),
              TituloSubrayado(paso.titulo),
              const SizedBox(height: Espacio.normal),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (alerta != null) ...[
                        RecordatorioAlerta(alerta: alerta),
                        const SizedBox(height: Espacio.normal),
                      ],
                      switch (paso) {
                        PasoInstrucciones p => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextoConFormato(texto: p.texto, estilo: EstiloTexto.paso),
                              if (p.casillas.isNotEmpty) ...[
                                const SizedBox(height: Espacio.grande),
                                ListaParaMarcar(
                                  marcados: marcados[pasoActual] ?? const {},
                                  onMarcar: (clave) => marcarReactivo(pasoActual, clave),
                                  filas: [
                                    for (final casilla in p.casillas)
                                      FilaReceta(
                                        clave: casilla.trim(),
                                        nombre: casilla.trim(),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        PasoCalculo p => VistaCalculo(
                            paso: p,
                            muestras: muestras,
                            valores: valores,
                            onCambioValor: actualizarValor,
                            onCambioMuestra: actualizarMuestra,
                            onAnadirMuestra: anadirMuestra,
                            onEliminarMuestra: eliminarMuestra,
                            marcados: marcados[pasoActual] ?? const {},
                            onMarcar: (clave) => marcarReactivo(pasoActual, clave),
                          ),
                        PasoRecuento p => VistaRecuento(
                            paso: p,
                            valores: valores,
                            onCambioValor: actualizarValor,
                          ),
                        PasoSolucion p => VistaSolucion(
                            paso: p,
                            // La misma lista que la tabla del mastermix: todas las filas
                            // (también los controles) son tubos que gastan tampón
                            muestras: muestras.length,
                            onAnadirMuestras: editarMuestras,
                            marcados: marcados[pasoActual] ?? const {},
                            onMarcar: (clave) => marcarReactivo(pasoActual, clave),
                            valores: valores,
                            onCambioValor: actualizarValor,
                          ),
                      },
                      if (paso.repeticion case final repeticion?) ...[
                        const SizedBox(height: Espacio.grande),
                        VistaRepeticiones(
                          repeticion: repeticion,
                          hechas: repeticiones[pasoActual] ?? 0,
                          onCambio: (hechas) => marcarRepeticiones(pasoActual, hechas),
                        ),
                      ],
                      if (cuenta != null) ...[
                        const SizedBox(height: Espacio.grande),
                        VistaTemporizador(
                          cuenta: cuenta,
                          onIniciar: () => iniciarTemporizador(pasoActual),
                          onPausar: () => pausarTemporizador(pasoActual),
                          onReiniciar: () => reiniciarTemporizador(pasoActual),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Espacio.grande),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: Medida.botonGrande,
                      child: OutlinedButton.icon(
                        onPressed: esPrimero ? null : anterior,
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Anterior'),
                      ),
                    ),
                  ),
                  const SizedBox(width: Espacio.normal),
                  Expanded(
                    child: SizedBox(
                      height: Medida.botonGrande,
                      child: FilledButton.icon(
                        onPressed: !puedeAvanzar
                            ? null
                            : (esUltimo ? terminar : siguiente),
                        icon: Icon(esUltimo ? Icons.check : Icons.arrow_forward),
                        label: Text(esUltimo ? 'Terminar' : 'Siguiente'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      )),
    );
  }
}
