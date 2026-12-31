namespace Mousa.Devices
{

    // Etiquetas que el usuario pone a los equipos emparejados. Hacen falta
    // porque el dispositivo solo sabe el sistema de los equipos cuyo software
    // se lo comunica. Se guardan en ~/.config/mousa/hosts.ini.
    public class HostLabels : Object
    {

        private string path;
        private KeyFile file = new KeyFile();

        public HostLabels(string path)
        {
            this.path = path;
            try {
                this.file.load_from_file(path, KeyFileFlags.KEEP_COMMENTS);
            } catch (FileError.NOENT e) {
                // Aún no hay etiquetas.
            } catch (Error e) {
                warning("No se pudo leer %s: %s", path, e.message);
            }
        }

        private static string key(int index)
        {
            return "host-%d".printf(index + 1);
        }

        // "" si el equipo no tiene etiqueta.
        public string get_label(string device_id, int index)
        {
            try {
                return this.file.get_string(device_id, key(index));
            } catch (KeyFileError e) {
                return "";
            }
        }

        // Una etiqueta vacía la elimina.
        public void set_label(string device_id, int index, string label) throws Error
        {
            this.file.set_string(device_id, key(index), label);
            if (label == "") {
                this.file.remove_key(device_id, key(index));
            }
            DirUtils.create_with_parents(Path.get_dirname(this.path), 0755);
            this.file.save_to_file(this.path);
        }
    }
}
