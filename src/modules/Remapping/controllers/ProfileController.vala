using Mousa.Devices;

namespace Mousa.Remapping
{

    // Edita la configuración desde la GUI. Cada perfil es un fichero de
    // ProfileStore y es general o de unas aplicaciones concretas. Para cada
    // dispositivo, mappings.json (lo único que lee el daemon) contiene una
    // copia del perfil general activo y de todos los de aplicaciones.
    //
    // El perfil «activo» es el que se está editando. Elegir uno general lo
    // pone en uso; elegir uno de aplicaciones no cambia el general.
    //   profile: estado en edición, con cambios sin guardar.
    //   saved:   ese mismo perfil según está en disco.
    //   general: contenido de mappings.json.
    public class ProfileController : Object
    {

        public string path { get; private set; }
        public RemapProfile profile { get; private set; }

        private RemapProfile saved;
        private RemapProfile general;
        // Nombre del perfil en edición, si se ha elegido alguno.
        private HashTable<string, string> editing =
            new HashTable<string, string>(str_hash, str_equal);
        private ProfileStore store;
        private bool file_invalid = false;

        public ProfileController(string path)
        {
            this.path = path;
            this.store = new ProfileStore(Path.build_filename(Path.get_dirname(path), "profiles"));
            this.general = new RemapProfile();
            if (FileUtils.test(path, FileTest.EXISTS)) {
                try {
                    this.general = RemapProfile.load_from_file(path);
                } catch (Error e) {
                    warning("Could not load %s: %s", path, e.message);
                    this.file_invalid = true;
                }
            }
            this.saved = this.general.copy();
            this.profile = this.general.copy();
        }

        // Lo que aplica el daemon. Sirve para saber si hay que reiniciarlo.
        public string applied_json()
        {
            return this.general.to_json();
        }

        private void write_general() throws Error
        {
            this.collect_app_profiles();
            DirUtils.create_with_parents(Path.get_dirname(this.path), 0755);
            if (this.file_invalid) {
                // No se pudo leer: conservarlo antes de sustituirlo.
                File.new_for_path(this.path).copy(
                    File.new_for_path(this.path + ".invalid"), FileCopyFlags.OVERWRITE);
                this.file_invalid = false;
            }
            FileUtils.set_contents(this.path, this.general.to_json());
        }

        private void collect_app_profiles()
        {
            string[] device_ids = this.general.device_ids();
            foreach (string device_id in this.editing.get_keys()) {
                if (!(device_id in device_ids)) {
                    device_ids += device_id;
                }
            }
            AppProfile[] result = {};
            foreach (string device_id in device_ids) {
                foreach (string name in this.store.list(device_id)) {
                    RemapProfile? part = this.stored(device_id, name);
                    if (part == null || part.apps.length == 0) {
                        continue;
                    }
                    var app_profile = new AppProfile();
                    app_profile.device_id = device_id;
                    app_profile.name = name;
                    app_profile.apps = part.apps;
                    app_profile.mappings = part.mappings_for(device_id);
                    result += app_profile;
                }
            }
            this.general.app_profiles = result;
        }

        private RemapProfile? stored(string device_id, string name)
        {
            if (!this.store.exists(device_id, name)) {
                return null;
            }
            try {
                return this.store.load(device_id, name);
            } catch (Error e) {
                warning("Could not read the profile “%s”: %s", name, e.message);
                return null;
            }
        }

        // Guarda los cambios de todos los dispositivos en su perfil activo.
        public void save() throws Error
        {
            string[] device_ids = this.profile.device_ids();
            // Dispositivos que se han quedado sin configuración al editar.
            foreach (string device_id in this.saved.device_ids()) {
                if (!(device_id in device_ids)) {
                    device_ids += device_id;
                }
            }
            foreach (string device_id in device_ids) {
                RemapProfile part = this.profile.subset(device_id);
                part.apps = this.active_apps(device_id);
                this.store.save(device_id, this.active_name(device_id), part);
                if (part.apps.length == 0) {
                    this.general.replace_device(device_id, part);
                    // Fijar el nombre: el predeterminado depende del idioma.
                    this.general.active_profiles.set(device_id, this.active_name(device_id));
                }
            }
            this.saved = this.profile.copy();
            this.write_general();
        }

        // --- Perfiles por dispositivo ---

        public string active_name(string device_id)
        {
            return this.editing.get(device_id) ?? this.general_name(device_id);
        }

        private string general_name(string device_id)
        {
            return this.general.active_profiles.get(device_id) ?? _("Default");
        }

        // Aplicaciones del perfil activo; vacío si es general.
        public string[] active_apps(string device_id)
        {
            string name = this.active_name(device_id);
            if (name == this.general_name(device_id)) {
                return {};
            }
            RemapProfile? part = this.stored(device_id, name);
            return part != null ? part.apps : new string[0];
        }

        // Aplicaciones usadas por los demás perfiles: aplicación -> perfil.
        public HashTable<string, string> taken_apps(string device_id, string? except)
        {
            var taken = new HashTable<string, string>(str_hash, str_equal);
            foreach (string name in this.store.list(device_id)) {
                RemapProfile? part = name != except ? this.stored(device_id, name) : null;
                if (part != null) {
                    foreach (string app in part.apps) {
                        taken.set(app, name);
                    }
                }
            }
            return taken;
        }

        public string[] profile_names(string device_id)
        {
            var names = new GenericArray<string>();
            // El general puede existir solo dentro de mappings.json.
            string general_name = this.general_name(device_id);
            names.add(general_name);
            foreach (string name in this.store.list(device_id)) {
                if (name != general_name) {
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
            this.keep_general(device_id);
            this.activate(device_id, name, this.store.load(device_id, name));
        }

        // Crea un perfil a partir de la configuración guardada y lo activa.
        // Con apps, solo se usará en esas aplicaciones.
        public void create_profile(string device_id, string name, string[] apps) throws Error
        {
            this.keep_general(device_id);
            RemapProfile part = this.saved.subset(device_id);
            if (apps.length > 0) {
                part.device_settings = {}; // los ajustes son siempre del general
            } else {
                part.device_settings = this.general.subset(device_id).device_settings;
            }
            part.apps = apps;
            this.store.save(device_id, name, part);
            this.activate(device_id, name, part);
        }

        // Cambia las aplicaciones del perfil activo, que no puede ser general.
        public void set_active_apps(string device_id, string[] apps) throws Error
            requires (apps.length > 0)
        {
            string name = this.active_name(device_id);
            RemapProfile part = this.store.load(device_id, name);
            part.apps = apps;
            this.store.save(device_id, name, part);
            this.write_general();
        }

        // Siempre debe quedar un perfil general.
        public bool can_delete_active(string device_id)
        {
            return this.active_apps(device_id).length > 0 || this.other_general(device_id) != null;
        }

        private string? other_general(string device_id)
        {
            string current = this.general_name(device_id);
            foreach (string name in this.profile_names(device_id)) {
                RemapProfile? part = name != current ? this.stored(device_id, name) : null;
                if (part != null && part.apps.length == 0) {
                    return name;
                }
            }
            return null;
        }

        // Elimina el perfil activo y vuelve a uno general.
        public void delete_active(string device_id) throws Error
        {
            string name = this.active_name(device_id);
            if (this.active_apps(device_id).length > 0) {
                this.store.remove(device_id, name);
                this.activate(device_id, this.general_name(device_id), this.general.subset(device_id));
                return;
            }
            string? other = this.other_general(device_id);
            if (other == null) {
                throw new IOError.FAILED(_("It is the only general profile of the device"));
            }
            this.activate(device_id, other, this.store.load(device_id, other));
            if (this.store.exists(device_id, name)) {
                this.store.remove(device_id, name);
            }
        }

        private void keep_general(string device_id) throws Error
        {
            string name = this.general_name(device_id);
            if (!this.store.exists(device_id, name)) {
                this.store.save(device_id, name, this.general.subset(device_id));
            }
        }

        private void activate(string device_id, string name, RemapProfile part) throws Error
        {
            if (part.apps.length == 0) {
                this.general.replace_device(device_id, part);
                this.general.active_profiles.set(device_id, name);
            }
            this.editing.set(device_id, name);
            this.write_general();
            this.saved.replace_device(device_id, part);
            this.profile.replace_device(device_id, part);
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
