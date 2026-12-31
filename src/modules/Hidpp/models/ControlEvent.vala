namespace LogiLinux.Hidpp
{

    public enum ControlEventKind
    {
        KEY_PRESS,
        KEY_RELEASE,
        RAW_XY
    }

    // Notificación de un control divertido (REPROG_CONTROLS_V4):
    //   función 0: cid del control pulsado (0x0000 = soltado)
    //   función 1: dx/dy i16 BE mientras el control está pulsado (RAW_XY)
    public class ControlEvent : Object
    {

        public ControlEventKind kind;
        public uint16 cid;
        public int16 dx;
        public int16 dy;

        public string to_string()
        {
            switch (this.kind) {
            case ControlEventKind.KEY_PRESS:
                return "press cid=0x%04X".printf(this.cid);
            case ControlEventKind.KEY_RELEASE:
                return "release";
            case ControlEventKind.RAW_XY:
                return "rawxy dx=%d dy=%d".printf(this.dx, this.dy);
            default:
                return "unknown";
            }
        }
    }
}
