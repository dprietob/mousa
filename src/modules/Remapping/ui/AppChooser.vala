namespace Mousa.Remapping
{

    // Diálogo para elegir las aplicaciones de un perfil (al menos una).
    public class AppChooser : Adw.Dialog
    {

        public signal void chosen(string[] apps);

        private Gtk.Button apply_button;
        private Gtk.SearchEntry search;
        private GenericSet<string> selected = new GenericSet<string>(str_hash, str_equal);

        // taken: aplicación -> perfil del mismo dispositivo que ya la usa.
        public AppChooser(string[] current, HashTable<string, string> taken)
        {
            Object(title: _("Profile applications"), content_width: 460, content_height: 600);
            foreach (string id in current) {
                this.selected.add(id);
            }

            var header = new Adw.HeaderBar();
            header.show_start_title_buttons = false;
            header.show_end_title_buttons = false;
            var cancel = new Gtk.Button.with_label(_("Cancel"));
            cancel.clicked.connect(() => this.close());
            header.pack_start(cancel);
            this.apply_button = new Gtk.Button.with_label(_("Apply"));
            this.apply_button.add_css_class("suggested-action");
            this.apply_button.sensitive = current.length > 0;
            this.apply_button.clicked.connect(() => {
                string[] apps = {};
                this.selected.foreach((id) => { apps += id; });
                this.close();
                this.chosen(apps);
            });
            header.pack_end(this.apply_button);

            this.search = new Gtk.SearchEntry();
            this.search.placeholder_text = _("Search applications");
            this.search.margin_start = this.search.margin_end = 12;
            this.search.margin_bottom = 12;

            var list = new Gtk.ListBox();
            list.selection_mode = Gtk.SelectionMode.NONE;
            list.add_css_class("boxed-list");
            list.valign = Gtk.Align.START;
            list.margin_start = list.margin_end = 12;
            list.margin_top = list.margin_bottom = 12;
            list.set_placeholder(new Gtk.Label(_("No matching applications")));

            var known = new GenericSet<string>(str_hash, str_equal);
            foreach (AppInfo app in AppNames.installed()) {
                known.add(app.get_id());
                list.append(this.make_row(app.get_id(), app.get_display_name(), app.get_icon(),
                    taken.get(app.get_id())));
            }
            // Las que ya no están instaladas siguen a la vista para quitarlas.
            foreach (string id in current) {
                if (!known.contains(id)) {
                    list.prepend(this.make_row(id, id, null, null));
                }
            }
            list.set_filter_func((row) => {
                string text = this.search.text.strip().casefold();
                return text == "" || ((Adw.ActionRow) row).title.casefold().contains(text);
            });
            this.search.search_changed.connect(() => list.invalidate_filter());

            var scroll = new Gtk.ScrolledWindow();
            scroll.hscrollbar_policy = Gtk.PolicyType.NEVER;
            scroll.child = list;
            var view = new Adw.ToolbarView();
            view.add_top_bar(header);
            view.add_top_bar(this.search);
            view.content = scroll;
            this.child = view;
            this.focus_widget = this.search;
        }

        private Adw.ActionRow make_row(string id, string name, Icon? icon, string? owner)
        {
            var row = new Adw.ActionRow();
            row.use_markup = false;
            row.title = name;
            var image = new Gtk.Image();
            image.gicon = icon ?? new ThemedIcon("application-x-executable");
            image.pixel_size = 32;
            row.add_prefix(image);
            var check = new Gtk.CheckButton();
            check.valign = Gtk.Align.CENTER;
            check.active = this.selected.contains(id);
            check.toggled.connect(() => {
                if (check.active) {
                    this.selected.add(id);
                } else {
                    this.selected.remove(id);
                }
                this.apply_button.sensitive = this.selected.length > 0;
            });
            row.add_suffix(check);
            row.activatable_widget = check;
            if (owner != null) {
                row.subtitle = _("Already used in the profile “%s”").printf(owner);
                row.sensitive = false;
            }
            return row;
        }
    }
}
