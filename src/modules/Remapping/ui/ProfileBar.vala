namespace Mousa.Remapping
{

    // Selector de perfil del dispositivo, con botones de añadir y eliminar.
    // Solo pide las operaciones: la ventana decide qué hacer con los cambios
    // sin guardar y luego llama a refresh().
    public class ProfileBar : Gtk.Box
    {

        public signal void load_requested(string name);
        public signal void create_requested();
        public signal void delete_requested();

        private ProfileController profiles;
        private string device_id;
        private Gtk.DropDown dropdown;
        private Gtk.Button delete_button;
        private string[] names = {};
        private bool loading = false;

        public ProfileBar(ProfileController profiles, string device_id)
        {
            Object(orientation: Gtk.Orientation.HORIZONTAL, spacing: 8);
            this.profiles = profiles;
            this.device_id = device_id;

            var title = new Gtk.Label("Perfil");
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
            add_button.tooltip_text = "Añadir perfil";
            add_button.clicked.connect(() => this.create_requested());
            this.append(add_button);

            this.delete_button = new Gtk.Button.from_icon_name("user-trash-symbolic");
            this.delete_button.tooltip_text = "Eliminar este perfil";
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
            this.delete_button.sensitive = this.names.length > 1;
            this.loading = false;
        }
    }
}
