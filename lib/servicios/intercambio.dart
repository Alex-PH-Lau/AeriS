// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

// Exportar e importar protocolos como archivos JSON para compartirlos.

import 'dart:convert';
import 'dart:typed_data';

import 'package:aeris/modelos/imagenes.dart';
import 'package:aeris/modelos/paso.dart';
import 'package:aeris/modelos/protocolo.dart';
import 'package:aeris/modelos/recuento.dart';
import 'package:aeris/modelos/solucion.dart';
import 'package:aeris/servicios/almacen.dart';

/// Versión más moderna del formato de archivo que esta app sabe leer y escribir.
///
/// - 1: el protocolo (o la copia) en JSON.
/// - 2: además, un mapa "imagenes" con las fotos de los pasos en base64.
/// - 3: además, pasos de tipo "solucion" (preparar tampones).
///
/// Al subir este número, la app tiene que seguir leyendo TODAS las anteriores:
/// hay archivos antiguos en correos y carpetas que no se van a actualizar.
const versionFormato = 11;

/// Se escribe la versión MÍNIMA que hace falta: un protocolo sin imágenes ni
/// soluciones sale como versión 1, y así lo puede abrir una AeriS antigua.
/// Una AeriS de formato 2 no conoce el paso "solucion": si le llegara un
/// archivo marcado como 2, fallaría con un error raro en vez de decir
/// "actualiza la app". Lo mismo con los componentes que se pesan: una AeriS
/// de formato 3 espera que todo componente tenga su "stock" (formato 4), y
/// ninguna anterior a la 5 conoce el paso "recuento" ni, antes de la 6, el
/// modo "por cantidad" de las soluciones, ni antes de la 7 la masa molar ni
/// el ajuste por resuspensión.
int formatoNecesario(
  Iterable<Protocolo> protocolos,
  Map<String, Uint8List> imagenes, {
  /// Solo para las copias de seguridad: una AeriS anterior a la 8 ignoraría
  /// las notas en silencio, y el cuaderno quedaría a medias sin avisar.
  bool conNotas = false,

  /// Igual con las citas de la agenda, que son de la 11.
  bool conCitas = false,
}) {
  final soluciones = [
    for (final protocolo in protocolos)
      for (final paso in protocolo.pasos)
        if (paso is PasoSolucion) paso,
  ];
  final recuentos = [
    for (final protocolo in protocolos)
      for (final paso in protocolo.pasos)
        if (paso is PasoRecuento) paso,
  ];

  // Cada cosa pide un mínimo y se queda el más alto de todos. OJO: esto antes
  // devolvía el primero que encontraba, y una copia con notas Y esperas salía
  // marcada como 8; una AeriS de la 8 la habría aceptado y se habría comido
  // las esperas en silencio.
  var minimo = imagenes.isEmpty ? 1 : 2;
  void pedir(bool condicion, int formato) {
    if (condicion && formato > minimo) minimo = formato;
  }

  pedir(soluciones.isNotEmpty, 3);
  pedir(soluciones.any((p) => p.componentes.any((c) => c.sePesa)), 4);
  pedir(recuentos.isNotEmpty, 5);
  // Un modo nuevo rompe a una AeriS antigua al leer el enum: formato 6
  pedir(soluciones.any((p) => p.modo == ModoVolumen.porCantidad), 6);
  // Pesar en molaridad y el ajuste por resuspensión son de la 7: una AeriS
  // anterior calcularía de menos o leería mal el enum
  pedir(
    soluciones.any((p) => p.componentes.any((c) => c.sePesa && c.final_.unidad.necesitaMasaMolar)) ||
        recuentos.any((p) => p.ajuste != ModoAjuste.diluir),
    7,
  );
  pedir(conNotas, 8);
  // Una AeriS anterior se dejaría las casillas sin avisar, y el paso parecería
  // completo cuando no lo está
  pedir(
    protocolos.any((p) => p.pasos.any(
          (paso) => paso is PasoInstrucciones && paso.casillas.isNotEmpty,
        )),
    9,
  );
  // La espera cambia lo que hace el protocolo: sin ella, una AeriS antigua
  // pasaría al paso siguiente el mismo día en vez de aparcarlo
  pedir(protocolos.any((p) => p.pasos.any((paso) => paso.espera != null)), 10);
  pedir(conCitas, 11);

  return minimo;
}

/// Imágenes → texto. JSON no admite bytes, así que se pasan a base64:
/// letras, números, + y /, unos 4 caracteres por cada 3 bytes.
Map<String, String> codificarImagenes(Map<String, Uint8List> imagenes) => {
      for (final par in imagenes.entries) par.key: base64Encode(par.value),
    };

/// Texto → imágenes. Un archivo de versión 1 no tiene el campo: mapa vacío.
Map<String, Uint8List> leerImagenes(Object? json) {
  if (json == null) return {};
  if (json is! Map<String, dynamic>) {
    throw const FormatException('Las imágenes del archivo están dañadas.');
  }
  try {
    return {for (final par in json.entries) par.key: base64Decode(par.value as String)};
  } on FormatException {
    throw const FormatException('Una de las imágenes del archivo está dañada.');
  } on TypeError {
    throw const FormatException('Una de las imágenes del archivo está dañada.');
  }
}

/// Busca en [almacen] las imágenes que usan [protocolos]. Las que no estén
/// (no debería pasar) simplemente no se incluyen.
Future<Map<String, Uint8List>> imagenesDe(Iterable<Protocolo> protocolos, Almacen almacen) async {
  final ids = {for (final protocolo in protocolos) ...imagenesDelProtocolo(protocolo)};
  final resultado = <String, Uint8List>{};
  for (final id in ids) {
    final datos = await almacen.imagen(id);
    if (datos != null) resultado[id] = datos;
  }
  return resultado;
}

/// Comprueba que el número de formato existe y que esta app lo entiende.
void comprobarFormato(Object? formato, {required String que}) {
  if (formato is! int) {
    throw const FormatException('Al archivo le falta la versión del formato.');
  }
  if (formato > versionFormato) {
    throw FormatException(
      '$que se creó con una versión más nueva de AeriS '
      '(formato $formato). Actualiza la app para abrirlo.',
    );
  }
}

// ---------------------------------------------------------------------------

/// Convierte un protocolo en el texto de un archivo .json listo para compartir.
/// [imagenes]: las que usa el protocolo (ver [imagenesDe]).
String exportarProtocolo(Protocolo protocolo, {Map<String, Uint8List> imagenes = const {}}) {
  const codificador = JsonEncoder.withIndent('  '); // con sangría: legible por personas
  return codificador.convert({
    'aplicacion': 'AeriS',
    'formato': formatoNecesario([protocolo], imagenes),
    'protocolo': protocolo.toJson(),
    if (imagenes.isNotEmpty) 'imagenes': codificarImagenes(imagenes),
  });
}

/// Lo que contiene un archivo de protocolo.
typedef ArchivoProtocolo = ({Protocolo protocolo, Map<String, Uint8List> imagenes});

/// Lee el texto de un archivo exportado (de cualquier versión del formato).
/// Si no es válido, lanza una [FormatException] con un mensaje para el usuario.
ArchivoProtocolo leerArchivoProtocolo(String texto) {
  final Object? datos;
  try {
    datos = jsonDecode(texto);
  } on FormatException {
    throw const FormatException('El archivo no es un JSON válido.');
  }

  if (datos is! Map<String, dynamic> || datos['aplicacion'] != 'AeriS') {
    throw const FormatException('El archivo no es un protocolo de AeriS.');
  }
  if (datos['tipo'] == 'copia') {
    throw const FormatException(
      'Este archivo es una copia de seguridad completa. '
      'Restáurala desde el cuaderno de laboratorio.',
    );
  }
  comprobarFormato(datos['formato'], que: 'Este protocolo');

  final Protocolo protocolo;
  try {
    protocolo = Protocolo.fromJson(datos['protocolo'] as Map<String, dynamic>);
  } on TypeError {
    // Un campo falta o tiene un tipo inesperado: el archivo está dañado
    throw const FormatException('El archivo está incompleto o dañado.');
  } on ArgumentError {
    // Un valor de enum que no existe, por ejemplo "modo": "inventado"
    throw const FormatException('El archivo contiene valores desconocidos.');
  }
  return (protocolo: protocolo, imagenes: leerImagenes(datos['imagenes']));
}

/// Atajo cuando solo interesa el protocolo.
Protocolo importarProtocolo(String texto) => leerArchivoProtocolo(texto).protocolo;

/// Nombre del archivo al exportar: "PCR estándar (V.1)" → "PCR_estandar_V1.json".
/// Sin tildes, espacios ni símbolos, para que funcione en cualquier sistema.
String nombreArchivo(Protocolo protocolo) {
  const sinTilde = {
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', 'Ñ': 'N',
  };
  final limpio = protocolo.nombre
      .split('')
      .map((letra) => sinTilde[letra] ?? letra)
      .join()
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_') // cualquier otra cosa → _
      .replaceAll(RegExp(r'^_+|_+$'), ''); // sin _ al principio ni al final
  return '${limpio.isEmpty ? 'protocolo' : limpio}_V${protocolo.version}.json';
}

// ---------------------------------------------------------------------------

/// Qué ha pasado al importar.
enum ResultadoImportacion {
  /// No lo teníamos: se guarda tal cual, con su id y su versión.
  nuevo,

  /// Ya teníamos esa misma versión, idéntica: no se guarda nada.
  yaLoTenias,

  /// Teníamos otra cosa con el mismo id y número de versión (alguien lo
  /// editó por su cuenta): se guarda como una versión nueva para no pisar
  /// la nuestra, que puede tener ejecuciones en el cuaderno.
  nuevaVersion,
}

class Importacion {
  final Protocolo protocolo; // tal como queda guardado
  final ResultadoImportacion resultado;

  const Importacion(this.protocolo, this.resultado);

  String get mensaje => switch (resultado) {
        ResultadoImportacion.nuevo => 'Importado: ${protocolo.nombreCompleto}.',
        ResultadoImportacion.yaLoTenias =>
          'Ya tenías "${protocolo.nombreCompleto}", exactamente igual.',
        ResultadoImportacion.nuevaVersion =>
          'Tenías otra versión con el mismo número; '
              'se ha guardado como "${protocolo.nombreCompleto}".',
      };
}

/// Lee [texto] y lo guarda en [almacen] sin borrar nunca nada de lo que hay.
/// Lanza [FormatException] (con mensaje para el usuario) si no es válido.
Future<Importacion> importarEnAlmacen(String texto, Almacen almacen) async {
  final (:protocolo, :imagenes) = leerArchivoProtocolo(texto);
  final importado = protocolo;

  // Las imágenes primero: así el protocolo nunca apunta a una imagen que falta.
  // Sus ids no se repiten entre dispositivos, así que no pisan nada.
  for (final par in imagenes.entries) {
    await almacen.guardarImagen(par.key, par.value);
  }

  final existente = await almacen.protocolo(importado.id, importado.version);
  if (existente == null) {
    await almacen.guardarProtocolo(importado);
    return Importacion(importado, ResultadoImportacion.nuevo);
  }

  // Mismo id y versión: ¿es el mismo contenido? Se compara el JSON, que
  // incluye nombre, fecha de creación y todos los pasos.
  if (jsonEncode(existente.toJson()) == jsonEncode(importado.toJson())) {
    return Importacion(existente, ResultadoImportacion.yaLoTenias);
  }

  // Distinto: va detrás de la versión más alta que tengamos de ese protocolo
  final ultimas = await almacen.ultimasVersiones();
  final ultima = ultimas.firstWhere((p) => p.id == importado.id);
  final guardado = Protocolo(
    id: importado.id,
    nombre: importado.nombre,
    version: ultima.version + 1,
    creado: importado.creado,
    pasos: importado.pasos,
  );
  await almacen.guardarProtocolo(guardado);
  return Importacion(guardado, ResultadoImportacion.nuevaVersion);
}
