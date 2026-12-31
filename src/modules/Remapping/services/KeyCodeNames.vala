namespace Mousa.Remapping
{

    // Resuelve nombres de teclas/botones («KEY_VOLUMEUP», «BTN_SIDE», «A»,
    // «LEFTCTRL»...) a códigos del núcleo. Devuelve -1 si no se reconoce.
    // También acepta el código numérico en texto («115»).
    public class KeyCodeNames : Object
    {

        // Nombre canónico para mostrar/guardar un código (o «code N»).
        public static string name_for_code(int code)
        {
            switch (code) {
            case Linux.Input.BTN_LEFT: return "BTN_LEFT";
            case Linux.Input.BTN_RIGHT: return "BTN_RIGHT";
            case Linux.Input.BTN_MIDDLE: return "BTN_MIDDLE";
            case Linux.Input.BTN_SIDE: return "BTN_SIDE";
            case Linux.Input.BTN_EXTRA: return "BTN_EXTRA";
            case Linux.Input.KEY_ESC: return "KEY_ESC";
            case Linux.Input.KEY_ENTER: return "KEY_ENTER";
            case Linux.Input.KEY_TAB: return "KEY_TAB";
            case Linux.Input.KEY_SPACE: return "KEY_SPACE";
            case Linux.Input.KEY_BACKSPACE: return "KEY_BACKSPACE";
            case Linux.Input.KEY_DELETE: return "KEY_DELETE";
            case Linux.Input.KEY_INSERT: return "KEY_INSERT";
            case Linux.Input.KEY_HOME: return "KEY_HOME";
            case Linux.Input.KEY_END: return "KEY_END";
            case Linux.Input.KEY_PAGEUP: return "KEY_PAGEUP";
            case Linux.Input.KEY_PAGEDOWN: return "KEY_PAGEDOWN";
            case Linux.Input.KEY_UP: return "KEY_UP";
            case Linux.Input.KEY_DOWN: return "KEY_DOWN";
            case Linux.Input.KEY_LEFT: return "KEY_LEFT";
            case Linux.Input.KEY_RIGHT: return "KEY_RIGHT";
            case Linux.Input.KEY_CAPSLOCK: return "KEY_CAPSLOCK";
            case Linux.Input.KEY_LEFTCTRL: return "KEY_LEFTCTRL";
            case Linux.Input.KEY_RIGHTCTRL: return "KEY_RIGHTCTRL";
            case Linux.Input.KEY_LEFTSHIFT: return "KEY_LEFTSHIFT";
            case Linux.Input.KEY_RIGHTSHIFT: return "KEY_RIGHTSHIFT";
            case Linux.Input.KEY_LEFTALT: return "KEY_LEFTALT";
            case Linux.Input.KEY_RIGHTALT: return "KEY_RIGHTALT";
            case Linux.Input.KEY_LEFTMETA: return "KEY_LEFTMETA";
            case Linux.Input.KEY_RIGHTMETA: return "KEY_RIGHTMETA";
            case Linux.Input.KEY_VOLUMEUP: return "KEY_VOLUMEUP";
            case Linux.Input.KEY_VOLUMEDOWN: return "KEY_VOLUMEDOWN";
            case Linux.Input.KEY_MUTE: return "KEY_MUTE";
            case Linux.Input.KEY_PLAYPAUSE: return "KEY_PLAYPAUSE";
            case Linux.Input.KEY_NEXTSONG: return "KEY_NEXTSONG";
            case Linux.Input.KEY_PREVIOUSSONG: return "KEY_PREVIOUSSONG";
            case Linux.Input.KEY_STOPCD: return "KEY_STOPCD";
            case Linux.Input.KEY_EJECTCD: return "KEY_EJECTCD";
            case Linux.Input.KEY_MINUS: return "KEY_MINUS";
            case Linux.Input.KEY_EQUAL: return "KEY_EQUAL";
            case Linux.Input.KEY_COMMA: return "KEY_COMMA";
            case Linux.Input.KEY_DOT: return "KEY_DOT";
            case Linux.Input.KEY_SLASH: return "KEY_SLASH";
            case Linux.Input.KEY_SEMICOLON: return "KEY_SEMICOLON";
            case Linux.Input.KEY_APOSTROPHE: return "KEY_APOSTROPHE";
            case Linux.Input.KEY_LEFTBRACE: return "KEY_LEFTBRACE";
            case Linux.Input.KEY_RIGHTBRACE: return "KEY_RIGHTBRACE";
            case Linux.Input.KEY_BACKSLASH: return "KEY_BACKSLASH";
            case Linux.Input.KEY_GRAVE: return "KEY_GRAVE";
            default:
                if (code >= Linux.Input.KEY_A && code <= Linux.Input.KEY_Z) {
                    // Las letras no son rangos contiguos en evdev; se buscan abajo.
                }
                string letter = letter_for_code(code);
                if (letter != "") {
                    return letter;
                }
                return "code %d".printf(code);
            }
        }

        private static string letter_for_code(int code)
        {
            switch (code) {
            case Linux.Input.KEY_A: return "KEY_A";
            case Linux.Input.KEY_B: return "KEY_B";
            case Linux.Input.KEY_C: return "KEY_C";
            case Linux.Input.KEY_D: return "KEY_D";
            case Linux.Input.KEY_E: return "KEY_E";
            case Linux.Input.KEY_F: return "KEY_F";
            case Linux.Input.KEY_G: return "KEY_G";
            case Linux.Input.KEY_H: return "KEY_H";
            case Linux.Input.KEY_I: return "KEY_I";
            case Linux.Input.KEY_J: return "KEY_J";
            case Linux.Input.KEY_K: return "KEY_K";
            case Linux.Input.KEY_L: return "KEY_L";
            case Linux.Input.KEY_M: return "KEY_M";
            case Linux.Input.KEY_N: return "KEY_N";
            case Linux.Input.KEY_O: return "KEY_O";
            case Linux.Input.KEY_P: return "KEY_P";
            case Linux.Input.KEY_Q: return "KEY_Q";
            case Linux.Input.KEY_R: return "KEY_R";
            case Linux.Input.KEY_S: return "KEY_S";
            case Linux.Input.KEY_T: return "KEY_T";
            case Linux.Input.KEY_U: return "KEY_U";
            case Linux.Input.KEY_V: return "KEY_V";
            case Linux.Input.KEY_W: return "KEY_W";
            case Linux.Input.KEY_X: return "KEY_X";
            case Linux.Input.KEY_Y: return "KEY_Y";
            case Linux.Input.KEY_Z: return "KEY_Z";
            case Linux.Input.KEY_0: return "KEY_0";
            case Linux.Input.KEY_1: return "KEY_1";
            case Linux.Input.KEY_2: return "KEY_2";
            case Linux.Input.KEY_3: return "KEY_3";
            case Linux.Input.KEY_4: return "KEY_4";
            case Linux.Input.KEY_5: return "KEY_5";
            case Linux.Input.KEY_6: return "KEY_6";
            case Linux.Input.KEY_7: return "KEY_7";
            case Linux.Input.KEY_8: return "KEY_8";
            case Linux.Input.KEY_9: return "KEY_9";
            case Linux.Input.KEY_F1: return "KEY_F1";
            case Linux.Input.KEY_F2: return "KEY_F2";
            case Linux.Input.KEY_F3: return "KEY_F3";
            case Linux.Input.KEY_F4: return "KEY_F4";
            case Linux.Input.KEY_F5: return "KEY_F5";
            case Linux.Input.KEY_F6: return "KEY_F6";
            case Linux.Input.KEY_F7: return "KEY_F7";
            case Linux.Input.KEY_F8: return "KEY_F8";
            case Linux.Input.KEY_F9: return "KEY_F9";
            case Linux.Input.KEY_F10: return "KEY_F10";
            case Linux.Input.KEY_F11: return "KEY_F11";
            case Linux.Input.KEY_F12: return "KEY_F12";
            default: return "";
            }
        }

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
