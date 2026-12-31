using Mousa.Devices;

namespace Mousa.Remapping
{

    // Perfil de remapeo: lista de asignaciones control -> acción leídas de
    // un fichero JSON (ver packaging/mappings.example.json para el formato).
    public class RemapProfile : Object
    {

        public ControlMapping[] mappings = {};
        public DeviceSettings[] device_settings = {};

        public static RemapProfile load_from_file(string path) throws Error
        {
            string contents;
            FileUtils.get_contents(path, out contents, null);

            var parser = new Json.Parser();
            parser.load_from_data(contents);

            var root = parser.get_root();
            if (root == null || root.get_node_type() != Json.NodeType.OBJECT) {
                throw new IOError.INVALID_DATA("La configuración debe ser un objeto JSON.");
            }

            var profile = new RemapProfile();
            var root_object = root.get_object();
            if (root_object.has_member("mappings")) {
                ControlMapping[] mappings = {};
                foreach (var node in root_object.get_array_member("mappings").get_elements()) {
                    mappings += read_mapping(node.get_object());
                }
                profile.mappings = mappings;
            }
            if (root_object.has_member("settings")) {
                DeviceSettings[] settings = {};
                foreach (var node in root_object.get_array_member("settings").get_elements()) {
                    settings += read_settings(node.get_object());
                }
                profile.device_settings = settings;
            }
            return profile;
        }

        // Ajustes propios de un dispositivo (o null si no hay).
        public DeviceSettings? find_settings(string device_id)
        {
            foreach (var settings in this.device_settings) {
                if (settings.device_id == device_id) {
                    return settings;
                }
            }
            return null;
        }

        private static DeviceSettings read_settings(Json.Object obj) throws Error
        {
            var settings = new DeviceSettings();
            settings.device_id = obj.get_string_member("device");
            if (obj.has_member("backlight_enabled")) {
                settings.has_backlight_enabled = true;
                settings.backlight_enabled = obj.get_boolean_member("backlight_enabled");
            }
            if (obj.has_member("backlight_mode")) {
                Json.Node mode_node = obj.get_member("backlight_mode");
                if (mode_node.get_node_type() == Json.NodeType.VALUE
                    && mode_node.get_value_type() == typeof(int64)) {
                    settings.backlight_mode = (int) mode_node.get_int();
                } else {
                    string mode = mode_node.get_string().strip().ascii_up();
                    if (mode == "AUTO" || mode == "AUTOMATIC") {
                        settings.backlight_mode = 1;
                    } else if (mode == "MANUAL") {
                        settings.backlight_mode = 3;
                    } else {
                        settings.backlight_mode = 0;
                    }
                }
            }
            if (obj.has_member("backlight_level")) {
                settings.backlight_level = (int) obj.get_int_member("backlight_level");
            }
            if (obj.has_member("fn_swap")) {
                settings.fn_swap = obj.get_boolean_member("fn_swap") ? 1 : 0;
            }
            if (obj.has_member("disable_mask")) {
                settings.disable_mask = (int) obj.get_int_member("disable_mask");
            } else if (obj.has_member("disable_keys")) {
                int mask = 0;
                foreach (var node in obj.get_array_member("disable_keys").get_elements()) {
                    mask |= disable_bit_for_name(node.get_string());
                }
                settings.disable_mask = mask;
            }
            if (obj.has_member("os")) {
                settings.os = obj.get_string_member("os");
            }
            return settings;
        }

        private static int disable_bit_for_name(string name) throws Error
        {
            switch (name.strip().ascii_up()) {
            case "CAPSLOCK": case "CAPS_LOCK": return 0x01;
            case "NUMLOCK": case "NUM_LOCK": return 0x02;
            case "SCROLLLOCK": case "SCROLL_LOCK": return 0x04;
            case "INSERT": case "INS": return 0x08;
            case "WIN": case "SUPER": case "META": return 0x10;
            default:
                throw new IOError.INVALID_DATA("Tecla desactivable no reconocida: «%s»".printf(name));
            }
        }

        // Mapeos aplicables a un dispositivo concreto.
        public ControlMapping[] mappings_for(string device_id)
        {
            ControlMapping[] result = {};
            foreach (var mapping in this.mappings) {
                if (mapping.device_id == device_id) {
                    result += mapping;
                }
            }
            return result;
        }

        public ControlMapping? find(string device_id, uint16 cid)
        {
            foreach (var mapping in this.mappings) {
                if (mapping.device_id == device_id && mapping.cid == cid) {
                    return mapping;
                }
            }
            return null;
        }

        private static ControlMapping read_mapping(Json.Object obj) throws Error
        {
            string device_id = obj.get_string_member("device");
            uint16 cid = read_cid(obj);
            var action = read_action(obj.get_object_member("action"));
            var mapping = new ControlMapping(device_id, cid, action);
            if (obj.has_member("gestures")) {
                mapping.gestures = read_gestures(obj.get_object_member("gestures"));
            }
            return mapping;
        }

        private static GestureActions read_gestures(Json.Object obj) throws Error
        {
            var gestures = new GestureActions();
            if (obj.has_member("up")) {
                gestures.up = read_action(obj.get_object_member("up"));
            }
            if (obj.has_member("down")) {
                gestures.down = read_action(obj.get_object_member("down"));
            }
            if (obj.has_member("left")) {
                gestures.left = read_action(obj.get_object_member("left"));
            }
            if (obj.has_member("right")) {
                gestures.right = read_action(obj.get_object_member("right"));
            }
            return gestures;
        }

        private static bool is_int_node(Json.Node node)
        {
            return node.get_node_type() == Json.NodeType.VALUE
                && node.get_value_type() == typeof(int64);
        }

        private static uint16 read_cid(Json.Object obj) throws Error
        {
            Json.Node node = obj.get_member("cid");
            if (is_int_node(node)) {
                return (uint16) node.get_int();
            }
            return (uint16) parse_hex_or_int(node.get_string());
        }

        private static int parse_hex_or_int(string value) throws Error
        {
            string s = value.strip();
            if (s.has_prefix("0x") || s.has_prefix("0X")) {
                s = s.substring(2);
                int result = 0;
                for (int idx = 0; idx < s.length; idx++) {
                    unichar c = s[idx];
                    int digit;
                    if (c >= '0' && c <= '9') {
                        digit = (int) c - '0';
                    } else if (c >= 'a' && c <= 'f') {
                        digit = (int) c - 'a' + 10;
                    } else if (c >= 'A' && c <= 'F') {
                        digit = (int) c - 'A' + 10;
                    } else {
                        throw new IOError.INVALID_DATA("cid no válido: «%s»".printf(value));
                    }
                    result = result * 16 + digit;
                }
                return result;
            }
            return int.parse(s);
        }

        private static RemapAction read_action(Json.Object obj) throws Error
        {
            var action = new RemapAction();
            string type = obj.get_string_member("type");
            switch (type) {
            case "key":
                action.kind = RemapActionKind.KEY;
                action.key_code = (uint16) code_or_throw(obj.get_string_member("key"));
                break;
            case "combo":
                action.kind = RemapActionKind.COMBO;
                action.combo_codes = read_codes(obj);
                break;
            case "mouse_button":
                action.kind = RemapActionKind.MOUSE_BUTTON;
                if (is_int_node(obj.get_member("button"))) {
                    action.mouse_button = (uint16) obj.get_int_member("button");
                } else {
                    action.mouse_button = (uint16) code_or_throw(obj.get_string_member("button"));
                }
                break;
            case "scroll":
                action.kind = RemapActionKind.SCROLL;
                action.scroll_delta = (int) obj.get_int_member("delta");
                break;
            case "macro":
                action.kind = RemapActionKind.MACRO;
                action.macro_codes = read_codes(obj);
                break;
            case "command":
                action.kind = RemapActionKind.COMMAND;
                action.command = obj.get_string_member("command");
                break;
            case "none":
                action.kind = RemapActionKind.NONE;
                break;
            default:
                throw new IOError.INVALID_DATA("Tipo de acción no soportado: «%s»".printf(type));
            }
            return action;
        }

        private static uint16[] read_codes(Json.Object obj) throws Error
        {
            uint16[] codes = {};
            string[] names = {};
            if (obj.has_member("keys")) {
                Json.Node member = obj.get_member("keys");
                if (member.get_node_type() == Json.NodeType.ARRAY) {
                    foreach (var node in member.get_array().get_elements()) {
                        names += node.get_string();
                    }
                } else {
                    foreach (string part in member.get_string().split("+")) {
                        names += part;
                    }
                }
            }
            foreach (string name in names) {
                codes += (uint16) code_or_throw(name);
            }
            return codes;
        }

        private static int code_or_throw(string name) throws Error
        {
            int code = KeyCodeNames.code_for_name(name);
            if (code < 0) {
                throw new IOError.INVALID_DATA("Nombre de tecla no reconocido: «%s»".printf(name));
            }
            return code;
        }
    }
}
