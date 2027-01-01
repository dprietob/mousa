namespace Mousa.Focus
{

    // Aplicación en primer plano. GNOME no la comunica a otros programas, así
    // que la publica la extensión de packaging/gnome-extension. Sin ella no
    // hay aplicación (app = "") y solo se usan los perfiles generales.
    public class FocusWatcher : Object
    {

        private const string NAME = "io.github.dprietob.mousa.Focus";
        private const string PATH = "/io/github/dprietob/mousa/Focus";
        private const string PROPERTY = "FocusedApp";

        public signal void changed();

        // Identificador .desktop, o "" si no hay ninguna o no se sabe.
        public string app { get; private set; default = ""; }
        // La extensión está en marcha.
        public bool available { get; private set; default = false; }

        private DBusProxy? proxy = null;

        public async void start()
        {
            try {
                this.proxy = yield new DBusProxy.for_bus(BusType.SESSION,
                    DBusProxyFlags.DO_NOT_AUTO_START, null, NAME, PATH, NAME, null);
            } catch (Error e) {
                warning("No se puede saber qué aplicación está en uso: %s", e.message);
                return;
            }
            this.proxy.g_properties_changed.connect(() => this.update());
            this.proxy.notify["g-name-owner"].connect(() => this.update());
            this.update();
        }

        private void update()
        {
            bool running = this.proxy.g_name_owner != null;
            Variant? value = running ? this.proxy.get_cached_property(PROPERTY) : null;
            string current = value != null ? value.get_string() : "";
            if (current != this.app || running != this.available) {
                this.app = current;
                this.available = running;
                this.changed();
            }
        }
    }
}
