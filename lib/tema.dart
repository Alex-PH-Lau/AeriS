// AeriS - Laboratory protocol assistant
// Copyright (C) 2026 Alejandro Pascual Hernández and contributors
// SPDX-License-Identifier: GPL-3.0-or-later
// Additional permission for app stores: see EXCEPCION_TIENDAS.md

import 'package:flutter/material.dart';

/// Todo el aspecto de AeriS sale de aquí. Para cambiar la estética de la app
/// (colores, tamaños, botones…) se toca este archivo y no las pantallas.

/// Color del que Material genera la paleta de partida: la tinta azul oscura.
/// Encima se fijan a mano los colores del cuaderno (ver [_coloresClaro]).
const colorSemilla = Color(0xFF1E2A44);

/// Fuente de los títulos. Va empaquetada en assets/fuentes (licencia OFL):
/// la app funciona sin conexión y se ve igual en Android, iPad y Windows.
const fuenteTitulos = 'LibreBaskerville';

/// Los colores propios del cuaderno, que no tienen sitio en ColorScheme.
/// Se leen con `EstiloCuaderno.of(context)`.
@immutable
class EstiloCuaderno extends ThemeExtension<EstiloCuaderno> {
  /// Fondo de la hoja.
  final Color papel;

  /// Líneas de la cuadrícula: tenues, solo se intuyen.
  final Color cuadricula;

  /// Línea roja del margen.
  final Color margen;

  /// Fosforito: cantidades importantes y negritas del texto de los pasos.
  final Color fosforito;

  /// Fondo de la fila que toca ahora (lista del mastermix).
  final Color resaltado;

  /// Recuadro de los avisos.
  final Color aviso;

  const EstiloCuaderno({
    required this.papel,
    required this.cuadricula,
    required this.margen,
    required this.fosforito,
    required this.resaltado,
    required this.aviso,
  });

  static const claro = EstiloCuaderno(
    papel: Color(0xFFFCFAF4),
    cuadricula: Color(0xFFE4EAF2),
    margen: Color(0xFFD98C8C),
    fosforito: Color(0xFFFFF27A),
    resaltado: Color(0xFFFFF8C2),
    aviso: Color(0xFFA93226),
  );

  /// De noche: hoja oscura, tinta clara. El fosforito se oscurece para que el
  /// texto claro se siga leyendo encima.
  static const oscuro = EstiloCuaderno(
    papel: Color(0xFF1A1D24),
    cuadricula: Color(0xFF252A34),
    margen: Color(0xFF7A3B3B),
    fosforito: Color(0xFF5E5410),
    resaltado: Color(0xFF3A3720),
    aviso: Color(0xFFF0A196),
  );

  /// El del tema actual. Si alguien pinta sin el tema de AeriS (algún test),
  /// el claro.
  static EstiloCuaderno of(BuildContext context) =>
      Theme.of(context).extension<EstiloCuaderno>() ?? claro;

  @override
  EstiloCuaderno copyWith({
    Color? papel,
    Color? cuadricula,
    Color? margen,
    Color? fosforito,
    Color? resaltado,
    Color? aviso,
  }) =>
      EstiloCuaderno(
        papel: papel ?? this.papel,
        cuadricula: cuadricula ?? this.cuadricula,
        margen: margen ?? this.margen,
        fosforito: fosforito ?? this.fosforito,
        resaltado: resaltado ?? this.resaltado,
        aviso: aviso ?? this.aviso,
      );

  /// Para la transición suave al cambiar entre modo claro y oscuro.
  @override
  EstiloCuaderno lerp(EstiloCuaderno? otro, double t) {
    if (otro == null) return this;
    return EstiloCuaderno(
      papel: Color.lerp(papel, otro.papel, t)!,
      cuadricula: Color.lerp(cuadricula, otro.cuadricula, t)!,
      margen: Color.lerp(margen, otro.margen, t)!,
      fosforito: Color.lerp(fosforito, otro.fosforito, t)!,
      resaltado: Color.lerp(resaltado, otro.resaltado, t)!,
      aviso: Color.lerp(aviso, otro.aviso, t)!,
    );
  }
}

/// Paleta clara: tinta azul sobre papel crema.
ColorScheme _coloresClaro() => ColorScheme.fromSeed(seedColor: colorSemilla).copyWith(
      primary: const Color(0xFF1E2A44), // tinta
      onPrimary: const Color(0xFFFCFAF4),
      primaryContainer: const Color(0xFFDDE3EE),
      onPrimaryContainer: const Color(0xFF1E2A44),
      secondary: const Color(0xFF4A5A78),
      tertiaryContainer: EstiloCuaderno.claro.resaltado,
      onTertiaryContainer: const Color(0xFF1E2A44),
      error: EstiloCuaderno.claro.aviso,
      onError: Colors.white,
      errorContainer: const Color(0xFFFBEDEA),
      onErrorContainer: const Color(0xFF8E2A1F),
      surface: EstiloCuaderno.claro.papel,
      onSurface: const Color(0xFF1E2A44), // todo el texto, en tinta
      onSurfaceVariant: const Color(0xFF4A5468),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF8F5EC),
      surfaceContainer: const Color(0xFFF4F0E4),
      surfaceContainerHigh: const Color(0xFFEFEADC),
      surfaceContainerHighest: const Color(0xFFE9E3D3),
      outline: const Color(0xFF8A93A6),
      outlineVariant: const Color(0xFFD5DBE5),
    );

/// Paleta oscura: tinta clara sobre hoja oscura.
ColorScheme _coloresOscuro() =>
    ColorScheme.fromSeed(seedColor: colorSemilla, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFB9C7E4),
      onPrimary: const Color(0xFF1A1D24),
      primaryContainer: const Color(0xFF2E3A55),
      onPrimaryContainer: const Color(0xFFDCE3F0),
      tertiaryContainer: EstiloCuaderno.oscuro.resaltado,
      onTertiaryContainer: const Color(0xFFDCE3F0),
      error: EstiloCuaderno.oscuro.aviso,
      onError: const Color(0xFF3B0D08),
      errorContainer: const Color(0xFF3A1E1C),
      onErrorContainer: const Color(0xFFF6C9C2),
      surface: EstiloCuaderno.oscuro.papel,
      onSurface: const Color(0xFFDCE3F0),
      onSurfaceVariant: const Color(0xFFA9B3C6),
      surfaceContainerLowest: const Color(0xFF14161B),
      surfaceContainerLow: const Color(0xFF1F232B),
      surfaceContainer: const Color(0xFF232731),
      surfaceContainerHigh: const Color(0xFF2A2F3A),
      surfaceContainerHighest: const Color(0xFF323845),
      outline: const Color(0xFF7A8499),
      outlineVariant: const Color(0xFF3A414F),
    );

/// Esquinas casi rectas: botones, campos y tarjetas de cuaderno, no de app.
const radioCuaderno = BorderRadius.all(Radius.circular(3));
const _forma = RoundedRectangleBorder(borderRadius: radioCuaderno);

/// Separaciones entre elementos. Usar siempre estas, no números sueltos.
abstract final class Espacio {
  static const minimo = 4.0;
  static const pequeno = 8.0;
  static const medio = 12.0;
  static const normal = 16.0;
  static const grande = 24.0;
  static const extra = 32.0;
}

/// Tamaños pensados para usar la app con guantes.
abstract final class Medida {
  /// Alto mínimo de cualquier botón con texto.
  static const boton = 64.0;

  /// Alto mínimo de una fila de lista que se puede tocar.
  static const fila = 72.0;

  /// Botón principal al pie de una pantalla ("Guardar paso", "Siguiente").
  static const botonPrincipal = 72.0;

  /// Botones de la pantalla de inicio y "Anterior"/"Siguiente" al ejecutar.
  static const botonGrande = 96.0;

  /// Lado mínimo de un botón que solo tiene icono.
  static const botonIcono = 56.0;

  static const icono = 28.0;
  static const iconoGrande = 36.0;

  /// Icono que encabeza un diálogo o una pantalla vacía.
  static const iconoAviso = 56.0;

  /// Icono de los avisos que bloquean la pantalla (alerta, fin del temporizador).
  static const iconoAlerta = 72.0;

  /// A partir de este ancho caben dos paneles (lista y detalle) uno al lado
  /// del otro: tablet en horizontal o ventana de ordenador.
  static const anchoDosPaneles = 840.0;

  /// Ancho máximo de un formulario o de una columna de texto: en una tablet
  /// o un PC, las líneas larguísimas cansan la vista.
  static const anchoLectura = 600.0;
}

/// Tamaños de letra. La app se lee a cierta distancia, con las manos ocupadas,
/// así que todo es algo más grande que en una app normal.
/// Los títulos van en serif, como los encabezados de un cuaderno; el resto,
/// en la letra de imprenta del sistema, que es la que mejor se lee de lejos.
const _textos = TextTheme(
  headlineMedium: TextStyle(fontSize: 28, fontFamily: fuenteTitulos, fontWeight: FontWeight.bold),
  headlineSmall: TextStyle(fontSize: 24, fontFamily: fuenteTitulos),
  titleLarge: TextStyle(fontSize: 21, fontFamily: fuenteTitulos),
  titleMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
  bodyLarge: TextStyle(fontSize: 20), // lo que se escribe en los campos, filas de listas
  bodyMedium: TextStyle(fontSize: 18), // texto normal (Text sin estilo)
  bodySmall: TextStyle(fontSize: 16), // ayudas debajo de los campos
  labelLarge: TextStyle(fontSize: 20), // texto de los botones
);

/// Estilos especiales que no encajan en ningún papel del TextTheme.
abstract final class EstiloTexto {
  /// Texto de un paso durante la ejecución: se lee desde la poyata.
  static const paso = TextStyle(fontSize: 26, height: 1.4);

  /// Cuenta atrás del temporizador.
  static const reloj = TextStyle(
    fontSize: 72,
    fontWeight: FontWeight.bold,
    // Cifras del mismo ancho: el número no "baila" al cambiar
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// Tema de la app. Se construye en dos fases: primero colores y letras,
/// después los componentes, que reutilizan los estilos de la primera fase.
ThemeData temaAeris({Brightness brillo = Brightness.light}) {
  final oscuro = brillo == Brightness.dark;
  final cuaderno = oscuro ? EstiloCuaderno.oscuro : EstiloCuaderno.claro;
  final base = ThemeData(
    colorScheme: oscuro ? _coloresOscuro() : _coloresClaro(),
    textTheme: _textos,
  );
  final colores = base.colorScheme;
  final textos = base.textTheme;

  const tamanoBoton = Size(120, Medida.boton);
  const rellenoBoton = EdgeInsets.symmetric(horizontal: Espacio.grande);

  return base.copyWith(
    extensions: [cuaderno],
    scaffoldBackgroundColor: cuaderno.papel,
    // Cabecera de hoja: mismo papel, título en serif y una raya fina debajo
    appBarTheme: AppBarTheme(
      backgroundColor: cuaderno.papel,
      foregroundColor: colores.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: colores.onSurface.withValues(alpha: 0.5))),
      titleTextStyle: textos.titleLarge?.copyWith(fontSize: 22, color: colores.onSurface),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: tamanoBoton,
        padding: rellenoBoton,
        iconSize: Medida.icono,
        textStyle: textos.labelLarge,
        shape: _forma,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: tamanoBoton,
        padding: rellenoBoton,
        iconSize: Medida.icono,
        textStyle: textos.labelLarge,
        shape: _forma,
        side: BorderSide(color: colores.primary, width: 1.5), // trazo de tinta
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: tamanoBoton,
        iconSize: Medida.icono,
        textStyle: textos.labelLarge,
        shape: _forma,
      ),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(_forma)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(shape: _forma),
    // Tarjetas: hoja blanca pegada en el cuaderno, sin sombra
    cardTheme: CardThemeData(
      color: colores.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: radioCuaderno,
        side: BorderSide(color: colores.outlineVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: colores.outlineVariant),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colores.primary,
      linearTrackColor: colores.outlineVariant,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        iconSize: Medida.icono,
        minimumSize: const Size.square(Medida.botonIcono),
      ),
    ),
    // Los campos, rellenos: sobre la cuadrícula, lo escrito se lee mejor
    inputDecorationTheme: InputDecorationThemeData(
      border: const OutlineInputBorder(borderRadius: radioCuaderno),
      filled: true,
      fillColor: colores.surfaceContainerLowest,
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: Medida.fila,
      titleTextStyle: textos.bodyLarge, // ListTile pone el color según el estado
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cuaderno.papel,
      shape: RoundedRectangleBorder(
        borderRadius: radioCuaderno,
        side: BorderSide(color: colores.onSurface.withValues(alpha: 0.5)),
      ),
      contentTextStyle: textos.bodyLarge?.copyWith(color: colores.onSurfaceVariant),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cuaderno.papel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      shape: _forma,
      contentTextStyle: textos.bodyLarge?.copyWith(color: colores.onInverseSurface),
    ),
  );
}
