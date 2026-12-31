namespace LogiLinux.Remapping
{

    public enum RemapActionKind
    {
        NONE,
        KEY,
        COMBO,
        MOUSE_BUTTON,
        SCROLL,
        MACRO,
        COMMAND
    }

    // Acción asignada a un control desviado. En JSON:
    //   {"type":"key","key":"KEY_VOLUMEUP"}
    //   {"type":"combo","keys":["KEY_LEFTCTRL","KEY_C"]}
    //   {"type":"mouse_button","button":"BTN_SIDE"}
    //   {"type":"scroll","delta":-1}
    //   {"type":"macro","keys":["KEY_C","KEY_V"]}   (pulsaciones en secuencia)
    //   {"type":"command","command":"xdg-open ."}
    //   {"type":"none"}
    public class RemapAction : Object
    {

        public RemapActionKind kind { get; set; default = RemapActionKind.NONE; }
        public uint16 key_code { get; set; default = 0; }
        public uint16[] combo_codes = {};
        public uint16 mouse_button { get; set; default = 0; }
        public int scroll_delta { get; set; default = 0; }
        public uint16[] macro_codes = {};
        public string command { get; set; default = ""; }

        public string to_string()
        {
            switch (this.kind) {
            case RemapActionKind.KEY:
                return "key 0x%03X".printf(this.key_code);
            case RemapActionKind.COMBO:
                return "combo %d teclas".printf(this.combo_codes.length);
            case RemapActionKind.MOUSE_BUTTON:
                return "mouse_button 0x%03X".printf(this.mouse_button);
            case RemapActionKind.SCROLL:
                return "scroll %+d".printf(this.scroll_delta);
            case RemapActionKind.MACRO:
                return "macro %d pasos".printf(this.macro_codes.length);
            case RemapActionKind.COMMAND:
                return "command «%s»".printf(this.command);
            default:
                return "none";
            }
        }
    }
}
