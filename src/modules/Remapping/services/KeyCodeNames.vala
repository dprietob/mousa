namespace LogiLinux.Remapping
{

    // Resuelve nombres de teclas/botones («KEY_VOLUMEUP», «BTN_SIDE», «A»,
    // «LEFTCTRL»...) a códigos del núcleo. Devuelve -1 si no se reconoce.
    // También acepta el código numérico en texto («115»).
    public class KeyCodeNames : Object
    {

        public static int code_for_name(string name)
        {
            string n = name.strip().ascii_up();
            if (n.length == 0) {
                return -1;
            }
            // Código numérico directo
            bool numeric = true;
            for (int idx = 0; idx < n.length; idx++) {
                unichar c = n[idx];
                if (c < '0' || c > '9') {
                    numeric = false;
                    break;
                }
            }
            if (numeric) {
                return int.parse(n);
            }
            if (n.has_prefix("KEY_")) {
                n = n.substring(4);
            }

            switch (n) {
            case "BTN_LEFT": case "LEFT_BUTTON": return Linux.Input.BTN_LEFT;
            case "BTN_RIGHT": case "RIGHT_BUTTON": return Linux.Input.BTN_RIGHT;
            case "BTN_MIDDLE": case "MIDDLE_BUTTON": return Linux.Input.BTN_MIDDLE;
            case "BTN_SIDE": case "SIDE": return Linux.Input.BTN_SIDE;
            case "BTN_EXTRA": case "EXTRA": return Linux.Input.BTN_EXTRA;
            case "A": return Linux.Input.KEY_A;
            case "B": return Linux.Input.KEY_B;
            case "C": return Linux.Input.KEY_C;
            case "D": return Linux.Input.KEY_D;
            case "E": return Linux.Input.KEY_E;
            case "F": return Linux.Input.KEY_F;
            case "G": return Linux.Input.KEY_G;
            case "H": return Linux.Input.KEY_H;
            case "I": return Linux.Input.KEY_I;
            case "J": return Linux.Input.KEY_J;
            case "K": return Linux.Input.KEY_K;
            case "L": return Linux.Input.KEY_L;
            case "M": return Linux.Input.KEY_M;
            case "N": return Linux.Input.KEY_N;
            case "O": return Linux.Input.KEY_O;
            case "P": return Linux.Input.KEY_P;
            case "Q": return Linux.Input.KEY_Q;
            case "R": return Linux.Input.KEY_R;
            case "S": return Linux.Input.KEY_S;
            case "T": return Linux.Input.KEY_T;
            case "U": return Linux.Input.KEY_U;
            case "V": return Linux.Input.KEY_V;
            case "W": return Linux.Input.KEY_W;
            case "X": return Linux.Input.KEY_X;
            case "Y": return Linux.Input.KEY_Y;
            case "Z": return Linux.Input.KEY_Z;
            case "0": return Linux.Input.KEY_0;
            case "1": return Linux.Input.KEY_1;
            case "2": return Linux.Input.KEY_2;
            case "3": return Linux.Input.KEY_3;
            case "4": return Linux.Input.KEY_4;
            case "5": return Linux.Input.KEY_5;
            case "6": return Linux.Input.KEY_6;
            case "7": return Linux.Input.KEY_7;
            case "8": return Linux.Input.KEY_8;
            case "9": return Linux.Input.KEY_9;
            case "KEY_ESC": case "ESC": case "ESCAPE": return Linux.Input.KEY_ESC;
            case "KEY_ENTER": case "ENTER": return Linux.Input.KEY_ENTER;
            case "KEY_TAB": case "TAB": return Linux.Input.KEY_TAB;
            case "KEY_SPACE": case "SPACE": return Linux.Input.KEY_SPACE;
            case "KEY_BACKSPACE": case "BACKSPACE": return Linux.Input.KEY_BACKSPACE;
            case "KEY_DELETE": case "DELETE": case "DEL": return Linux.Input.KEY_DELETE;
            case "KEY_INSERT": case "INSERT": return Linux.Input.KEY_INSERT;
            case "KEY_HOME": case "HOME": return Linux.Input.KEY_HOME;
            case "KEY_END": case "END": return Linux.Input.KEY_END;
            case "KEY_PAGEUP": case "PAGEUP": return Linux.Input.KEY_PAGEUP;
            case "KEY_PAGEDOWN": case "PAGEDOWN": return Linux.Input.KEY_PAGEDOWN;
            case "KEY_UP": case "UP": return Linux.Input.KEY_UP;
            case "KEY_DOWN": case "DOWN": return Linux.Input.KEY_DOWN;
            case "KEY_LEFT": case "LEFT": return Linux.Input.KEY_LEFT;
            case "KEY_RIGHT": case "RIGHT": return Linux.Input.KEY_RIGHT;
            case "KEY_CAPSLOCK": case "CAPSLOCK": return Linux.Input.KEY_CAPSLOCK;
            case "KEY_LEFTCTRL": case "LEFTCTRL": case "LCTRL": return Linux.Input.KEY_LEFTCTRL;
            case "KEY_RIGHTCTRL": case "RIGHTCTRL": case "RCTRL": return Linux.Input.KEY_RIGHTCTRL;
            case "KEY_LEFTSHIFT": case "LEFTSHIFT": case "LSHIFT": return Linux.Input.KEY_LEFTSHIFT;
            case "KEY_RIGHTSHIFT": case "RIGHTSHIFT": case "RSHIFT": return Linux.Input.KEY_RIGHTSHIFT;
            case "KEY_LEFTALT": case "LEFTALT": case "LALT": return Linux.Input.KEY_LEFTALT;
            case "KEY_RIGHTALT": case "RIGHTALT": case "RALT": return Linux.Input.KEY_RIGHTALT;
            case "KEY_LEFTMETA": case "LEFTMETA": case "LMETA": case "SUPER": return Linux.Input.KEY_LEFTMETA;
            case "KEY_RIGHTMETA": case "RIGHTMETA": case "RMETA": return Linux.Input.KEY_RIGHTMETA;
            case "KEY_F1": case "F1": return Linux.Input.KEY_F1;
            case "KEY_F2": case "F2": return Linux.Input.KEY_F2;
            case "KEY_F3": case "F3": return Linux.Input.KEY_F3;
            case "KEY_F4": case "F4": return Linux.Input.KEY_F4;
            case "KEY_F5": case "F5": return Linux.Input.KEY_F5;
            case "KEY_F6": case "F6": return Linux.Input.KEY_F6;
            case "KEY_F7": case "F7": return Linux.Input.KEY_F7;
            case "KEY_F8": case "F8": return Linux.Input.KEY_F8;
            case "KEY_F9": case "F9": return Linux.Input.KEY_F9;
            case "KEY_F10": case "F10": return Linux.Input.KEY_F10;
            case "KEY_F11": case "F11": return Linux.Input.KEY_F11;
            case "KEY_F12": case "F12": return Linux.Input.KEY_F12;
            case "KEY_VOLUMEUP": case "VOLUMEUP": case "VOLUME_UP": return Linux.Input.KEY_VOLUMEUP;
            case "KEY_VOLUMEDOWN": case "VOLUMEDOWN": case "VOLUME_DOWN": return Linux.Input.KEY_VOLUMEDOWN;
            case "KEY_MUTE": case "MUTE": return Linux.Input.KEY_MUTE;
            case "KEY_PLAYPAUSE": case "PLAYPAUSE": case "PLAY_PAUSE": return Linux.Input.KEY_PLAYPAUSE;
            case "KEY_STOPCD": case "STOP": return Linux.Input.KEY_STOPCD;
            case "KEY_NEXTSONG": case "NEXTSONG": case "NEXT": return Linux.Input.KEY_NEXTSONG;
            case "KEY_PREVIOUSSONG": case "PREVIOUSSONG": case "PREV": return Linux.Input.KEY_PREVIOUSSONG;
            case "KEY_EJECTCD": case "EJECT": return Linux.Input.KEY_EJECTCD;
            case "KEY_MINUS": case "MINUS": case "-": return Linux.Input.KEY_MINUS;
            case "KEY_EQUAL": case "EQUAL": case "=": return Linux.Input.KEY_EQUAL;
            case "KEY_COMMA": case "COMMA": case ",": return Linux.Input.KEY_COMMA;
            case "KEY_DOT": case "DOT": case ".": return Linux.Input.KEY_DOT;
            case "KEY_SLASH": case "SLASH": case "/": return Linux.Input.KEY_SLASH;
            case "KEY_SEMICOLON": case "SEMICOLON": case ";": return Linux.Input.KEY_SEMICOLON;
            case "KEY_APOSTROPHE": case "APOSTROPHE": case "'": return Linux.Input.KEY_APOSTROPHE;
            case "KEY_LEFTBRACE": case "LEFTBRACE": case "[": return Linux.Input.KEY_LEFTBRACE;
            case "KEY_RIGHTBRACE": case "RIGHTBRACE": case "]": return Linux.Input.KEY_RIGHTBRACE;
            case "KEY_BACKSLASH": case "BACKSLASH": case "\\": return Linux.Input.KEY_BACKSLASH;
            case "KEY_GRAVE": case "GRAVE": case "`": return Linux.Input.KEY_GRAVE;
            default:
                return -1;
            }
        }
    }
}
