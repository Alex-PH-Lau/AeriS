## Para qué sirve

El paso de recuento hace la cuenta de la cámara: cuentas unos cuadros, apuntas lo que ves y AeriS te dice la **densidad** de la suspensión y **cuánto disolvente añadir** para dejarla en la que pide el protocolo.

Toda la cuenta es esta, con dos cambios de unidad:

```
células/mL = (media por cuadro / volumen del cuadro en µL) × 1000 × dilución
```

## Configurarlo en el editor

- **Cámara**: elige la que uses y el volumen del cuadro se pone solo. En una **Neubauer**, el cuadro grande de las esquinas es 1 × 1 × 0,1 mm, o sea **0,1 µL**; el cuadro central pequeño, 0,004 µL. En una **Fuchs-Rosenthal**, 0,64 µL. Si usas otra, escribe el volumen a mano: es lado × lado × profundidad.
- **Cuadros que se cuentan**: de los que se hace la media. Lo normal son 4, los de las esquinas.
- **Volumen de la suspensión**: en lo que resuspendiste el precipitado. Es un valor de partida, se puede cambiar al ejecutar.
- **Densidad objetivo**: la que pide el protocolo, en células/mL. Se escribe como en los artículos, con una mantisa y un exponente: **2,5 × 10⁵**. Si la dejas en blanco, el paso solo cuenta y apunta la densidad.
- **Se diluye con**: MMG, W5… el disolvente con el que se llega a la densidad objetivo.
- **Cómo se llega a esa densidad**:
  - **Añadir**: se añade disolvente a lo que ya hay. Vale si la suspensión se queda en el mismo tampón.
  - **Resuspender**: se centrifuga y se resuspende en el volumen que salga. Es lo que hay que hacer **al cambiar de tampón**. Si los protoplastos están en W5 y los quieres en MMG, añadir MMG sobre el W5 no los deja en MMG: hay que precipitarlos y resuspenderlos.
- **Volumen de cada alícuota** (opcional): los µL de una transfección o de un pocillo. Con esto AeriS te dice **cuántas alícuotas salen** y cuántos protoplastos lleva cada una.

## Al ejecutarlo

Apuntas cada cuadro, la **dilución** con la que contaste (1 si no diluiste) y el **volumen** de la suspensión. En cuanto apuntas un cuadro ya se ve la densidad, y se va afinando conforme añades los demás.

Para pasar al siguiente paso hay que contar **todos** los cuadros. Así no te llevas una media de dos cuadros sin darte cuenta.

Debajo sale:

- la **media** por cuadro,
- la **densidad** de la suspensión y el **total** de protoplastos,
- cuánto disolvente **añadir** y el volumen final, o **en cuánto resuspender** si el paso está en ese modo,
- cuántas **alícuotas** salen.

En modo **Añadir**, si la suspensión está **más diluida** que el objetivo no hay nada que añadir, así que AeriS te dice que centrifugues y resuspendas en el volumen que hace falta. En modo **Resuspender** eso es siempre lo que dice, salga el volumen por encima o por debajo del que tenías.

> Lo que cuentas queda apuntado en el cuaderno, cuadro por cuadro, no solo el resultado. Si una transfección sale mal, puedes volver y ver con qué densidad trabajaste ese día.
