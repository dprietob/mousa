using Mousa.Hidpp;

namespace Mousa.Devices
{

    // Abre sesiones HID++ con los dispositivos detrás de un nodo hidraw.
    // En un receptor hay que encontrar primero su interfaz HID++ (las demás
    // son teclado/ratón/DJ): se identifica porque al hacer ping al slot 1
    // el receptor contesta (éxito, o trama de error si el slot está vacío),
    // mientras que en el resto hay silencio total. Los dispositivos BT
    // directos solo aceptan tramas largas y tardan en despertar.
    public class DeviceConnector : Object
    {

        public static DeviceSession[] connect_node(HidNode node) throws Error
        {
            var transport = new HidrawTransport(node.path);
            if (node.is_receiver()) {
                return connect_receiver(node, transport);
            }
            return connect_direct(node, transport);
        }

        private static DeviceSession[] connect_direct(HidNode node, HidrawTransport transport)
        {
            // Reintentos: un periférico Bluetooth dormido puede tardar en
            // despertar más que un ping (el primero lo despierta).
            for (int attempt = 0; attempt < 3; attempt++) {
                foreach (uint8 devnum in new uint8[] { 0xFF, 0x00 }) {
                    var client = new Hidpp20Client(transport, devnum);
                    client.force_long = true;
                    string? proto = client.ping(3000);
                    if (proto != null) {
                        return { new DeviceSession(node, devnum, transport, client, proto) };
                    }
                }
            }
            return {};
        }

        private static DeviceSession[] connect_receiver(HidNode node, HidrawTransport transport)
        {
            // Identificar la interfaz HID++: ping paciente al slot 1.
            string? first_proto = null;
            bool is_hidpp_iface = false;
            for (int attempt = 0; attempt < 3 && !is_hidpp_iface; attempt++) {
                var first = new Hidpp20Client(transport, 1);
                first_proto = first.ping(1500);
                is_hidpp_iface = first_proto != null || first.last_error_code >= 0;
            }
            if (!is_hidpp_iface) {
                return {};
            }

            DeviceSession[] sessions = {};
            if (first_proto != null) {
                var first = new Hidpp20Client(transport, 1);
                sessions += new DeviceSession(node, 1, transport, first, first_proto);
            }
            for (uint8 slot = 1; slot <= 6; slot++) {
                if (slot == 1 && first_proto != null) {
                    continue;
                }
                // Paciente: un dispositivo dormido tarda en despertar por radio.
                string? proto = null;
                Hidpp20Client? client = null;
                for (int attempt = 0; attempt < 3 && proto == null; attempt++) {
                    client = new Hidpp20Client(transport, slot);
                    proto = client.ping(1500);
                }
                if (proto != null && client != null) {
                    sessions += new DeviceSession(node, slot, transport, client, proto);
                }
            }
            return sessions;
        }
    }
}
