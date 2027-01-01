using Mousa.Devices;
using Mousa.Hidpp;

namespace Mousa.Remapping
{

    // Perfil de remapeo: lista de asignaciones control -> acción leídas de
    // un fichero JSON (ver packaging/mappings.example.json para el formato).
    public class RemapProfile : Object
    {

        // Valor de "cid" en el JSON para la rueda del pulgar.
        private const string THUMB_WHEEL_NAME = "thumb_wheel";

        public ControlMapping[] mappings = {};
        public DeviceSettings[] device_settings = {};
        // Aplicaciones del perfil; vacío si es general. Solo en los ficheros
        // de cada perfil (ProfileStore).
        public string[] apps = {};
        // Perfiles por aplicación de todos los dispositivos. Solo en
        // mappings.json, que es lo que lee el daemon.
        public AppProfile[] app_profiles = {};
        // Nombre del perfil activo por dispositivo. Solo lo usa la GUI.
        public HashTable<string, string> active_profiles =
            new HashTable<string, string>(str_hash, str_equal);

        public static RemapProfile load_from_file(string path) throws Error
        {
            string contents;
            FileUtils.get_contents(path, out contents, null);
            return from_json(contents);
        }

        public static RemapProfile from_json(string contents) throws Error
        {
            var parser = new Json.Parser();
            parser.load_from_data(contents);

            var root = parser.get_root();
            if (root == null || root.get_node_type() != Json.NodeType.OBJECT) {
                throw new IOError.INVALID_DATA("The configuration must be a JSON object.");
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
            if (root_object.has_member("apps")) {
                profile.apps = read_strings(root_object.get_array_member("apps"));
            }
            if (root_object.has_member("app_profiles")) {
                AppProfile[] app_profiles = {};
                foreach (var node in root_object.get_array_member("app_profiles").get_elements()) {
                    app_profiles += read_app_profile(node.get_object());
                }
                profile.app_profiles = app_profiles;
            }
            if (root_object.has_member("active_profiles")) {
                var active = root_object.get_object_member("active_profiles");
                foreach (string device_id in active.get_members()) {
                    profile.active_profiles.set(device_id, active.get_string_member(device_id));
                }
            }
            return profile;
        }

        private static string[] read_strings(Json.Array array)
        {
            string[] result = {};
            foreach (var node in array.get_elements()) {
                result += node.get_string();
            }
            return result;
        }

        private static AppProfile read_app_profile(Json.Object obj) throws Error
        {
            var result = new AppProfile();
            result.device_id = obj.get_string_member("device");
            result.name = obj.get_string_member("name");
            result.apps = read_strings(obj.get_array_member("apps"));
            ControlMapping[] mappings = {};
            foreach (var node in obj.get_array_member("mappings").get_elements()) {
                ControlMapping mapping = read_mapping(node.get_object());
                if (mapping.device_id == result.device_id) {
                    mappings += mapping;
                }
            }
            result.mappings = mappings;
            return result;
        }

        // Perfil que corresponde a una aplicación, o null si es el general.
        public AppProfile? app_profile_for(string device_id, string app)
        {
            foreach (var candidate in this.app_profiles) {
                if (candidate.device_id == device_id && app in candidate.apps) {
                    return candidate;
                }
            }
            return null;
        }

        // Controles con acción en algún perfil del dispositivo, sin repetir.
        public uint16[] configured_cids(string device_id)
        {
            uint16[] cids = {};
            foreach (var mapping in this.mappings_for(device_id)) {
                if (!(mapping.cid in cids)) {
                    cids += mapping.cid;
                }
            }
            foreach (var app_profile in this.app_profiles) {
                if (app_profile.device_id != device_id) {
                    continue;
                }
                foreach (var mapping in app_profile.mappings) {
                    if (!(mapping.cid in cids)) {
                        cids += mapping.cid;
                    }
                }
            }
            return cids;
        }

        // Copia independiente: comparte las acciones, que no se modifican
        // una vez creadas, pero no los mapeos ni los ajustes.
        public RemapProfile copy()
        {
            var result = new RemapProfile();
            foreach (string device_id in this.device_ids()) {
                result.replace_device(device_id, this.subset(device_id));
            }
            this.active_profiles.foreach((device_id, name) => {
                result.active_profiles.set(device_id, name);
            });
            result.apps = this.apps;
            result.app_profiles = this.app_profiles;
            return result;
        }

        // Dispositivos con algo configurado, sin repetir.
        public string[] device_ids()
        {
            var seen = new GenericSet<string>(str_hash, str_equal);
            string[] ids = {};
            foreach (var mapping in this.mappings) {
                if (seen.add(mapping.device_id)) {
                    ids += mapping.device_id;
                }
            }
            foreach (var settings in this.device_settings) {
                if (seen.add(settings.device_id)) {
                    ids += settings.device_id;
                }
            }
            foreach (var app_profile in this.app_profiles) {
                if (seen.add(app_profile.device_id)) {
                    ids += app_profile.device_id;
                }
            }
            return ids;
        }

        // Copia de la parte de un dispositivo (sin el nombre de su perfil).
        public RemapProfile subset(string device_id)
        {
            var result = new RemapProfile();
            ControlMapping[] mappings = {};
            foreach (var mapping in this.mappings_for(device_id)) {
                var copied = new ControlMapping(mapping.device_id, mapping.cid, mapping.action);
                copied.gestures = mapping.gestures;
                mappings += copied;
            }
            result.mappings = mappings;
            DeviceSettings? settings = this.find_settings(device_id);
            if (settings != null) {
                result.device_settings = { settings.copy() };
            }
            return result;
        }

        // Sustituye toda la configuración de un dispositivo por la de part.
        public void replace_device(string device_id, RemapProfile part)
        {
            ControlMapping[] mappings = {};
            foreach (var mapping in this.mappings) {
                if (mapping.device_id != device_id) {
                    mappings += mapping;
                }
            }
            DeviceSettings[] all_settings = {};
            foreach (var settings in this.device_settings) {
                if (settings.device_id != device_id) {
                    all_settings += settings;
                }
            }
            RemapProfile own = part.subset(device_id);
            foreach (var mapping in own.mappings) {
                mappings += mapping;
            }
            foreach (var settings in own.device_settings) {
                all_settings += settings;
            }
            this.mappings = mappings;
            this.device_settings = all_settings;
        }

        // Serialización a JSON con el mismo formato que lee load_from_file.
        public string to_json()
        {
            var builder = new Json.Builder();
            builder.begin_object();

            builder.set_member_name("mappings");
            builder.begin_array();
            foreach (var mapping in this.mappings) {
                write_mapping(builder, mapping);
            }
            builder.end_array();

            builder.set_member_name("settings");
            builder.begin_array();
            foreach (var settings in this.device_settings) {
                write_settings(builder, settings);
            }
            builder.end_array();

            if (this.apps.length > 0) {
                builder.set_member_name("apps");
                write_strings(builder, this.apps);
            }
            if (this.app_profiles.length > 0) {
                builder.set_member_name("app_profiles");
                builder.begin_array();
                foreach (var app_profile in this.app_profiles) {
                    builder.begin_object();
                    builder.set_member_name("device");
                    builder.add_string_value(app_profile.device_id);
                    builder.set_member_name("name");
                    builder.add_string_value(app_profile.name);
                    builder.set_member_name("apps");
                    write_strings(builder, app_profile.apps);
                    builder.set_member_name("mappings");
                    builder.begin_array();
                    foreach (var mapping in app_profile.mappings) {
                        write_mapping(builder, mapping);
                    }
                    builder.end_array();
                    builder.end_object();
                }
                builder.end_array();
            }
            if (this.active_profiles.size() > 0) {
                builder.set_member_name("active_profiles");
                builder.begin_object();
                this.active_profiles.foreach((device_id, name) => {
                    builder.set_member_name(device_id);
                    builder.add_string_value(name);
                });
                builder.end_object();
            }

            builder.end_object();

            var generator = new Json.Generator();
            generator.set_root(builder.get_root());
            generator.pretty = true;
            return generator.to_data(null);
        }

        private static void write_strings(Json.Builder builder, string[] values)
        {
            builder.begin_array();
            foreach (string value in values) {
                builder.add_string_value(value);
            }
            builder.end_array();
        }

        private static void write_mapping(Json.Builder builder, ControlMapping mapping)
        {
            builder.begin_object();
            builder.set_member_name("device");
            builder.add_string_value(mapping.device_id);
            builder.set_member_name("cid");
            builder.add_string_value(mapping.cid == ControlInfo.CID_THUMB_WHEEL
                ? THUMB_WHEEL_NAME : "0x%04X".printf(mapping.cid));
            builder.set_member_name("action");
            write_action(builder, mapping.action);
            if (mapping.gestures != null) {
                builder.set_member_name("gestures");
                builder.begin_object();
                write_gesture_dir(builder, "up", mapping.gestures.up);
                write_gesture_dir(builder, "down", mapping.gestures.down);
                write_gesture_dir(builder, "left", mapping.gestures.left);
                write_gesture_dir(builder, "right", mapping.gestures.right);
                builder.end_object();
            }
            builder.end_object();
        }

        private static void write_gesture_dir(Json.Builder builder, string name, RemapAction? action)
        {
            if (action != null) {
                builder.set_member_name(name);
                write_action(builder, action);
            }
        }

        private static void write_action(Json.Builder builder, RemapAction action)
        {
            builder.begin_object();
            builder.set_member_name("type");
            switch (action.kind) {
            case RemapActionKind.KEY:
                builder.add_string_value("key");
                builder.set_member_name("key");
                builder.add_string_value(KeyCodeNames.name_for_code(action.key_code));
                break;
            case RemapActionKind.COMBO:
                builder.add_string_value("combo");
                builder.set_member_name("keys");
                write_codes(builder, action.combo_codes);
                break;
            case RemapActionKind.MOUSE_BUTTON:
                builder.add_string_value("mouse_button");
                builder.set_member_name("button");
                builder.add_string_value(KeyCodeNames.name_for_code(action.mouse_button));
                break;
            case RemapActionKind.SCROLL:
                builder.add_string_value("scroll");
                builder.set_member_name("delta");
                builder.add_int_value(action.scroll_delta);
                break;
            case RemapActionKind.MACRO:
                builder.add_string_value("macro");
                builder.set_member_name("keys");
                write_codes(builder, action.macro_codes);
                break;
            case RemapActionKind.COMMAND:
                builder.add_string_value("command");
                builder.set_member_name("command");
                builder.add_string_value(action.command);
                break;
            default:
                builder.add_string_value("none");
                break;
            }
            builder.end_object();
        }

        private static void write_codes(Json.Builder builder, uint16[] codes)
        {
            builder.begin_array();
            foreach (uint16 code in codes) {
                builder.add_string_value(KeyCodeNames.name_for_code(code));
            }
            builder.end_array();
        }

        private static void write_settings(Json.Builder builder, DeviceSettings settings)
        {
            builder.begin_object();
            builder.set_member_name("device");
            builder.add_string_value(settings.device_id);
            if (settings.has_backlight_enabled) {
                builder.set_member_name("backlight_enabled");
                builder.add_boolean_value(settings.backlight_enabled);
            }
            if (settings.backlight_mode >= 0) {
                builder.set_member_name("backlight_mode");
                builder.add_int_value(settings.backlight_mode);
            }
            if (settings.backlight_level >= 0) {
                builder.set_member_name("backlight_level");
                builder.add_int_value(settings.backlight_level);
            }
            if (settings.fn_swap >= 0) {
                builder.set_member_name("fn_swap");
                builder.add_boolean_value(settings.fn_swap == 1);
            }
            if (settings.disable_mask >= 0) {
                builder.set_member_name("disable_keys");
                builder.begin_array();
                if ((settings.disable_mask & 0x01) != 0) builder.add_string_value("CapsLock");
                if ((settings.disable_mask & 0x02) != 0) builder.add_string_value("NumLock");
                if ((settings.disable_mask & 0x04) != 0) builder.add_string_value("ScrollLock");
                if ((settings.disable_mask & 0x08) != 0) builder.add_string_value("Insert");
                if ((settings.disable_mask & 0x10) != 0) builder.add_string_value("Win");
                builder.end_array();
            }
            if (settings.os != "") {
                builder.set_member_name("os");
                builder.add_string_value(settings.os);
            }
            if (settings.dpi > 0) {
                builder.set_member_name("dpi");
                builder.add_int_value(settings.dpi);
            }
            if (settings.wheel_mode >= 0) {
                builder.set_member_name("wheel_mode");
                builder.add_string_value(((WheelMode) settings.wheel_mode).to_name());
            }
            if (settings.wheel_threshold >= 0) {
                builder.set_member_name("wheel_threshold");
                builder.add_int_value(settings.wheel_threshold);
            }
            if (settings.wheel_inverted >= 0) {
                builder.set_member_name("wheel_inverted");
                builder.add_boolean_value(settings.wheel_inverted == 1);
            }
            builder.end_object();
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
            if (obj.has_member("dpi")) {
                settings.dpi = (int) obj.get_int_member("dpi");
            }
            if (obj.has_member("wheel_mode")) {
                string name = obj.get_string_member("wheel_mode");
                settings.wheel_mode = WheelMode.from_name(name);
                if (settings.wheel_mode < 0) {
                    throw new IOError.INVALID_DATA("Unknown wheel mode: “%s”".printf(name));
                }
            }
            if (obj.has_member("wheel_threshold")) {
                settings.wheel_threshold = (int) obj.get_int_member("wheel_threshold");
            }
            if (obj.has_member("wheel_inverted")) {
                settings.wheel_inverted = obj.get_boolean_member("wheel_inverted") ? 1 : 0;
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
                throw new IOError.INVALID_DATA("Unknown key to disable: “%s”".printf(name));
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
            if (node.get_string() == THUMB_WHEEL_NAME) {
                return ControlInfo.CID_THUMB_WHEEL;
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
                        throw new IOError.INVALID_DATA("Invalid cid: “%s”".printf(value));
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
                throw new IOError.INVALID_DATA("Unsupported action type: “%s”".printf(type));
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
                throw new IOError.INVALID_DATA("Unknown key name: “%s”".printf(name));
            }
            return code;
        }
    }
}
