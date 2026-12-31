namespace Mousa.Hidpp
{

    // Estado BACKLIGHT2 (0x1982), leído con "<BBBHBHHH" (little-endian).
    public class BacklightInfo : Object
    {

        public bool enabled;
        public uint8 options;
        public uint8 supported;
        public uint16 effects;
        public uint8 level;
        public uint16 duration_hands_out;
        public uint16 duration_hands_in;
        public uint16 duration_powered;

        // Modo de iluminación: 0 = activada, 1 = automática, 3 = manual.
        public int mode()
        {
            return (this.options >> 3) & 0x03;
        }

        public bool auto_supported()
        {
            return (this.supported & 0x08) != 0;
        }

        public bool temp_supported()
        {
            return (this.supported & 0x10) != 0;
        }

        public bool perm_supported()
        {
            return (this.supported & 0x20) != 0;
        }

        public string to_string()
        {
            return "backlight enabled=%s mode=%d level=%d supported=0x%02X".printf(
                this.enabled.to_string(), this.mode(), this.level, this.supported);
        }
    }
}
