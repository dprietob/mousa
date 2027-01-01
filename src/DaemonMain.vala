using Mousa.Remapping;
using Mousa.Input;

// mousa-daemon: aplica el perfil de remapeo y traduce eventos en segundo plano.
//
//   mousa-daemon [--config RUTA] [--duration SEG]
//
// Los dispositivos ausentes se configuran cuando aparecen y los que vuelven,
// de nuevo.
//
// Sin --duration corre hasta recibir SIGINT/SIGTERM (pensado para el
// servicio systemd --user). --duration existe para pruebas acotadas.
int main(string[] args)
{
    string config_path = Path.build_filename(
        Environment.get_home_dir(), ".config", "mousa", "mappings.json");
    int duration = 0;

    for (int i = 1; i < args.length; i++) {
        if (args[i] == "--config" && i + 1 < args.length) {
            config_path = args[++i];
        } else if (args[i].has_prefix("--config=")) {
            config_path = args[i].substring("--config=".length);
        } else if (args[i] == "--duration" && i + 1 < args.length) {
            duration = int.parse(args[++i]);
        } else if (args[i].has_prefix("--duration=")) {
            duration = int.parse(args[i].substring("--duration=".length));
        }
    }

    RemapProfile profile;
    try {
        profile = RemapProfile.load_from_file(config_path);
    } catch (Error e) {
        stderr.printf("No se pudo cargar %s: %s\n", config_path, e.message);
        return 2;
    }
    stdout.printf("Perfil cargado: %d mapeos desde %s\n", profile.mappings.length, config_path);
    foreach (var mapping in profile.mappings) {
        stdout.printf("  %s\n", mapping.to_string());
    }

    if (profile.device_ids().length == 0) {
        stdout.printf("El perfil no configura ningún dispositivo; nada que hacer.\n");
        return 0;
    }

    var injector = new UinputInjector();
    try {
        injector.create("Mousa Remap");
    } catch (Error e) {
        stderr.printf("uinput: %s\n", e.message);
        return 2;
    }

    var controller = new RemapDaemonController(profile, new ActionExecutor(injector));
    try {
        controller.start();
    } catch (Error e) {
        stderr.printf("El daemon no pudo arrancar: %s\n", e.message);
        injector.destroy();
        return 1;
    }

    stdout.flush(); // con systemd la salida no es un terminal

    var loop = new MainLoop(null, false);
    GLib.Unix.signal_add(Posix.SIGINT, () => {
        loop.quit();
        return true;
    });
    GLib.Unix.signal_add(Posix.SIGTERM, () => {
        loop.quit();
        return true;
    });
    if (duration > 0) {
        GLib.Timeout.add_seconds((uint) duration, () => {
            loop.quit();
            return false;
        });
    }
    loop.run();

    controller.stop();
    injector.destroy();
    stdout.printf("Daemon detenido; desvíos restaurados.\n");
    return 0;
}
