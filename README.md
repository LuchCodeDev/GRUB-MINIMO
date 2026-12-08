# GRUB-MINIMO

Un menú de arranque (GRUB) limpio y minimalista para equipos con Linux, solo o junto a
Windows u otros sistemas: fondo liso oscuro, lista centrada, un icono por sistema
operativo y una «píldora» suave sobre la opción elegida.

Además de cambiar el aspecto, te deja **elegir qué opciones se ven, en qué orden y
cuánto tiempo espera el menú**, todo con un solo script que hace una copia de seguridad
antes de cada cambio y se puede deshacer en cualquier momento.

![Vista previa con fondo liso](docs/vista-previa.png)

![Vista previa con imagen de fondo](docs/vista-previa-imagen.png)

*Capturas reales de GRUB 2.12 arrancando en una máquina virtual con este tema: con el
fondo liso y con una imagen propia.*

---

## Índice

- [¿Para quién es?](#para-quién-es)
- [Qué hace](#qué-hace)
- [Requisitos y distribuciones compatibles](#requisitos-y-distribuciones-compatibles)
- [Instalación paso a paso](#instalación-paso-a-paso)
- [Uso](#uso)
- [Seguridad: qué toca y qué no](#seguridad-qué-toca-y-qué-no)
- [Si algo sale mal](#si-algo-sale-mal)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Archivos que crea en tu sistema](#archivos-que-crea-en-tu-sistema)
- [Cómo contribuir](#cómo-contribuir)
- [Licencia y créditos](#licencia-y-créditos)

---

## ¿Para quién es?

Para quien arranca su equipo con GRUB y quiere un menú más claro y bonito sin editar
archivos de configuración a mano. Es especialmente útil si tienes **arranque dual**
(Linux y Windows) o varias distribuciones y quieres:

- quitar del menú opciones que casi nunca usas («Advanced options», «Memory test»,
  «UEFI Firmware Settings»);
- poner primero el sistema que más usas (por ejemplo, Windows);
- que el menú espere hasta que elijas, o que arranque solo tras unos segundos.

No hace falta saber cómo funciona GRUB por dentro: el script te enseña cómo quedará el
menú antes de cambiar nada y te pide confirmación.

## Qué hace

- **Tema minimalista**: fondo liso oscuro (o una imagen tuya), lista centrada y letra
  Noto Sans.
- **Iconos por sistema**: cada opción muestra el icono de su sistema. Incluye Ubuntu,
  Kubuntu, Windows, Debian, Fedora, Arch, EndeavourOS, Manjaro, Linux Mint, openSUSE,
  Memtest, un icono de juegos y un Linux genérico. Las opciones que no tienen icono
  propio muestran uno **predeterminado** (un monitor).
- **Iconos grises o a color**: grises para un aspecto sobrio, o a color (Windows con sus
  cuatro colores, Ubuntu naranja, Kubuntu azul…).
- **Imagen de fondo opcional**: elige una imagen y el script la recorta a 1920×1080 y la
  convierte al formato que GRUB entiende. La lista lleva un panel translúcido detrás
  para que el texto se lea bien. Puedes oscurecer la imagen si quieres.
- **Oculta opciones que sobran**: «Advanced options» de tu Linux, los «Memory test» y
  «UEFI Firmware Settings» (este último puedes conservarlo). No borra nada: solo deja
  de mostrarlas.
- **Tú eliges qué opciones se ven y en qué orden**: el script te muestra la lista
  numerada y escribes los números en el orden que quieras.
- **Tiempo de espera**: sin límite (el menú espera a que elijas) o un número de
  segundos (de 1 a 600). Al acabarse, arranca la primera opción de tu lista.
- **Sigue detectando sistemas nuevos**: si instalas otro sistema más adelante, aparece
  en el menú (al final de tu lista).
- **Deshacer y restaurar**: vuelve al cambio anterior o quita GRUB-MINIMO del todo.

## Requisitos y distribuciones compatibles

### Lo que necesitas

- Un equipo que arranque con **GRUB 2** (con UEFI o con BIOS clásica).
- Permisos de administrador (`sudo`).
- `bash` y las herramientas de GRUB (`grub-mkconfig`, `grub-script-check`,
  `grub-editenv`; vienen en el paquete `grub-common`), además de `unshare`, `mount`,
  `flock`, `awk` y `file`, que ya están en casi cualquier instalación.
- Que el menú esté en `/boot/grub/grub.cfg` y que exista `/etc/grub.d/10_linux`.
- **Solo si quieres imagen de fondo**: ImageMagick, Pillow (`python3-pil`) o `ffmpeg`
  para convertir la imagen. Si no tienes ninguno, en sistemas con `apt` el script se
  ofrece a instalar `python3-pil` (unos 3 MB).

El script comprueba todo esto al empezar y, si falta algo, se detiene sin cambiar nada
y te dice qué falta.

### Distribuciones

| Distribución | Estado |
|---|---|
| Ubuntu 24.04 y sus sabores (Kubuntu, Xubuntu, Lubuntu, Ubuntu MATE…) | **Probado.** Con UEFI, con BIOS y con Secure Boot activado |
| Derivadas de Ubuntu que usan GRUB (Linux Mint, Zorin OS, elementary OS…) | Deberían funcionar, sin probar todavía |
| Debian | Debería funcionar, sin probar todavía |
| Arch, Manjaro, EndeavourOS | Sin probar. Usan GRUB con las mismas rutas, pero el script no se ha probado ahí |
| Fedora, openSUSE, RHEL y derivadas | **No compatibles**: usan `grub2-mkconfig` y `/boot/grub2` |
| Distribuciones que no usan GRUB (por ejemplo, con systemd-boot) | **No compatibles** |

Si lo pruebas en una distribución que no está marcada como probada, cuéntanos cómo te
fue (mira [Cómo contribuir](#cómo-contribuir)).

## Instalación paso a paso

GRUB-MINIMO no se «instala» como un programa: descargas la carpeta del proyecto y
ejecutas el script desde ella.

1. **Descarga el proyecto.** Con git:

   ```bash
   git clone <dirección-de-este-repositorio> ~/GRUB-MINIMO
   cd ~/GRUB-MINIMO
   ```

   O descarga el ZIP desde la página del repositorio (botón **Code → Download ZIP**),
   descomprímelo y abre una terminal dentro de la carpeta.

2. **Mira primero cómo quedaría** (no cambia nada):

   ```bash
   sudo bash grub-minimo.sh --vista-previa
   ```

   El script genera el menú nuevo en un espacio aislado, comprueba que todo sigue
   arrancando y te muestra la lista final.

3. **Aplícalo**:

   ```bash
   sudo bash grub-minimo.sh --aplicar
   ```

   Antes de tocar nada te enseña el menú resultante y pregunta «¿Instalar este menú?».
   Responde `s` para continuar.

4. **Reinicia** para ver el menú nuevo.

> **Importante:** guarda la carpeta del proyecto. La necesitas para deshacer, restaurar
> o cambiar opciones más adelante. Si la borras, puedes volver a descargarla: el estado
> y las copias de seguridad están en `/var/backups/grub-minimo/`, no en la carpeta.

¿Prefieres no usar comandos? Ejecuta `sudo bash grub-minimo.sh` sin nada más y aparece
un menú con todas las opciones (ver abajo).

## Uso

### Menú interactivo

```bash
sudo bash grub-minimo.sh
```

```
✦ GRUB-MINIMO — menú de arranque minimalista
   1) Vista previa (no cambia nada)
   2) Aplicar
   3) Elegir qué entradas se ven y en qué orden, y aplicar
   4) Cambiar el tiempo de espera y aplicar
   5) Elegir imagen de fondo (de la carpeta Imagenes) y aplicar
   6) Quitar la imagen de fondo y aplicar
   7) Elegir iconos grises o a color y aplicar
   8) Deshacer el último cambio
   9) Restaurar el menú de antes (quitar GRUB-MINIMO)
  10) Ver estado
   0) Salir
```

Todas las opciones que cambian algo te muestran el resultado y piden confirmación antes
de instalarlo.

### Comandos principales

| Comando | Qué hace |
|---|---|
| `sudo bash grub-minimo.sh --vista-previa` | Muestra cómo quedaría el menú. **No cambia nada** |
| `sudo bash grub-minimo.sh --aplicar` | Aplica el tema y tus opciones (pide confirmación) |
| `sudo bash grub-minimo.sh --deshacer` | Vuelve a como estaba antes del último cambio |
| `sudo bash grub-minimo.sh --restaurar` | Quita GRUB-MINIMO y deja tu menú como estaba antes de usarlo |
| `sudo bash grub-minimo.sh --estado` | Muestra qué está aplicado, el menú actual y las copias de seguridad |
| `sudo bash grub-minimo.sh --listar-entradas` | Muestra las opciones del menú numeradas |
| `sudo bash grub-minimo.sh --ayuda` | Muestra la ayuda |

Las opciones de abajo se combinan con `--aplicar` (o con `--vista-previa` para probarlas
sin cambiar nada). Añade `--si` si no quieres que te pregunte la confirmación.

### Elegir qué opciones se ven y en qué orden

Primero mira la lista numerada:

```bash
sudo bash grub-minimo.sh --listar-entradas
```

```
✦ Entradas del menú de arranque
     1) ✓ Ubuntu
     2) ✓ Windows Boot Manager (on /dev/nvme0n1p1)
     3) ✓ Debian GNU/Linux 12 (bookworm) (on /dev/nvme0n1p7)
     4) ✓ Advanced options for Debian GNU/Linux 12 (bookworm) (on /dev/nvme0n1p7)
```

Después escribe los números de las que quieres ver, **en el orden en que las quieres**:

```bash
sudo bash grub-minimo.sh --aplicar --entradas "2 1 3"
```

Con ese ejemplo el menú muestra solo Windows, Ubuntu y Debian, en ese orden, y oculta
la 4. Para volver a verlas todas en el orden normal:

```bash
sudo bash grub-minimo.sh --aplicar --todas-las-entradas
```

Reglas para que nunca te quedes sin poder entrar:

- **El Linux desde el que ejecutas el script siempre tiene que estar en la lista.** Es
  el que te permite volver a cambiar el menú.
- **La primera no puede ser un submenú** (como «Advanced options…»), porque la primera
  es la que arranca sola cuando se acaba el tiempo.
- Si instalas un sistema nuevo más adelante, aparece **al final** del menú para que lo
  veas. Si no lo quieres, vuelve a elegir tu lista.
- Las opciones ocultas no se borran: siguen detectándose y vuelven con
  `--todas-las-entradas`.

### Tiempo de espera

```bash
sudo bash grub-minimo.sh --aplicar --espera 5            # espera 5 s y arranca la primera
sudo bash grub-minimo.sh --aplicar --espera sin-limite   # espera hasta que elijas
sudo bash grub-minimo.sh --aplicar --espera sistema      # usa el de /etc/default/grub
```

Con un número de segundos (de 1 a 600), al acabarse arranca la **primera opción de tu
lista** (o tu opción predeterminada si no has elegido lista).

### Imagen de fondo

Copia tus imágenes en la carpeta `Imagenes/` del proyecto y elígelas desde el menú
interactivo (opción 5), o indica el nombre o la ruta:

```bash
sudo bash grub-minimo.sh --aplicar --fondo mi-fondo.jpg               # de la carpeta Imagenes/
sudo bash grub-minimo.sh --aplicar --fondo ~/Descargas/otra.png       # cualquier ruta
sudo bash grub-minimo.sh --aplicar --fondo mi-fondo.jpg --oscurecer 30  # oscurecida un 30 %
sudo bash grub-minimo.sh --aplicar --sin-fondo                        # volver al fondo liso
```

- Acepta JPG, PNG, WEBP, BMP, GIF y TIFF.
- Se recorta a 1920×1080 y se guarda en un formato que GRUB puede leer.
- `--oscurecer` va de 0 a 90 (por defecto 0: brillo completo).

### Iconos

```bash
sudo bash grub-minimo.sh --aplicar --iconos color   # cada sistema con su color
sudo bash grub-minimo.sh --aplicar --iconos gris    # grises, minimalista (por defecto)
```

### Mantener «UEFI Firmware Settings»

Por defecto se oculta. Si quieres conservarla:

```bash
sudo bash grub-minimo.sh --aplicar --mantener-uefi
```

### Se recuerdan tus preferencias

La imagen de fondo, el estilo de iconos, la lista de opciones y el tiempo de espera se
guardan. Al volver a ejecutar `--aplicar` se mantienen hasta que los cambies.

## Seguridad: qué toca y qué no

Cambiar el gestor de arranque da respeto, así que el script está pensado para que no
puedas quedarte sin arrancar:

1. **No borra ni edita archivos de GRUB.** Para ocultar opciones quita el permiso de
   ejecución a sus generadores en `/etc/grub.d`. Para retocar otras (quitar el submenú
   «Advanced options» o poner el icono predeterminado) crea al lado un archivo
   `<nombre>_minimo` que ejecuta el original sin cambiarlo y solo ajusta lo que produce.
2. **Copia de seguridad antes de cada cambio** en `/var/backups/grub-minimo/<fecha>/`.
   La primera se guarda también como `original` y nunca se borra. Se conservan las 10
   más recientes.
3. **Prueba aislada.** El menú nuevo se genera primero en un espacio aislado: tu
   sistema no ve ningún cambio hasta que confirmas.
4. **Comprobaciones antes de instalar.** Solo instala el menú si:
   - GRUB no encuentra errores de sintaxis (`grub-script-check`);
   - siguen todas las opciones que no has pedido ocultar (Windows, otros sistemas…);
   - la entrada de tu Linux existe y su kernel e initrd están en el disco;
   - la opción predeterminada apunta a una entrada que existe.

   Si algo no cuadra, se detiene y te dice qué desaparecería. No cambia nada.
5. **Si algo falla al instalar, vuelve solo a como estaba.**
6. **A prueba de cortes.** Los archivos se escriben de golpe y en un orden seguro: aunque
   se vaya la luz a mitad, el siguiente `update-grub` sigue generando un menú que
   arranca (probado en 101 puntos de corte distintos). Ctrl+C se ignora mientras se
   aplica.
7. **Espera a apt.** Si se están instalando paquetes (por ejemplo, un kernel nuevo),
   espera a que terminen antes de cambiar nada.
8. **Las actualizaciones siguen funcionando.** `update-grub` (al instalar kernels) se
   comporta igual que siempre. Si una actualización de GRUB vuelve a mostrar opciones
   ocultas, ejecuta `--aplicar` otra vez; nunca se duplican entradas.

**GRUB-MINIMO nunca toca:** shim, `grubx64.efi`, la partición EFI, Secure Boot, las
claves MOK, el arranque de Windows ni de otros sistemas, `/etc/default/grub` ni el
contenido de los generadores de GRUB.

### Secure Boot

Funciona con Secure Boot activado (probado con el shim y el GRUB firmados de Ubuntu): el
menú, los iconos, los colores, el orden y la cuenta atrás funcionan igual. La única
diferencia es que el GRUB firmado no permite cargar fuentes propias, así que se ve con
la letra de serie de GRUB (monoespaciada). Es solo aspecto.

GRUB-MINIMO no firma nada ni cambia la configuración de Secure Boot.

## Si algo sale mal

- **No te gusta cómo quedó** (el orden, el tiempo, el fondo…):

  ```bash
  sudo bash grub-minimo.sh --deshacer
  ```

  Vuelve a la configuración de antes del último cambio. Puedes repetirlo para ir
  volviendo paso a paso. Solo devuelve lo que cambió GRUB-MINIMO: si mientras tanto se
  actualizó GRUB, sus archivos nuevos se respetan.

- **Quieres quitarlo del todo:**

  ```bash
  sudo bash grub-minimo.sh --restaurar
  ```

- **Necesitas entrar a Windows sin pasar por GRUB:** al encender el equipo, pulsa la
  tecla del menú de arranque de tu firmware y elige «Windows Boot Manager». Suele ser
  **F12** (Dell, Lenovo, Acer), **F9** (HP), **F11** (MSI) o **F8/Esc** (ASUS); consulta
  el manual de tu equipo.

- **Tu Linux no arranca** (no debería pasar): arranca desde un USB con tu distribución en
  modo «probar», abre una terminal y ejecuta lo siguiente. Cambia `sdXN` por la
  partición de tu Linux y `sdXE` por la partición EFI (puedes verlas con `lsblk -f`); en
  equipos con BIOS clásica omite la segunda línea. Cambia también la ruta del script por
  donde lo tengas.

  ```bash
  sudo mount /dev/sdXN /mnt
  sudo mount /dev/sdXE /mnt/boot/efi
  for d in dev proc sys; do sudo mount --bind /$d /mnt/$d; done
  sudo chroot /mnt bash /home/TU_USUARIO/GRUB-MINIMO/grub-minimo.sh --restaurar --si
  ```

- **Restauración manual** a la primera copia de seguridad, sin el script:

  ```bash
  sudo rm -f /etc/grub.d/*_minimo /etc/default/grub.d/99-grub-minimo.cfg
  sudo tar -C / -xpzf /var/backups/grub-minimo/original/respaldo.tar.gz
  sudo update-grub
  ```

## Preguntas frecuentes

**¿Puedo probarlo sin riesgo?**
Sí: `--vista-previa` genera el menú, lo comprueba y te lo muestra sin cambiar nada. El
menú generado queda en `/var/backups/grub-minimo/vista-previa.grub.cfg` por si quieres
revisarlo.

**Después de actualizar el sistema volvieron a aparecer opciones que había ocultado.**
Algunas actualizaciones de GRUB reactivan sus generadores. Ejecuta
`sudo bash grub-minimo.sh --aplicar` otra vez. No se duplica nada mientras tanto: todas
las opciones siguen arrancando.

**Instalé otro sistema y no aparece en el menú.**
GRUB-MINIMO deja activado os-prober para que se detecten sistemas nuevos. Ejecuta
`sudo update-grub` y aparecerá al final de la lista. Si no aparece, comprueba que
os-prober esté instalado (`sudo apt install os-prober`).

**Tengo `GRUB_DEFAULT=saved` (recordar la última opción). ¿Qué pasa si elijo un orden?**
Si eliges una lista, la primera pasa a ser la que arranca sola, así que deja de
recordarse la última opción. El script te avisa antes de aplicar.

**El script dice que no puede aplicar porque «desaparecería» una entrada.**
Es una protección: el menú nuevo no incluiría algo que tu menú actual sí tiene (por
ejemplo, os-prober no encontró Windows en ese momento). No se cambia nada. Vuelve a
intentarlo cuando el disco esté conectado o revisa por qué falta.

**El script se niega a aplicar y menciona que no hay entrada principal de Linux.**
Ocurre si tienes `GRUB_DISABLE_SUBMENU=y` en `/etc/default/grub`. Con esa opción tu
Linux no tiene una entrada principal que el script pueda conservar con seguridad, así que
no cambia nada.

**¿Puedo controlar el brillo de la pantalla en el menú?**
No. El brillo de la pantalla (la retroiluminación) lo controla el firmware del equipo,
no GRUB. Por eso el tema usa colores claros y la imagen a brillo completo por defecto.

**Algunos mensajes dicen «Kubuntu» aunque uso otra distribución.**
Al principio el script se escribió para Kubuntu y algunos textos lo nombran así. Se
refieren a la entrada principal del Linux desde el que ejecutas el script, sea cual sea.

**¿Cómo añado un icono para un sistema que no está?**
GRUB elige el icono según la clase de la entrada (`--class`), buscando
`tema/icons/<clase>.png`. Añade el dibujo en `herramientas/generar-recursos.py`, ejecuta
`python3 herramientas/generar-recursos.py` (necesita Pillow y `grub-mkfont`) y vuelve a
`--aplicar`. Mira [Cómo contribuir](#cómo-contribuir).

## Archivos que crea en tu sistema

| Archivo | Para qué |
|---|---|
| `/boot/grub/themes/grub-minimo/` | El tema (theme.txt, fuentes, iconos y, si la usas, la imagen de fondo) |
| `/etc/default/grub.d/99-grub-minimo.cfg` | Activa el tema y os-prober; guarda la opción predeterminada y el tiempo de espera |
| `/etc/grub.d/10_linux_minimo` | Genera la entrada de tu Linux sin el submenú «Advanced options» |
| `/etc/grub.d/<generador>_minimo` | Pone el icono predeterminado a opciones que no tienen (por ejemplo, `40_custom_minimo`) |
| `/etc/grub.d/10_menu_minimo` | Solo si eliges qué opciones ver: muestra esas y en tu orden |
| `/var/backups/grub-minimo/` | Copias de seguridad, estado, preferencias y tu imagen de fondo preparada |

`--restaurar` quita todo lo anterior salvo la carpeta `/var/backups/grub-minimo/`, donde se quedan las copias de seguridad.

## Cómo contribuir

¡Las contribuciones son bienvenidas! Algunas formas de ayudar:

- **Probarlo en otras distribuciones** (Debian, Linux Mint, Arch…) y contar el resultado
  en un *issue*: distribución y versión, UEFI o BIOS, si tienes Secure Boot y la salida
  de `--vista-previa`.
- **Avisar de errores** abriendo un *issue* con la salida completa del script y, si
  puedes, el resultado de `sudo bash grub-minimo.sh --estado`.
- **Añadir iconos** para más sistemas.
- **Mejorar la documentación** o traducirla.

Para proponer cambios en el código:

1. Haz un *fork* del repositorio y crea una rama para tu cambio.
2. Prueba siempre en una máquina virtual o en un equipo de pruebas, **nunca** solo en tu
   equipo principal. Comprueba al menos `--vista-previa`, `--aplicar`, `--deshacer` y
   `--restaurar`, y que todas las opciones del menú siguen arrancando.
3. Si cambias el script, pásale `bash -n grub-minimo.sh` y, si lo tienes,
   `shellcheck grub-minimo.sh`.
4. Abre un *pull request* explicando qué cambia, por qué y cómo lo probaste.

### Estructura del proyecto

```
grub-minimo.sh               el script
Imagenes/                    copia aquí las imágenes que quieras usar de fondo
tema/                        tema de GRUB listo para instalar
  theme.txt                  diseño del menú (posición, colores, fuentes)
  icons/<clase>.png          iconos de 32×32 por sistema (grises)
  icons-color/<clase>.png    los mismos, con el color de cada sistema
  panel_*.png                panel translúcido (solo con imagen de fondo)
  select_{w,c,e}.png         píldora de la opción elegida
  noto-sans-{16,24}.pf2      fuentes en formato GRUB
herramientas/
  generar-recursos.py        regenera iconos, píldora y fuentes (Pillow + grub-mkfont)
docs/                        capturas para este README
```

## Licencia y créditos

Este repositorio todavía no incluye un archivo de licencia. Hasta que se añada, pregunta
al autor antes de redistribuir el código.

- Fuente **Noto Sans**, bajo la SIL Open Font License 1.1.
- Iconos dibujados para este proyecto.
