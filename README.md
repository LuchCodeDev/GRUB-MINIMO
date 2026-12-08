# GRUB-MINIMO

Menú de arranque (GRUB) minimalista para Kubuntu con arranque dual: fondo liso oscuro,
lista centrada, iconos por sistema operativo y una píldora suave en la opción elegida.

![Vista previa](docs/vista-previa.png)

*Capturas reales de GRUB 2.12 arrancando en una máquina virtual con este tema: fondo liso
y con una imagen propia.*

![Con imagen de fondo](docs/vista-previa-imagen.png)

## Qué hace

- **Muestra:** Kubuntu, Windows Boot Manager, Fortnite - Secure Boot (experimental) y
  cualquier sistema que se instale después (os-prober queda activo).
- **Oculta:** «Advanced options for Kubuntu», los dos «Memory test» y
  «UEFI Firmware Settings» (este último se puede conservar con `--mantener-uefi`).
- **Iconos:** cada entrada muestra el icono de su sistema según la clase que le pone GRUB
  (`--class`). Incluye Kubuntu, Ubuntu, Windows, Debian, Fedora, Arch, Manjaro, Mint,
  openSUSE y un icono de Linux genérico. **Toda entrada que no tenga icono propio (como
  la de Fortnite) muestra un icono predeterminado** (un monitor).

- **Iconos grises o a color:** `--iconos gris` (minimalista) o `--iconos color` (cada
  sistema con su color: Windows con sus cuatro colores, Kubuntu azul, Ubuntu naranja…).
- **Imagen de fondo opcional:** copia tus imágenes en la carpeta `Imagenes/` del
  proyecto y elige una desde el menú del script (o con `--fondo nombre.jpg`). Se recorta
  a 1920×1080 y se guarda en un formato que GRUB entiende (JPEG baseline), a brillo
  completo; para que el texto se lea, la lista lleva un panel translúcido detrás.
  Acepta JPG, PNG, WEBP y lo que pueda abrir tu conversor.

- **Qué entradas se ven y en qué orden:** el script muestra la lista de entradas que
  genera GRUB (Kubuntu, Windows, otros Linux de otras particiones, Fortnite…) y tú
  escribes los números de las que quieres ver, en el orden en que las quieres. Por
  ejemplo, con «2 1 3» solo se ven esas tres y la 2 sale primero. Las demás se ocultan.
- **Tiempo de espera:** sin límite (el menú espera hasta que elijas) o un número de
  segundos (1–600). Cuando se acaba, arranca la **primera entrada de tu lista**.

## Uso

```bash
cd ~/RP/GRUB-MINIMO
sudo bash grub-minimo.sh                  # menú
sudo bash grub-minimo.sh --vista-previa   # muestra cómo quedaría, NO cambia nada
sudo bash grub-minimo.sh --aplicar        # aplica (pide confirmación)
sudo bash grub-minimo.sh --restaurar      # vuelve al menú de antes
sudo bash grub-minimo.sh --estado         # qué hay instalado ahora y respaldos

# Imagen de fondo (nombre de una imagen de Imagenes/ o cualquier ruta)
sudo bash grub-minimo.sh --aplicar --fondo mi-fondo.jpg
sudo bash grub-minimo.sh --aplicar --fondo ~/Descargas/otra.png --oscurecer 30   # opcional
sudo bash grub-minimo.sh --aplicar --sin-fondo     # quitar la imagen

# Iconos
sudo bash grub-minimo.sh --aplicar --iconos color
sudo bash grub-minimo.sh --aplicar --iconos gris

# Qué entradas se ven y en qué orden
sudo bash grub-minimo.sh --listar-entradas                 # lista numerada
sudo bash grub-minimo.sh --aplicar --entradas "2 1 3"      # solo esas, en ese orden
sudo bash grub-minimo.sh --aplicar --todas-las-entradas    # volver a verlas todas

# Tiempo de espera
sudo bash grub-minimo.sh --aplicar --espera 5              # 5 s y arranca la primera
sudo bash grub-minimo.sh --aplicar --espera sin-limite     # espera hasta que elijas
sudo bash grub-minimo.sh --aplicar --espera sistema        # el de /etc/default/grub

# Deshacer el último cambio (por ejemplo, si no te gusta el orden nuevo)
sudo bash grub-minimo.sh --deshacer
```

Desde el menú del script también están «Elegir qué entradas se ven y en qué orden» y
«Cambiar el tiempo de espera». Así se ve la lista:

```
✦ Entradas del menú de arranque
     1) ✓ Kubuntu
     2) ✓ Windows Boot Manager (on /dev/nvme0n1p1)
     3) ✓ Ubuntu 24.04.1 LTS (24.04) (on /dev/nvme0n1p7)
     4) ✓ Advanced options for Ubuntu 24.04.1 LTS (24.04) (on /dev/nvme0n1p7)
     5) ✓ Fortnite - Secure Boot (experimental)

  Escribe los números de las que quieres ver, en el orden en que quieres verlas.
  Entradas: 2 1 5
```

Reglas de la lista, para que nunca te quedes sin poder entrar:

- **Kubuntu (el sistema desde el que usas el script) siempre tiene que estar.**
- La primera no puede ser un submenú («Advanced options…»), porque es la que arranca sola.
- Si más adelante aparece una entrada que no estaba en la lista (instalas otro sistema),
  se muestra **al final** para que la veas; vuelve a elegir si quieres ocultarla.
- Las que ocultas no se borran: siguen detectándose y vuelven con `--todas-las-entradas`.

La imagen, el estilo de iconos, las entradas elegidas y el tiempo de espera se recuerdan: al volver a ejecutar `--aplicar` se
mantienen hasta que los cambies. En el menú del script (`sudo bash grub-minimo.sh`)
están «Elegir imagen de fondo», que lista las imágenes de `Imagenes/` (o deja escribir
o arrastrar otra ruta), «Quitar la imagen de fondo» y «Elegir iconos grises o a color».

> El brillo de la pantalla del portátil (la retroiluminación) no lo controla GRUB, sino
> el firmware del equipo. El tema usa colores claros y la imagen a brillo completo.

Para convertir la imagen usa lo que haya en el equipo: ImageMagick, Pillow (python3-pil)
o ffmpeg. Si no hay ninguno, el script ofrece instalar `python3-pil`.

Recomendado: primero `--vista-previa`, revisar la lista y luego `--aplicar`.

## Cómo protege tu arranque

1. **Nada se borra ni se edita.** Las entradas se ocultan quitando el permiso de
   ejecución a sus generadores en `/etc/grub.d` (`20_memtest86+`, `30_uefi-firmware`).
   Para `10_linux` y para los generadores con entradas sin icono (p. ej. `40_custom`,
   donde suele estar Fortnite) se crea al lado un `<nombre>_minimo` que ejecuta el
   original sin cambiar su contenido y solo retoca su salida: quita el submenú
   «Advanced options» o añade `--class os` para el icono predeterminado. El arranque
   de Fortnite, shim y Secure Boot no se tocan.
2. **Respaldo antes de cada cambio** en `/var/backups/grub-minimo/<fecha>/`
   (`/etc/default/grub`, `/etc/default/grub.d`, `/etc/grub.d`, `grub.cfg` y `grubenv`).
   El primero se guarda también como `original` y nunca se borra.
3. **Prueba aislada.** El menú nuevo se genera con `grub-mkconfig` en un espacio de
   montaje privado: tu sistema no ve ningún cambio hasta que confirmas.
4. **Validación antes de instalar.** Se instala solo si:
   - `grub-script-check` no encuentra errores;
   - siguen todas las entradas que no se ocultan (Windows, Fortnite, otros sistemas);
   - la entrada de Kubuntu existe y su kernel e initrd están en disco;
   - la opción predeterminada apunta a una entrada que existe.
5. **Si algo falla al instalar, vuelve solo a como estaba** (archivos, permisos,
   estado y `grubenv`, desde el respaldo recién hecho). Y `--deshacer` vuelve a la
   configuración de antes del último cambio, probándola primero en el entorno aislado.
6. **Opción predeterminada estable.** Si arrancabas por número (p. ej. la 6.ª opción),
   se cambia por el nombre de esa entrada para que no apunte a otra al ocultar entradas.
7. **Instalación atómica y a prueba de cortes:** el `grub.cfg` nuevo se escribe aparte y se
   renombra al final; los archivos de `/etc/grub.d` también se escriben de golpe, y los
   cambios van en un orden en el que, aunque se vaya la luz a mitad, un `update-grub`
   posterior sigue generando Kubuntu y Windows (probado en 101 puntos de corte).
   Ctrl+C se ignora mientras se aplica.
8. **Actualizaciones futuras:** `update-grub` (al instalar kernels) sigue funcionando
   igual. Si una actualización de GRUB vuelve a mostrar las opciones ocultas, basta con
   ejecutar `--aplicar` otra vez; nunca se duplican entradas.
9. **Entradas y orden sin editar nada de GRUB.** Si eliges entradas, se crea
   `/etc/grub.d/10_menu_minimo`, que ejecuta los generadores originales (que quedan sin
   permiso de ejecución) y solo filtra y ordena lo que producen. Las entradas se
   reconocen por su identificador, así que un kernel nuevo no cambia nada. Si algo
   fallara, muestra todas las entradas tal cual en vez de dejar el menú vacío.
10. **Tiempo de espera** en `99-grub-minimo.cfg`: `GRUB_TIMEOUT`, `GRUB_TIMEOUT_STYLE=menu`
   y `GRUB_RECORDFAIL_TIMEOUT` (Ubuntu usa este último tras un arranque fallido y, en
   algunos equipos UEFI, siempre; si no se cambia, verías 30 s aunque elijas otro).

## Si algo sale mal

- **No te gusta el orden o el tiempo nuevo:** `--deshacer` (o elige otra vez). Solo
  devuelve lo que cambió GRUB-MINIMO: si mientras tanto se actualizó GRUB, sus archivos
  nuevos se quedan como están.
- **El menú no se ve bonito pero funciona:** usa `--restaurar` desde Kubuntu.
- **Con Secure Boot activado** el GRUB firmado de Ubuntu no deja cargar fuentes propias,
  así que el menú usa su letra de serie (monoespaciada); colores, iconos, orden y tiempo
  funcionan igual. Es solo aspecto.
- **Para entrar a Windows sin GRUB:** en el HP Victus pulsa **F9** al encender y elige
  «Windows Boot Manager».
- **Si Kubuntu no arranca** (no debería pasar): arranca con un USB de Kubuntu y ejecuta
  (cambia `nvme0n1pX` por la partición de Kubuntu):

  ```bash
  sudo mount /dev/nvme0n1pX /mnt
  sudo mount /dev/nvme0n1p1 /mnt/boot/efi
  for d in dev proc sys; do sudo mount --bind /$d /mnt/$d; done
  sudo chroot /mnt bash /home/luchcodedev/RP/GRUB-MINIMO/grub-minimo.sh --restaurar --si
  ```

- **Restauración manual exacta** del primer respaldo:

  ```bash
  sudo rm -f /etc/grub.d/*_minimo /etc/default/grub.d/99-grub-minimo.cfg
  sudo tar -C / -xpzf /var/backups/grub-minimo/original/respaldo.tar.gz
  sudo update-grub
  ```

## Archivos que crea

| Archivo | Para qué |
|---|---|
| `/boot/grub/themes/grub-minimo/` | El tema (theme.txt, fuentes, iconos) |
| `/etc/default/grub.d/99-grub-minimo.cfg` | Activa el tema y os-prober; guarda la opción predeterminada y el tiempo de espera |
| `/etc/grub.d/10_menu_minimo` | Solo si eliges entradas: muestra solo esas y en tu orden |
| `/etc/grub.d/10_linux_minimo` | Genera la entrada de Kubuntu sin el submenú «Advanced options» |
| `/etc/grub.d/<generador>_minimo` | Da el icono predeterminado a entradas sin icono (p. ej. `40_custom_minimo`) |
| `/var/backups/grub-minimo/` | Respaldos, estado, preferencias (entradas, espera, iconos) y tu imagen de fondo (`fondo.jpg`) |

## Estructura del proyecto

```
grub-minimo.sh               script principal
Imagenes/                    copia aquí las imágenes que quieras usar de fondo
tema/                        tema de GRUB listo para instalar
  theme.txt                  (con --fondo se le añade la imagen al instalarlo)
  icons/<clase>.png          iconos 32×32 por sistema (gris)
  icons-color/<clase>.png    los mismos con el color de cada sistema
  panel_*.png                panel translúcido (solo con imagen de fondo)
  select_{w,c,e}.png         píldora de la opción elegida
  noto-sans-{16,24}.pf2      fuentes en formato GRUB
herramientas/
  generar-recursos.py        regenera iconos, píldora y fuentes (Pillow + grub-mkfont)
docs/vista-previa.png
```

### Añadir o cambiar un icono

GRUB elige el icono por la primera clase de la entrada que tenga `icons/<clase>.png`;
`icons/os.png` es el icono predeterminado.
Para un sistema nuevo, añade un dibujo en `herramientas/generar-recursos.py`, ejecuta
`python3 herramientas/generar-recursos.py` y vuelve a `--aplicar`.

## Créditos

Fuente Noto Sans (SIL Open Font License 1.1). Iconos dibujados para este proyecto.
