## Para qué sirve

El paso de solución prepara un **tampón o un medio**: a partir de la concentración que quieres de cada cosa, calcula cuánto poner. El **disolvente** (normalmente ddH₂O) completa hasta el volumen total, igual que el *«completar hasta 20 mL»* de los protocolos.

## Pipetear o pesar

Cada componente es de una de estas dos clases, y se elige con los botones **Pipetear** y **Pesar**:

- **Pipetear**: se parte de una **solución madre**. Indica la concentración del **stock** y la **final**, y AeriS saca los µL con C₁·V₁ = C₂·V₂. Por ejemplo, 150 mM de NaCl desde un stock de 5 M.
- **Pesar**: es un **polvo** y no hay stock. Indica solo la concentración final y AeriS te da los **gramos** para la balanza. Por ejemplo, celulasa R10 al 2 % p/v, o sacarosa a 30 g/L.

En la receta, lo que se pesa lleva el **icono de la balanza**.

### Qué unidades admite cada una

Para **pipetear**, el stock y la final tienen que ser de la misma clase: M con mM, % con %, × con ×. No se puede pasar de 1 M a 10 % porque haría falta la masa molar.

Para **pesar** sirven las unidades de masa (**g/L**, que es lo mismo que mg/mL, **% p/v**, µg/mL, ng/µL) y también la **molaridad** (M, mM, µM, nM), pero en molaridad hay que dar además la **masa molar** del compuesto: de moles a gramos no se puede pasar sin ella.

Lo que **no se puede pesar nunca** es `x` y `U/mL`. Un tampón 10× o una actividad enzimática no dicen cuántos gramos hay, y no hay masa molar que lo arregle.

### Pesar algo que viene en molaridad

Muchos artículos dan las recetas en molar y no dicen de qué stock parten. Para eso, pon el componente en **Pesar**, deja la concentración como está (0,6 M) y escribe su **masa molar**. AeriS hace la cuenta:

```
g/L = concentración (mol/L) × masa molar (g/mol)
```

Debajo del campo verás el resultado, para comprobar de un vistazo que el número es el correcto: *0,6 M × 182,17 g/mol = 109,3 g/L*.

Masas molares de lo que más sale en estos protocolos:

| Compuesto | g/mol |
| --- | --- |
| Manitol | 182,17 |
| Sacarosa | 342,30 |
| CaCl₂·2H₂O | 147,01 |
| MgCl₂·6H₂O | 203,30 |
| NaCl | 58,44 |
| KCl | 74,55 |
| MES | 195,24 |
| HEPES | 238,30 |
| Glicina | 75,07 |

> La masa molar la escribes tú y AeriS no la comprueba: **mira la etiqueta del bote**. La misma sal con distinta hidratación pesa distinto (CaCl₂ anhidro son 110,98 g/mol y el dihidrato 147,01), y ahí no hay forma de que la app te avise.

> Un sólido **no ocupa volumen** en el cálculo: se disuelve y después se enrasa. Por eso el agua que falta no cambia al añadir componentes que se pesan.

## Cuánto se prepara

- **Fijo**: se preparan siempre los mismos mL. Para los tampones de los que haces un bote y lo guardas.
- **Por muestra**: los mL de cada muestra, por el número de muestras del día.
- **Por cantidad**: los mL por cada unidad de lo que midas al empezar el paso. Es el *«10 mL de solución de digestión por gramo de callo»* de los protocolos: pones 10 mL por **g**, y al ejecutar apuntas lo que has pesado. Si son 0,5 g, toda la receta sale a la mitad.

En **Cantidad de qué** escribes la unidad: `g` de tejido, `10⁶ células`, lo que mida tu protocolo. AeriS no sabe de qué se trata, solo multiplica.

Los dos últimos llevan **margen** (un extra por lo que se pierde al pipetear) y un **mínimo** opcional, para no acabar preparando 200 µL de algo que no se puede repartir bien.

## Al ejecutarlo

La receta sale como una **lista con casillas**. Toca cada fila a medida que la añades: se tacha, y arriba ves cuántas llevas. La siguiente aparece resaltada. Si pulsas **Siguiente** con algo sin marcar, AeriS te avisa, pero te deja pasar.

> Lo marcado se guarda con cada toque. Si cierras la app a mitad de la mezcla, al volver sigue marcado.
