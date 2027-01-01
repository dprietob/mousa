<img src="data/icons/scalable/apps/io.github.dprietob.mousa.svg?raw=true" width="128" alt="Mousa icon">

# Mousa

Configure Logitech mice and keyboards on Linux, from a picture of the device.

Mousa is a native GNOME app that talks to the devices directly, using the
HID++ protocol. It needs no other configuration tool, account or network access.

Mousa lets you:

- Assign keys, shortcuts, macros, commands or mouse buttons to the buttons of
  the mouse and the special keys of the keyboard
- Use gestures with the gesture button and actions with the horizontal wheel
- Set the pointer speed, the wheel behavior and direction, the keyboard
  backlight, the Fn behavior and the keys to disable
- Keep several profiles per device and switch them with the application in use
- See the battery and the computers paired with the device

Available in English and Spanish, with light and dark styles.

Tested with the MX Master 3S (Logi Bolt) and the MX Keys (Bluetooth). Other
HID++ 2.0 devices may work, without a picture until one is added: see
[data/devices/README.md](data/devices/README.md).

Mousa is an independent project, not affiliated with or endorsed by Logitech.

## Installing on Fedora

Build the package with `packaging/mousa.spec`, install it and enable the
service, which is what applies the configuration:

```sh
sudo dnf install ./mousa-*.x86_64.rpm
systemctl --user enable --now mousa.service
```

The package includes the udev rules, so no groups or manual permissions are
needed.

### Profiles per application

GNOME does not tell other programs which application is in the foreground, so
Mousa includes a small extension (GNOME 51). It only shares the identifier of
the application on the session bus: no titles or contents. Log out, log in
again and run:

```sh
gnome-extensions enable mousa@io.github.dprietob.mousa
```

## Building from source

```sh
sudo dnf install meson gcc vala gettext gtk4-devel libadwaita-devel json-glib-devel
meson setup build
ninja -C build
./build/mousa
meson test -C build
```

`sudo meson install -C build` installs it system-wide. The udev rules apply
after `sudo udevadm control --reload && sudo udevadm trigger`, and `uinput` is
loaded at boot (`sudo modprobe uinput` to load it now).

## How it works

- `mousa` edits the configuration in `~/.config/mousa/`. `mappings.json` holds
  the general profile in use and those linked to applications, and is the only
  file the service reads. The rest are in `profiles/<device>/`.
- `mousa-daemon` applies that configuration, translates the events of the
  device into actions through `/dev/uinput` and configures the devices again
  when they reconnect. It restores the controls when it stops.
  Logs: `journalctl --user -u mousa.service -f`.
- `mousa-probe` is a diagnostic tool (`--list`, `--probe`, `--controls`).

There is a sample configuration in `packaging/mappings.example.json`.

The code is organized in modules, `src/modules/<Module>/{models,services,actions,controllers,ui}`:

- `Hidpp`: hidraw transport and HID++ client
- `Devices`: discovery, device pictures and settings
- `Remapping`: profiles, actions, daemon and their editors
- `Input`: virtual input device
- `Focus`: application in the foreground

## Translating

Add the language to `po/LINGUAS`, create `po/<language>.po` from `po/mousa.pot`
and check it with `msgfmt --check`. After changing texts in the code, run
`ninja -C build mousa-pot mousa-update-po`.

## License

[GPL-3.0-or-later](LICENSE)
