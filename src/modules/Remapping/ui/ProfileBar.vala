namespace Mousa.Remapping
{

    // Selector de perfil del dispositivo, con botones de añadir y eliminar y,
    // en los que no son generales, las aplicaciones en las que se usan.
    // Solo pide las operaciones: la ventana decide qué hacer con los cambios
    // sin guardar y luego llama a refresh().
    public class ProfileBar : Gtk.Box
    {

        public signal void load_requested(string name);
        public signal void create_requested();
        public signal void delete_requested();
        public signal void apps_requested();

        private ProfileController profiles;
        private string device_id;
        private Gtk.DropDown dropdown;
        private Gtk.Button delete_button;
        private Gtk.Button apps_button;
        private Gtk.Label apps_label;
        private string[] names = {};
        private bool loading = false;

        public ProfileBar(ProfileController profiles, string device_id)
        {
            Object(orientation: Gtk.Orientation.HORIZONTAL, spacing: 8);
            this.profiles = profiles;
            this.device_id = device_id;

            this.apps_label = new Gtk.Label(null);
            this.apps_label.ellipsize = Pango.EllipsizeMode.END;
            this.apps_label.max_width_chars = 32;
            this.apps_button = new Gtk.Button();
            this.apps_button.child = this.apps_label;
            this.apps_button.add_css_class("flat");
            this.apps_button.clicked.connect(() => this.apps_requested());
            this.append(this.apps_button);

            var title = new Gtk.Label(_("Profile"));
            title.add_css_class("heading");
            this.append(title);

            this.dropdown = new Gtk.DropDown(null, null);
            this.dropdown.width_request = 220;
            this.dropdown.notify["selected"].connect(() => {
                if (!this.loading && this.dropdown.selected < this.names.length) {
                    this.load_requested(this.names[this.dropdown.selected]);
                }
            });
            this.append(this.dropdown);

            var add_button = new Gtk.Button.from_icon_name("list-add-symbolic");
            add_button.tooltip_text = _("Add profile");
            add_button.clicked.connect(() => this.create_requested());
            this.append(add_button);

            this.delete_button = new Gtk.Button.from_icon_name("user-trash-symbolic");
            this.delete_button.tooltip_text = _("Delete this profile");
            this.delete_button.clicked.connect(() => this.delete_requested());
            this.append(this.delete_button);

            this.refresh();
        }

        public void refresh()
        {
            this.loading = true;
            this.names = this.profiles.profile_names(this.device_id);
            this.dropdown.model = new Gtk.StringList(this.names);
            string active = this.profiles.active_name(this.device_id);
            for (uint i = 0; i < this.names.length; i++) {
                if (this.names[i] == active) {
                    this.dropdown.selected = i;
                }
            }
            this.delete_button.sensitive = this.profiles.can_delete_active(this.device_id);
            string[] apps = this.profiles.active_apps(this.device_id);
            this.apps_button.visible = apps.length > 0;
            if (apps.length > 0) {
                string text = AppNames.describe(apps);
                this.apps_label.label = _("Only in %s").printf(text);
                this.apps_button.tooltip_text = _("%s\nClick to change the applications").printf(text);
            }
            this.loading = false;
        }
    }
}
