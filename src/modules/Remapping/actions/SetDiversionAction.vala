using LogiLinux.Hidpp;

namespace LogiLinux.Remapping
{

    // Desvía (o restaura) un control: una vez divertido, sus pulsaciones
    // dejan de generar el evento HID estándar y llegan como notificaciones
    // HID++ que el daemon puede traducir a acciones.
    public class SetDiversionAction : Object
    {

        private Hidpp20Client client;

        public SetDiversionAction(Hidpp20Client client)
        {
            this.client = client;
        }

        public bool execute(uint16 cid, bool diverted)
        {
            int feat_idx = this.client.reprog4_index();
            if (feat_idx < 0) {
                return false;
            }
            return this.client.set_diverted(feat_idx, cid, diverted);
        }

        // Con RAW_XY el ratón también reporta los movimientos XY mientras
        // el control está pulsado (necesario para los gestos).
        public bool execute_raw_xy(uint16 cid, bool raw_xy)
        {
            int feat_idx = this.client.reprog4_index();
            if (feat_idx < 0) {
                return false;
            }
            return this.client.set_raw_xy(feat_idx, cid, raw_xy);
        }
    }
}
