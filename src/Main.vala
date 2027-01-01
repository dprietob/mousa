namespace Mousa
{

    public class Application : Adw.Application
    {

        private const string WEBSITE = "https://github.com/dprietob/mousa";

        private Settings settings;

        public Application()
        {
            Object(application_id: Config.APP_ID, flags: ApplicationFlags.DEFAULT_FLAGS);
        }

        construct {
            this.settings = new Settings(Config.APP_ID);

            var quit_action = new SimpleAction("quit", null);
            quit_action.activate.connect(() => this.quit());
            this.add_action(quit_action);
            this.set_accels_for_action("app.quit", { "<Control>q" });
            this.set_accels_for_action("win.save", { "<Control>s" });

            // Acción con estado respaldada por GSettings: la elección se guarda.
            this.add_action(this.settings.create_action("color-scheme"));

            var about_action = new SimpleAction("about", null);
            about_action.activate.connect(() => this.show_about());
            this.add_action(about_action);
        }

        protected override void startup()
        {
            base.startup();
            // Aquí y no en construct: el gestor de estilos necesita GTK.
            this.apply_color_scheme();
            this.settings.changed["color-scheme"].connect(() => this.apply_color_scheme());
        }

        protected override void activate()
        {
            if (this.active_window == null) {
                new Window(this, this.settings);
            }
            this.active_window.present();
        }

        private void apply_color_scheme()
        {
            var manager = Adw.StyleManager.get_default();
            switch (this.settings.get_string("color-scheme")) {
            case "light":
                manager.color_scheme = Adw.ColorScheme.FORCE_LIGHT;
                break;
            case "dark":
                manager.color_scheme = Adw.ColorScheme.FORCE_DARK;
                break;
            default:
                manager.color_scheme = Adw.ColorScheme.DEFAULT;
                break;
            }
        }

        private void show_about()
        {
            var about = new Adw.AboutDialog();
            about.application_name = "Mousa";
            about.application_icon = Config.APP_ID;
            about.developer_name = "Daniel Prieto";
            about.version = Config.VERSION;
            about.comments = _("Configure the buttons, gestures and settings of your Logitech mouse and keyboard.\n\nMousa is an independent project, not affiliated with or endorsed by Logitech.");
            about.website = WEBSITE;
            about.issue_url = WEBSITE + "/issues";
            about.license_type = Gtk.License.GPL_3_0;
            about.copyright = "© 2027 Daniel Prieto";
            // Translators: your name and, optionally, your email, one per line.
            about.translator_credits = _("translator-credits");
            about.present(this.active_window);
        }
    }
}

// Carpeta del ejecutable, o null si no se puede averiguar.
string? executable_directory()
{
    try {
        return Path.get_dirname(FileUtils.read_link("/proc/self/exe"));
    } catch (FileError e) {
        return null;
    }
}

int main(string[] args)
{
    // Sin instalar, el esquema y las traducciones están en la carpeta de
    // compilación, junto al ejecutable.
    string locale_dir = Config.LOCALEDIR;
    string? directory = executable_directory();
    if (directory != null) {
        string schemas = Path.build_filename(directory, "data");
        if (FileUtils.test(Path.build_filename(schemas, "gschemas.compiled"), FileTest.EXISTS)) {
            Environment.set_variable("GSETTINGS_SCHEMA_DIR", schemas, true);
        }
        string local_locale = Path.build_filename(directory, "po");
        if (FileUtils.test(local_locale, FileTest.IS_DIR)) {
            locale_dir = local_locale;
        }
    }
    Intl.setlocale(LocaleCategory.ALL, "");
    Intl.bindtextdomain(Config.GETTEXT_PACKAGE, locale_dir);
    Intl.bind_textdomain_codeset(Config.GETTEXT_PACKAGE, "UTF-8");
    Intl.textdomain(Config.GETTEXT_PACKAGE);

    return new Mousa.Application().run(args);
}
