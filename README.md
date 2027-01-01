# Mousa

Alternativa libre a Logi Options+ para configurar dispositivos Logitech
(MX Master 3S, MX Keys, ...) en Linux, implementada desde cero en Vala.

Sin dependencias de otras aplicaciones de configuración: habla directamente
con el protocolo HID++ 2.0 sobre `/dev/hidraw*` y,
en fases posteriores, inyecta teclas/botones con `/dev/uinput`.

## Compilar (Fedora)

```sh
sudo dnf install meson ninja-build vala gtk4-devel libadwaita-devel
meson setup build
ninja -C build
```

## Permisos

La aplicación necesita acceso a los nodos `hidraw` de Logitech y a
`/dev/uinput`. La regla incluida concede ambos al grupo `input`:

```sh
sudo cp packaging/99-mousa.rules /etc/udev/rules.d/
sudo cp packaging/mousa.conf /etc/tmpfiles.d/
sudo cp packaging/uinput.conf /etc/modules-load.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG input $USER   # re-inicia sesión después
sudo modprobe uinput           # aplica ya el grupo a /dev/uinput
```

El grupo `input` solo entra en vigor al iniciar sesión: en una terminal ya
abierta ejecuta `newgrp input` antes de usar `mousa-probe`. Compruébalo con
`ls -l /dev/hidraw*` (deben salir `root input` con permisos `0660`).

Notas por transporte:

- El receptor Bolt expone varias interfaces `hidraw`; la que responde a
  HID++ es una de ellas (los dispositivos emparejados ocupan los slots
  `0x01`–`0x06`; el MX Master 3S responde en el `0x02`).
- Los teclados Bluetooth no tienen `idVendor` USB en sysfs: la regla los
  casa por el `modalias` del dispositivo HID padre.
- `/dev/uinput` no basta con la regla udev: el módulo `uinput` no se carga
  en el arranque, así que el dispositivo no genera el evento que aplicaría
  el grupo (y `udevadm trigger` ignora los virtuales). Por eso el paquete
  incluye también `modules-load.d` (carga el módulo al arrancar) y una
  línea `tmpfiles.d` que ajusta el nodo en cada arranque. Sin reiniciar,
  `sudo modprobe uinput` lo deja aplicado al momento.
```

## Uso

```sh
./build/mousa            # GUI (GTK4)
./build/mousa-probe --list     # enumera nodos HID vía sysfs (sin privilegios)
./build/mousa-probe --probe    # ping HID++ y lista de features por dispositivo
./build/mousa-probe --controls # además, tabla de controles REPROG_CONTROLS_V4
./build/mousa-probe --uinput-test  # crea y destruye un dispositivo virtual
./build/mousa-probe --self-test  # prueba el cliente HID++ con transporte simulado
# Desvía un control y escucha sus notificaciones (pulsar físicamente el botón):
./build/mousa-probe --divert-listen /dev/hidraw2 0x02 0x53 30
# Demo extremo a extremo: Back (0x53) desviado -> BTN_SIDE vía uinput
./build/mousa-probe --remap-demo /dev/hidraw2 0x02 0x53 90
```

## Daemon en segundo plano (systemd --user)

```sh
cp build/mousa-daemon ~/.local/bin/
sed "s|/usr/local/bin|$HOME/.local/bin|" build/mousa.service \
    > ~/.config/systemd/user/mousa.service
systemctl --user daemon-reload
systemctl --user enable --now mousa.service
journalctl --user -u mousa.service -f   # logs del daemon
```

La GUI guarda en `~/.config/mousa/mappings.json` el perfil activo de cada
dispositivo, que es lo único que lee el daemon. Los demás perfiles están en
`~/.config/mousa/profiles/<dispositivo>/`. Al guardar o cambiar de perfil, la
GUI reinicia el servicio si está en marcha o habilitado.

Cada mapeo del JSON desvía ese control al arrancar el daemon y traduce sus
pulsaciones a la acción configurada (`key`, `combo`, `mouse_button`,
`scroll`, `macro`, `command`, `none`). La rueda horizontal usa
`"cid": "thumb_wheel"` y una acción por sentido de giro en `gestures`
(`up` y `down`). Al parar el servicio se restauran
los desvíos. Hay un ejemplo en `packaging/mappings.example.json`.

El daemon configura los dispositivos ausentes cuando aparecen y vuelve a
aplicar el perfil a los que se apagan, cambian de equipo o se reconectan.

Sin systemd: `mousa-daemon [--config RUTA] [--duration SEG]`.

## Perfiles por aplicación

Al añadir un perfil se puede limitar a unas aplicaciones: sustituye las
acciones del perfil general mientras una de ellas está en primer plano. Los
ajustes del teclado son siempre los del general.

GNOME no comunica la aplicación en uso a otros programas, así que lo hace una
extensión propia (GNOME 51). Publica en el bus de sesión solo el identificador
de la aplicación, sin títulos ni contenido:

```sh
mkdir -p ~/.local/share/gnome-shell/extensions
cp -r packaging/gnome-extension/mousa@io.github.dprietob.mousa ~/.local/share/gnome-shell/extensions/
# cerrar sesión y volver a entrar
gnome-extensions enable mousa@io.github.dprietob.mousa
```

## Estructura

Igual que en el resto de proyectos de la carpeta: módulos por dominio en
`src/modules/<Módulo>/{models,services,actions,controllers,ui,validators}`,
namespace por módulo, una clase por fichero, y `Main.vala`/`Window.vala`
en la raíz de `src/`.

- `src/modules/Hidpp/` — transporte hidraw y cliente HID++ 2.0.
- `src/modules/Devices/` — modelo de nodo HID y descubrimiento por sysfs.
- `src/modules/Remapping/` — perfiles, acciones, daemon y sus editores.
- `data/devices/` — imagen y zonas clicables de cada modelo (ver su README).
- `src/ProbeMain.vala` — herramienta de diagnóstico (`mousa-probe`).

## Estado

- [x] Descubrimiento de dispositivos (sysfs) y transporte hidraw
- [x] Cliente HID++ 2.0: ping, GetFeature, enumeración FEATURE_SET
- [x] GUI inicial con la lista de dispositivos detectados
- [x] Lectura de controles `REPROG_CONTROLS_V4` (ambos dispositivos, verificada)
- [x] Desvío/restauración de controles y device virtual `uinput` (creación verificada)
- [x] Traducción de notificaciones divertidas a acciones vía uinput
      (demo verificada: Back del MX Master 3S -> BTN_SIDE, retroceso en el navegador)
- [x] Daemon (`mousa-daemon`) con configuración JSON de mapeos por dispositivo
      (verificado: Forward del MX Master 3S -> `KEY_VOLUMEUP` vía daemon)
- [x] Gestos del Gesture Button (RAW_XY acumulado -> acción por dirección,
      con la acción normal como fallback en pulsación simple)
- [x] Teclado MX Keys: desvío de teclas especiales Fn (verificado: Fn+F7 ->
      `KEY_VOLUMEUP`) y ajustes BACKLIGHT2 / FnSwap / teclas desactivables / SO
- [x] Perfiles por aplicación (con extensión de GNOME Shell)
- [x] GUI (`mousa`): imagen del dispositivo con zonas clicables, editor de
      acciones con captura de teclas, gestos y ajustes de teclado
- [x] Nombre, modelo, conexión, DPI, batería y equipos emparejados leídos del
      dispositivo
- [x] Rueda horizontal: una acción por sentido de giro
- [x] Varios perfiles por dispositivo (añadir, eliminar y cargar)
- [x] Reconexión automática del daemon (probada con un receptor simulado:
      `meson test -C build`)
