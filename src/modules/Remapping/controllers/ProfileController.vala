using Mousa.Devices;

namespace Mousa.Remapping
{

    // Carga/guarda el perfil JSON y permite consultar/editar mapeos y
    // ajustes por dispositivo desde la GUI. El daemon lee el mismo fichero.
    public class ProfileController : Object
    {

        public string path { get; private set; }
        public RemapProfile profile { get; private set; }

        public ProfileController(string path)
        {
            this.path = path;
            this.profile = new RemapProfile();
            this.load();
        }

        public void load()
        {
            if (!FileUtils.test(this.path, FileTest.EXISTS)) {
                this.profile = new RemapProfile();
                return;
            }
            try {
                this.profile = RemapProfile.load_from_file(this.path);
            } catch (Error e) {
                warning("No se pudo cargar %s: %s", this.path, e.message);
                this.profile = new RemapProfile();
            }
        }

        public void save() throws Error
        {
            string dir = Path.get_dirname(this.path);
            DirUtils.create_with_parents(dir, 0755);
            FileUtils.set_contents(this.path, this.profile.to_json(), -1);
        }

        public ControlMapping? mapping_for(string device_id, uint16 cid)
        {
            foreach (var mapping in this.profile.mappings) {
                if (mapping.device_id == device_id && mapping.cid == cid) {
                    return mapping;
                }
            }
            return null;
        }

        // Inserta o reemplaza el mapeo de (device_id, cid).
        public void set_mapping(ControlMapping mapping)
        {
            ControlMapping[] mappings = {};
            bool replaced = false;
            foreach (var existing in this.profile.mappings) {
                if (!replaced && existing.device_id == mapping.device_id && existing.cid == mapping.cid) {
                    mappings += mapping;
                    replaced = true;
                } else {
                    mappings += existing;
                }
            }
            if (!replaced) {
                mappings += mapping;
            }
            this.profile.mappings = mappings;
        }

        public void remove_mapping(string device_id, uint16 cid)
        {
            ControlMapping[] mappings = {};
            foreach (var existing in this.profile.mappings) {
                if (!(existing.device_id == device_id && existing.cid == cid)) {
                    mappings += existing;
                }
            }
            this.profile.mappings = mappings;
        }

        // Ajustes del dispositivo: devuelve el existente o uno nuevo ya añadido.
        public DeviceSettings settings_for(string device_id)
        {
            foreach (var settings in this.profile.device_settings) {
                if (settings.device_id == device_id) {
                    return settings;
                }
            }
            var created = new DeviceSettings();
            created.device_id = device_id;
            DeviceSettings[] all = {};
            foreach (var existing in this.profile.device_settings) {
                all += existing;
            }
            all += created;
            this.profile.device_settings = all;
            return created;
        }
    }
}
