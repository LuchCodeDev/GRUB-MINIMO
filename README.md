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
```

La imagen y el estilo de iconos se recuerdan: al volver a ejecutar `--aplicar` se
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
5. **Opción predeterminada estable.** Si arrancabas por número (p. ej. la 6.ª opción),
   se cambia por el nombre de esa entrada para que no apunte a otra al ocultar entradas.
6. **Instalación atómica:** el `grub.cfg` nuevo se escribe aparte y se renombra al final.
7. **Actualizaciones futuras:** `update-grub` (al instalar kernels) sigue funcionando
   igual. Si una actualización de GRUB vuelve a mostrar las opciones ocultas, basta con
   ejecutar `--aplicar` otra vez; nunca se duplican entradas.

## Si algo sale mal

- **El menú no se ve bonito pero funciona:** usa `--restaurar` desde Kubuntu.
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
| `/etc/default/grub.d/99-grub-minimo.cfg` | Activa el tema y os-prober; guarda la opción predeterminada |
| `/etc/grub.d/10_linux_minimo` | Genera la entrada de Kubuntu sin el submenú «Advanced options» |
| `/etc/grub.d/<generador>_minimo` | Da el icono predeterminado a entradas sin icono (p. ej. `40_custom_minimo`) |
| `/var/backups/grub-minimo/` | Respaldos, estado y tu imagen de fondo ya preparada (`fondo.jpg`) |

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
