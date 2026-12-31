namespace Mousa.Hidpp
{

    public enum ControlEventKind
    {
        STATE_CHANGED,
        RAW_XY,
        THUMB_WHEEL
    }

    // Notificación de controles divertidos (REPROG_CONTROLS_V4):
    //   función 0: lista de cids actualmente pulsados (u16 BE, 0 = fin de
    //              lista; en ratón suele haber uno solo, en teclado viene
    //              el Fn (0x0034) más la tecla especial, p. ej. 0x00E3).
    //   función 1: dx/dy i16 BE mientras el control está pulsado (RAW_XY).
    public class ControlEvent : Object
    {

        public ControlEventKind kind;
        public uint16[] pressed_cids = {};
        public int16 dx;
        public int16 dy;
        // Giro de la rueda del pulgar desde el último evento.
        public int16 rotation;

        // Primer cid pulsado (compatibilidad con usos simples de un control).
        public uint16 cid
        {
            get
            {
                return this.pressed_cids.length > 0 ? this.pressed_cids[0] : 0;
            }
        }

        public bool contains(uint16 check_cid)
        {
            foreach (uint16 cid in this.pressed_cids) {
                if (cid == check_cid) {
                    return true;
                }
            }
            return false;
        }

        public string to_string()
        {
            if (this.kind == ControlEventKind.RAW_XY) {
                return "rawxy dx=%d dy=%d".printf(this.dx, this.dy);
            }
            if (this.kind == ControlEventKind.THUMB_WHEEL) {
                return "thumbwheel %+d".printf(this.rotation);
            }
            var sb = new StringBuilder();
            sb.append("pressed=[");
            bool first = true;
            foreach (uint16 cid in this.pressed_cids) {
                if (!first) {
                    sb.append(", ");
                }
                sb.append_printf("0x%04X", cid);
                first = false;
            }
            sb.append("]");
            return sb.str;
        }
    }
}
