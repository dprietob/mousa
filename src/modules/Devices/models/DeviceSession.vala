using LogiLinux.Hidpp;

namespace LogiLinux.Devices
{

    // Conexión abierta con un dispositivo HID++ (slot de receptor o directo).
    // device_id es la clave que usa la configuración de mapeos:
    //   «046d:b35b»        dispositivo directo (Bluetooth/USB)
    //   «046d:c548/2»      dispositivo en el slot 2 del receptor Bolt
    public class DeviceSession : Object
    {

        public string device_id { get; set; default = ""; }
        public HidNode node { get; set; }
        public uint8 devnumber { get; set; default = 0; }
        public string protocol { get; set; default = ""; }
        public Hidpp20Client client { get; set; }

        private HidppTransport transport;

        public DeviceSession(HidNode node, uint8 devnumber, HidppTransport transport,
            Hidpp20Client client, string protocol)
        {
            this.node = node;
            this.devnumber = devnumber;
            this.transport = transport;
            this.client = client;
            this.protocol = protocol;
            if (node.is_receiver()) {
                this.device_id = "%04x:%04x/%d".printf(node.vid, node.pid, devnumber);
            } else {
                this.device_id = "%04x:%04x".printf(node.vid, node.pid);
            }
        }

        public void close()
        {
            this.transport = null;
            this.client = null;
        }
    }
}
