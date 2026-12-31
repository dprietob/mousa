using Mousa.Devices;

namespace Mousa.Remapping
{

    // Edita la configuración desde la GUI. mappings.json contiene, para cada
    // dispositivo, la copia de su perfil activo (es lo único que lee el
    // daemon); el resto de perfiles viven en ProfileStore.
    //   profile: estado en edición, con cambios sin guardar.
    //   saved:   lo último escrito en disco.
    public class ProfileController : Object
    {

        public const string DEFAULT_NAME = "Predeterminado";

        public string path { get; private set; }
        public RemapProfile profile { get; private set; }

        private RemapProfile saved;
        private ProfileStore store;
        private bool file_invalid = false;

        public ProfileController(string path)
        {
            this.path = path;
            this.store = new ProfileStore(Path.build_filename(Path.get_dirname(path), "profiles"));
            this.saved = new RemapProfile();
            if (FileUtils.test(path, FileTest.EXISTS)) {
                try {
                    this.saved = RemapProfile.load_from_file(path);
                } catch (Error e) {
                    warning("No se pudo cargar %s: %s", path, e.message);
                    this.file_invalid = true;
                }
            }
            this.profile = this.saved.copy();
        }

        private void write_saved() throws Error
        {
            DirUtils.create_with_parents(Path.get_dirname(this.path), 0755);
            if (this.file_invalid) {
                // No se pudo leer: conservarlo antes de sustituirlo.
                File.new_for_path(this.path).copy(
                    File.new_for_path(this.path + ".invalid"), FileCopyFlags.OVERWRITE);
                this.file_invalid = false;
            }
            FileUtils.set_contents(this.path, this.saved.to_json());
        }

        // Guarda los cambios de todos los dispositivos en su perfil activo.
        public void save() throws Error
        {
            foreach (string device_id in this.profile.device_ids()) {
                this.store.save(device_id, this.active_name(device_id), this.profile.subset(device_id));
            }
            // Dispositivos que se han quedado sin configuración al editar.
            foreach (string device_id in this.saved.device_ids()) {
                this.store.save(device_id, this.active_name(device_id), this.profile.subset(device_id));
            }
            this.saved = this.profile.copy();
            this.write_saved();
        }

        // --- Perfiles por dispositivo ---

        public string active_name(string device_id)
        {
            return this.saved.active_profiles.get(device_id) ?? DEFAULT_NAME;
        }

        public string[] profile_names(string device_id)
        {
            var names = new GenericArray<string>();
            string active = this.active_name(device_id);
            names.add(active);
            foreach (string name in this.store.list(device_id)) {
                if (name != active) {
                    names.add(name);
                }
            }
            names.sort((a, b) => a.collate(b));
            return names.data;
        }

        public bool is_dirty(string device_id)
        {
            return this.profile.subset(device_id).to_json() != this.saved.subset(device_id).to_json();
        }

        public void discard(string device_id)
        {
            this.profile.replace_device(device_id, this.saved.subset(device_id));
        }

        // Activa un perfil guardado. Descarta los cambios sin guardar del
        // dispositivo; los de los demás se mantienen en edición.
        public void load_profile(string device_id, string name) throws Error
        {
            this.keep_active(device_id);
            this.activate(device_id, name, this.store.load(device_id, name));
        }

        // Crea un perfil a partir de la configuración guardada y lo activa.
        public void create_profile(string device_id, string name) throws Error
        {
            this.keep_active(device_id);
            var part = this.saved.subset(device_id);
            this.store.save(device_id, name, part);
            this.activate(device_id, name, part);
        }

        // Elimina el perfil activo y carga otro. Siempre debe quedar uno.
        public void delete_active(string device_id) throws Error
        {
            string active = this.active_name(device_id);
            foreach (string name in this.profile_names(device_id)) {
                if (name != active) {
                    this.activate(device_id, name, this.store.load(device_id, name));
                    if (this.store.exists(device_id, active)) {
                        this.store.remove(device_id, active);
                    }
                    return;
                }
            }
            throw new IOError.FAILED("Es el único perfil del dispositivo");
        }

        // El perfil activo puede existir solo dentro de mappings.json.
        private void keep_active(string device_id) throws Error
        {
            string active = this.active_name(device_id);
            if (!this.store.exists(device_id, active)) {
                this.store.save(device_id, active, this.saved.subset(device_id));
            }
        }

        private void activate(string device_id, string name, RemapProfile part) throws Error
        {
            this.saved.replace_device(device_id, part);
            this.saved.active_profiles.set(device_id, name);
            this.write_saved();
            this.profile.replace_device(device_id, part.copy());
            this.profile.active_profiles.set(device_id, name);
        }

        // --- Mapeos y ajustes ---

        public ControlMapping? mapping_for(string device_id, uint16 cid)
        {
            return this.profile.find(device_id, cid);
        }

        // Inserta o reemplaza el mapeo de (device_id, cid).
        public void set_mapping(ControlMapping mapping)
        {
            ControlMapping[] mappings = {};
            bool replaced = false;
            foreach (var existing in this.profile.mappings) {
                if (existing.device_id == mapping.device_id && existing.cid == mapping.cid) {
                    if (!replaced) {
                        mappings += mapping;
                        replaced = true;
                    }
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
            DeviceSettings? existing = this.profile.find_settings(device_id);
            if (existing != null) {
                return existing;
            }
            var created = new DeviceSettings();
            created.device_id = device_id;
            DeviceSettings[] all = this.profile.device_settings;
            all += created;
            this.profile.device_settings = all;
            return created;
        }
    }
}
