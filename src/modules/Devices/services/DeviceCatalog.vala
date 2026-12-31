namespace Mousa.Devices
{

    // Definiciones de modelos conocidos. Se buscan, por este orden, en:
    //   ~/.local/share/mousa/devices/<modelo>/device.json
    //   los recursos incluidos en la aplicación (data/devices/)
    // Un modelo sin definición sigue siendo configurable, sin imagen.
    public class DeviceCatalog : Object
    {

        private const string RESOURCE_ROOT = "resource:///es/dani/Mousa/devices";

        private DeviceDefinition[] definitions = {};

        public DeviceCatalog()
        {
            string user_root = Path.build_filename(Environment.get_user_data_dir(), "mousa", "devices");
            this.load_root(File.new_for_path(user_root));
            this.load_root(File.new_for_uri(RESOURCE_ROOT));
        }

        // El modelo se identifica por los PIDs que comunica el dispositivo.
        public DeviceDefinition? find(DeviceInfo info)
        {
            foreach (DeviceDefinition definition in this.definitions) {
                foreach (uint16 model in definition.models) {
                    foreach (uint16 id in info.model_ids) {
                        if (id == model) {
                            return definition;
                        }
                    }
                }
            }
            return null;
        }

        private void load_root(File root)
        {
            try {
                var children = root.enumerate_children("standard::name", FileQueryInfoFlags.NONE);
                FileInfo? child;
                while ((child = children.next_file()) != null) {
                    File folder = root.get_child(child.get_name());
                    try {
                        this.definitions += read_definition(folder);
                    } catch (Error e) {
                        warning("Definición %s no válida: %s", folder.get_uri(), e.message);
                    }
                }
            } catch (IOError.NOT_FOUND e) {
                // El usuario no ha añadido definiciones propias.
            } catch (Error e) {
                warning("No se pudo leer %s: %s", root.get_uri(), e.message);
            }
        }

        private static DeviceDefinition read_definition(File folder) throws Error
        {
            var parser = new Json.Parser();
            parser.load_from_stream(folder.get_child("device.json").read());
            Json.Node? root = parser.get_root();
            if (root == null || root.get_node_type() != Json.NodeType.OBJECT) {
                throw new IOError.INVALID_DATA("device.json debe ser un objeto JSON");
            }
            var obj = root.get_object();
            foreach (string member in new string[] { "models", "image", "width", "height", "zones" }) {
                if (!obj.has_member(member)) {
                    throw new IOError.INVALID_DATA("falta «%s»".printf(member));
                }
            }

            var definition = new DeviceDefinition();
            definition.image_uri = folder.get_child(obj.get_string_member("image")).get_uri();
            definition.width = obj.get_double_member("width");
            definition.height = obj.get_double_member("height");
            if (definition.width <= 0 || definition.height <= 0) {
                throw new IOError.INVALID_DATA("width y height deben ser positivos");
            }
            // Sin "canvas" el área es la propia imagen.
            definition.canvas_width = definition.width;
            definition.canvas_height = definition.height;
            if (obj.has_member("canvas")) {
                var canvas = obj.get_object_member("canvas");
                definition.canvas_x = canvas.get_double_member("x");
                definition.canvas_y = canvas.get_double_member("y");
                definition.canvas_width = canvas.get_double_member("w");
                definition.canvas_height = canvas.get_double_member("h");
                if (definition.canvas_width <= 0 || definition.canvas_height <= 0) {
                    throw new IOError.INVALID_DATA("canvas debe tener un tamaño positivo");
                }
            }
            uint16[] models = {};
            foreach (var node in obj.get_array_member("models").get_elements()) {
                models += parse_hex16(node.get_string());
            }
            definition.models = models;
            DeviceZone[] zones = {};
            foreach (var node in obj.get_array_member("zones").get_elements()) {
                var item = node.get_object();
                var zone = new DeviceZone();
                string cid = item.get_string_member("cid");
                zone.cid = cid == "thumb_wheel"
                    ? Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL : parse_hex16(cid);
                zone.x = item.get_double_member("x");
                zone.y = item.get_double_member("y");
                zone.width = item.get_double_member("w");
                zone.height = item.get_double_member("h");
                zone.rotation = item.get_double_member_with_default("rotation", 0);
                if (item.has_member("line")) {
                    double[] line = {};
                    foreach (var point in item.get_array_member("line").get_elements()) {
                        line += point.get_array().get_double_element(0);
                        line += point.get_array().get_double_element(1);
                    }
                    zone.line = line;
                }
                zones += zone;
            }
            definition.zones = zones;
            return definition;
        }

        private static uint16 parse_hex16(string text) throws Error
        {
            string digits = text.has_prefix("0x") ? text.substring(2) : text;
            uint64 value;
            uint64.from_string(digits, out value, 16, 0, uint16.MAX);
            return (uint16) value;
        }
    }
}
