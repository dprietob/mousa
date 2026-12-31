# Logi Linux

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
sudo cp packaging/99-logi-linux.rules /etc/udev/rules.d/
sudo cp packaging/logi-linux.tmpfiles /etc/tmpfiles.d/
sudo cp packaging/uinput.modules-load /etc/modules-load.d/
sudo udevadm control --reload-rules && sudo udevadm trigger
sudo usermod -aG input $USER   # re-inicia sesión después
sudo modprobe uinput           # aplica ya el grupo a /dev/uinput
```

El grupo `input` solo entra en vigor al iniciar sesión: en una terminal ya
abierta ejecuta `newgrp input` antes de usar `logi-probe`. Compruébalo con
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
./build/logi-linux            # GUI (GTK4)
./build/logi-probe --list     # enumera nodos HID vía sysfs (sin privilegios)
./build/logi-probe --probe    # ping HID++ y lista de features por dispositivo
./build/logi-probe --controls # además, tabla de controles REPROG_CONTROLS_V4
./build/logi-probe --uinput-test  # crea y destruye un dispositivo virtual
./build/logi-probe --self-test  # prueba el cliente HID++ con transporte simulado
# Desvía un control y escucha sus notificaciones (pulsar físicamente el botón):
./build/logi-probe --divert-listen /dev/hidraw2 0x02 0x53 30
# Demo extremo a extremo: Back (0x53) desviado -> BTN_SIDE vía uinput
./build/logi-probe --remap-demo /dev/hidraw2 0x02 0x53 90
```

## Estructura

Igual que en el resto de proyectos de la carpeta: módulos por dominio en
`src/modules/<Módulo>/{models,services,actions,controllers,ui,validators}`,
namespace por módulo, una clase por fichero, y `Main.vala`/`Window.vala`
en la raíz de `src/`.

- `src/modules/Hidpp/` — transporte hidraw y cliente HID++ 2.0.
- `src/modules/Devices/` — modelo de nodo HID y descubrimiento por sysfs.
- `src/ProbeMain.vala` — herramienta de diagnóstico (`logi-probe`).

## Estado

- [x] Descubrimiento de dispositivos (sysfs) y transporte hidraw
- [x] Cliente HID++ 2.0: ping, GetFeature, enumeración FEATURE_SET
- [x] GUI inicial con la lista de dispositivos detectados
- [x] Lectura de controles `REPROG_CONTROLS_V4` (ambos dispositivos, verificada)
- [x] Desvío/restauración de controles y device virtual `uinput` (creación verificada)
- [x] Traducción de notificaciones divertidas a acciones vía uinput
      (demo verificada: Back del MX Master 3S -> BTN_SIDE, retroceso en el navegador)
- [ ] Gestos (botón Gesture + RAW_XY), macros y perfiles por aplicación
- [ ] Daemon persistente y perfiles por dispositivo/aplicación
- [ ] GUI de configuración tipo Logi Options (ratón y teclado)
