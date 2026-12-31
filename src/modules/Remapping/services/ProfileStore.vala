namespace Mousa.Remapping
{

    // Perfiles guardados por dispositivo, un JSON por perfil:
    //   <raíz>/<device_id>/<nombre>.json
    // Los nombres se escapan para que cualquier texto sea un fichero válido.
    public class ProfileStore : Object
    {

        private string root;

        public ProfileStore(string root)
        {
            this.root = root;
        }

        private static string escape(string text)
        {
            // Escapar también el punto evita «.», «..» y ficheros ocultos.
            return Uri.escape_string(text, " ", true).replace(".", "%2E");
        }

        private string device_dir(string device_id)
        {
            return Path.build_filename(this.root, escape(device_id));
        }

        private string file_for(string device_id, string name)
        {
            return Path.build_filename(this.device_dir(device_id), escape(name) + ".json");
        }

        public string[] list(string device_id)
        {
            string[] names = {};
            try {
                var dir = Dir.open(this.device_dir(device_id));
                string? entry;
                while ((entry = dir.read_name()) != null) {
                    if (!entry.has_suffix(".json")) {
                        continue;
                    }
                    string? name = Uri.unescape_string(entry.substring(0, entry.length - 5));
                    if (name != null) {
                        names += name;
                    }
                }
            } catch (FileError e) {
                // Sin carpeta: el dispositivo aún no tiene perfiles guardados.
            }
            return names;
        }

        public bool exists(string device_id, string name)
        {
            return FileUtils.test(this.file_for(device_id, name), FileTest.EXISTS);
        }

        public RemapProfile load(string device_id, string name) throws Error
        {
            return RemapProfile.load_from_file(this.file_for(device_id, name));
        }

        public void save(string device_id, string name, RemapProfile profile) throws Error
        {
            DirUtils.create_with_parents(this.device_dir(device_id), 0755);
            FileUtils.set_contents(this.file_for(device_id, name), profile.to_json());
        }

        public void remove(string device_id, string name) throws Error
        {
            File.new_for_path(this.file_for(device_id, name)).delete();
        }
    }
}
