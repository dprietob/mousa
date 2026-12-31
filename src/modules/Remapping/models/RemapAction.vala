namespace Mousa.Remapping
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

        public static RemapAction key(uint16 code)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.KEY;
            action.key_code = code;
            return action;
        }

        public static RemapAction combo(uint16[] codes)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.COMBO;
            action.combo_codes = codes;
            return action;
        }

        public static RemapAction button(uint16 code)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.MOUSE_BUTTON;
            action.mouse_button = code;
            return action;
        }

        public bool equals(RemapAction other)
        {
            return this.kind == other.kind
                && this.key_code == other.key_code
                && this.mouse_button == other.mouse_button
                && this.scroll_delta == other.scroll_delta
                && this.command == other.command
                && same_codes(this.combo_codes, other.combo_codes)
                && same_codes(this.macro_codes, other.macro_codes);
        }

        private static bool same_codes(uint16[] a, uint16[] b)
        {
            if (a.length != b.length) {
                return false;
            }
            for (int i = 0; i < a.length; i++) {
                if (a[i] != b[i]) {
                    return false;
                }
            }
            return true;
        }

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
