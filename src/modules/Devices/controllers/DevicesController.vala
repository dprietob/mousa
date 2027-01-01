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
                        // Los ratones primero, sea cual sea el orden de conexión.
                        this.devices.sort((a, b) =>
                            (((DeviceInfo) b).kind == DeviceKind.MOUSE ? 1 : 0)
                            - (((DeviceInfo) a).kind == DeviceKind.MOUSE ? 1 : 0));
                        this.loading = false;
                        this.loaded();
                        return false;
                    });
                    return 0;
                });
            } catch (Error e) {
                warning("Could not start the discovery thread: %s", e.message);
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
                        warning("Could not open %s: %s", node.path, e.message);
                        continue;
                    }
                    if (sessions.length == 0) {
                        warning("%s (%s): no HID++ session", node.path, node.display_name());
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

            // El nombre lo da el propio dispositivo; si no responde, el que
            // publica el kernel (solo existe en conexiones directas).
            string? dev_name = client.device_name();
            if (dev_name != null && dev_name != "") {
                info.name = dev_name;
            } else if (session.node.is_receiver()) {
                info.name = _("Device in slot %d").printf(session.devnumber);
            } else {
                info.name = session.node.display_name();
            }
            info.kind = DeviceKind.from_code(client.device_type());
            info.model_ids = client.model_ids();
            info.connection = session.node.connection_name();
            info.node_path = session.node.path;
            info.slot = session.node.is_receiver() ? session.devnumber : 0;
            info.dpi = client.get_dpi();
            info.dpi_range = client.get_dpi_range();
            info.wheel = client.get_wheel();
            info.wheel_inverted = client.get_wheel_inverted();
            info.hosts = client.get_hosts();

            info.battery = client.battery_level();
            ControlInfo[] controls = new ListControlsAction(client).execute();
            if (client.thumb_wheel_index() >= 0) {
                var wheel = new ControlInfo();
                wheel.cid = ControlInfo.CID_THUMB_WHEEL;
                wheel.flags = ControlInfo.FLAG_DIVERTABLE;
                controls += wheel;
            }
            info.controls = controls;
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
