using Mousa.Hidpp;
using Mousa.Remapping;

namespace Mousa.Devices
{

    // Descubre los dispositivos en un hilo (el escaneo HID++ tarda segundos)
    // y publica snapshots DeviceInfo en un ListStore para la GUI. Las
    // sesiones HID++ se cierran tras leer: la GUI no compite con el daemon.
    public class DevicesController : Object
    {

        public ListStore devices { get; private set; }
        public signal void loaded();

        private bool loading = false;

        public DevicesController()
        {
            this.devices = new ListStore(typeof(DeviceInfo));
        }

        public void load_async()
        {
            if (this.loading) {
                return;
            }
            this.loading = true;
            try {
                new Thread<int>(null, () => {
                    DeviceInfo[] infos = this.load_all();
                    Idle.add(() => {
                        this.devices.remove_all();
                        foreach (DeviceInfo info in infos) {
                            this.devices.append(info);
                        }
                        this.loading = false;
                        this.loaded();
                        return false;
                    });
                    return 0;
                });
            } catch (Error e) {
                warning("No se pudo lanzar el hilo de descubrimiento: %s", e.message);
                this.loading = false;
            }
        }

        private DeviceInfo[] load_all()
        {
            DeviceInfo[] infos = {};
            Array<HidNode> nodes = DeviceDiscovery.discover();
            // Primero los directos (el teclado BT responde rápido si está
            // despierto) y después los receptores (escaneo de interfaces lento).
            for (int pass = 0; pass < 2; pass++) {
                for (int i = 0; i < (int) nodes.length; i++) {
                    HidNode node = nodes.index(i);
                    if (node.vid != 0x046D) {
                        continue;
                    }
                    bool is_receiver = node.is_receiver();
                    if ((pass == 0 && is_receiver) || (pass == 1 && !is_receiver)) {
                        continue;
                    }
                    DeviceSession[] sessions;
                    try {
                        sessions = DeviceConnector.connect_node(node);
                    } catch (Error e) {
                        warning("No se pudo abrir %s: %s", node.path, e.message);
                        continue;
                    }
                    if (sessions.length == 0) {
                        warning("%s (%s): sin sesión HID++", node.path, node.display_name());
                        continue;
                    }
                    foreach (DeviceSession session in sessions) {
                        infos += this.snapshot(session);
                        session.close();
                    }
                }
            }
            return infos;
        }

        private DeviceInfo snapshot(DeviceSession session)
        {
            Hidpp20Client client = session.client;
            var info = new DeviceInfo();
            info.device_id = session.device_id;

            string? dev_name = client.device_name();
            if (dev_name != null && dev_name != "") {
                info.name = dev_name;
            } else if (session.node.is_receiver()) {
                info.name = "Dispositivo en slot %d".printf(session.devnumber);
            } else {
                info.name = session.node.display_name();
            }

            if (session.node.is_receiver()) {
                info.subtitle = "Logi Bolt · slot %d · %s".printf(session.devnumber, session.node.path);
            } else {
                info.subtitle = "%s · %s".printf(session.node.transport, session.node.path);
            }

            info.battery = client.battery_level();
            info.controls = new ListControlsAction(client).execute();
            info.backlight = client.get_backlight();
            info.fn_swap = client.get_fn_swap();
            info.disable_supported = client.get_disable_supported();
            info.disable_mask = client.get_disable_mask();
            info.os_descriptors = client.get_os_descriptors();
            info.platform = client.get_platform();
            return info;
        }
    }
}
