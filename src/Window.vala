using Mousa.Devices;
using Mousa.Remapping;
using Mousa.Hidpp;
using Mousa.Focus;

namespace Mousa
{

    // Ventana principal: lista de dispositivos y, a la derecha, la página del
    // seleccionado. Solo coordina: cada bloque es un widget de su módulo.
    // La GUI edita la configuración; el daemon la aplica al (re)arrancar.
    public class Window : Adw.ApplicationWindow
    {

        private DevicesController controller;
        private ProfileController profiles;
        private DeviceCatalog catalog;
        private HostLabels host_labels;
        private FocusWatcher focus = new FocusWatcher();

        private Gtk.ListBox device_list;
        // La página se adapta al ancho disponible (ver show_device).
        private const double SIDE_BY_SIDE_MIN_WIDTH = 1030;
        private const int ACTION_PANEL_WIDTH = 350;
        private Adw.BreakpointBin page;
        private Adw.Breakpoint? breakpoint = null;
        private Adw.ToastOverlay toast_overlay;
        private Gtk.Button refresh_button;

        // Página actual (se recrea por dispositivo y al cambiar de perfil).
        private DeviceInfo? current_device = null;
        private ProfileBar? profile_bar = null;
        private DeviceDiagram? diagram = null;
        private ControlGrid? grid = null;
        private ActionPanel? action_panel = null;
        private Gtk.Label? focus_note = null;
        private Adw.Clamp? action_clamp = null;

        public Window(Gtk.Application app, Settings settings)
        {
            Object(application: app, title: "Mousa");
            settings.bind("window-width", this, "default-width", SettingsBindFlags.DEFAULT);
            settings.bind("window-height", this, "default-height", SettingsBindFlags.DEFAULT);
            settings.bind("window-maximized", this, "maximized", SettingsBindFlags.DEFAULT);
            var save_action = new SimpleAction("save", null);
            save_action.activate.connect(() => this.on_save());
            this.add_action(save_action);
            string config_path = Path.build_filename(
                Environment.get_home_dir(), ".config", "mousa", "mappings.json");
            this.profiles = new ProfileController(config_path);
            this.catalog = new DeviceCatalog();
            this.host_labels = new HostLabels(Path.build_filename(
                Path.get_dirname(config_path), "hosts.ini"));
            this.controller = new DevicesController();
            this.controller.loaded.connect(this.on_devices_loaded);
            this.build_ui();
            this.focus.changed.connect(this.update_focus_note);
            this.focus.start.begin();
            this.reload();
        }

        private void build_ui()
        {
            var header = new Adw.HeaderBar();
            header.title_widget = new Adw.WindowTitle("Mousa", _("Settings for Logitech devices"));
            this.refresh_button = new Gtk.Button.from_icon_name("view-refresh-symbolic");
            this.refresh_button.tooltip_text = _("Search for devices again");
            this.refresh_button.clicked.connect(this.reload);
            header.pack_start(this.refresh_button);
            var save_button = new Gtk.Button.with_label(_("Save"));
            save_button.add_css_class("suggested-action");
            save_button.action_name = "win.save";
            header.pack_end(make_menu_button());
            header.pack_end(save_button);

            this.device_list = new Gtk.ListBox();
            this.device_list.add_css_class("device-list");
            this.device_list.row_selected.connect(this.on_device_selected);
            var sidebar = new Gtk.ScrolledWindow();
            sidebar.hscrollbar_policy = Gtk.PolicyType.NEVER;
            sidebar.child = this.device_list;
            sidebar.width_request = 180;

            this.page = new Adw.BreakpointBin();
            this.page.width_request = 480;
            this.page.height_request = 360;
            this.show_status(_("Searching for devices…"), null);

            var paned = new Gtk.Paned(Gtk.Orientation.HORIZONTAL);
            paned.start_child = sidebar;
            paned.end_child = this.page;
            paned.resize_start_child = false;
            paned.shrink_start_child = false;
            paned.shrink_end_child = false;
            paned.position = 270;

            this.toast_overlay = new Adw.ToastOverlay();
            this.toast_overlay.child = paned;
            var view = new Adw.ToolbarView();
            view.top_bar_style = Adw.ToolbarStyle.RAISED_BORDER;
            view.add_top_bar(header);
            view.content = this.toast_overlay;
            this.content = view;
        }

        private static Gtk.MenuButton make_menu_button()
        {
            var scheme = new Menu();
            scheme.append(_("System"), "app.color-scheme::system");
            scheme.append(_("Light"), "app.color-scheme::light");
            scheme.append(_("Dark"), "app.color-scheme::dark");
            var about = new Menu();
            about.append(_("About Mousa"), "app.about");
            var menu = new Menu();
            menu.append_section(_("Theme"), scheme);
            menu.append_section(null, about);
            var button = new Gtk.MenuButton();
            button.icon_name = "open-menu-symbolic";
            button.tooltip_text = _("Main menu");
            button.menu_model = menu;
            button.primary = true;
            return button;
        }

        private void show_status(string title, string? description)
        {
            var status = new Adw.StatusPage();
            status.icon_name = "input-mouse-symbolic";
            status.title = title;
            status.description = description;
            this.page.child = status;
        }

        private void toast(string message)
        {
            var item = new Adw.Toast(message);
            item.use_markup = false;
            this.toast_overlay.add_toast(item);
        }

        // --- Lista de dispositivos ---

        private void reload()
        {
            this.refresh_button.sensitive = false;
            this.controller.load_async();
        }

        private void on_devices_loaded()
        {
            this.refresh_button.sensitive = true;
            string? previous = this.current_device != null ? this.current_device.device_id : null;
            this.current_device = null;
            this.device_list.remove_all();

            Gtk.ListBoxRow? selected = null;
            for (uint i = 0; i < this.controller.devices.get_n_items(); i++) {
                var info = (DeviceInfo) this.controller.devices.get_item(i);
                Gtk.ListBoxRow row = make_device_row(info);
                this.device_list.append(row);
                if (selected == null || info.device_id == previous) {
                    selected = row;
                }
            }
            if (selected != null) {
                this.device_list.select_row(selected);
            } else {
                this.show_status(_("No devices found"),
                    _("Check that it is turned on and connected to this computer."));
            }
        }

        private static Gtk.ListBoxRow make_device_row(DeviceInfo info)
        {
            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
            string[] lines = { info.name, "%s · %s".printf(info.connection, info.battery_text()) };
            string[] classes = { "heading", "caption" };
            for (int i = 0; i < lines.length; i++) {
                var label = new Gtk.Label(lines[i]);
                label.xalign = 0;
                label.ellipsize = Pango.EllipsizeMode.END;
                label.add_css_class(classes[i]);
                box.append(label);
            }
            var row = new Gtk.ListBoxRow();
            row.child = box;
            return row;
        }

        private void on_device_selected(Gtk.ListBoxRow? row)
        {
            if (row != null) {
                this.show_device((DeviceInfo) this.controller.devices.get_item(row.get_index()));
            }
        }

        // --- Página del dispositivo ---

        private void show_device(DeviceInfo info)
        {
            this.current_device = info;
            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 24);
            box.margin_start = box.margin_end = 24;
            box.margin_top = box.margin_bottom = 24;

            var header = new DeviceHeader(info, this.host_labels);
            header.host_label_requested.connect((host) => this.edit_host_label.begin(info, host));
            header.margin_start = header.margin_end = 24;
            header.margin_top = header.margin_bottom = 16;

            this.profile_bar = new ProfileBar(this.profiles, info.device_id);
            this.profile_bar.load_requested.connect((name) => {
                this.change_profile.begin(() => this.profiles.load_profile(info.device_id, name));
            });
            this.profile_bar.create_requested.connect(() => this.create_profile.begin(info.device_id));
            this.profile_bar.delete_requested.connect(() => this.delete_profile.begin(info.device_id));
            this.profile_bar.apps_requested.connect(() => this.edit_apps(info.device_id));
            this.profile_bar.halign = Gtk.Align.END;
            box.append(this.profile_bar);
            this.focus_note = new Gtk.Label(_("This profile will not be applied automatically yet: enable the “Mousa” GNOME extension, which tells which application you are using."));
            this.focus_note.wrap = true;
            this.focus_note.xalign = 1;
            this.focus_note.add_css_class("warning");
            this.focus_note.add_css_class("caption");
            box.append(this.focus_note);
            this.update_focus_note();

            Gtk.Box split;
            Gtk.Box lower;
            SettingsPanel? settings_row = null;
            this.build_controls(info, out split, out lower);
            box.append(split);
            box.append(lower);
            // Los ajustes son del perfil general: no cambian con la aplicación.
            if (SettingsPanel.has_settings(info)
                && this.profiles.active_apps(info.device_id).length == 0) {
                var settings = new SettingsPanel(info, this.profiles);
                lower.append(settings);
                // Con toda la fila para ellos, los grupos van en columnas.
                if (settings.get_prev_sibling() == null) {
                    settings.orientation = Gtk.Orientation.HORIZONTAL;
                    settings.homogeneous = true;
                    settings_row = settings;
                }
            }
            lower.visible = lower.get_first_child() != null;

            // Sin ancho suficiente, cabecera y editor se apilan.
            if (this.breakpoint != null) {
                this.page.remove_breakpoint(this.breakpoint);
            }
            this.breakpoint = new Adw.Breakpoint(new Adw.BreakpointCondition.length(
                Adw.BreakpointConditionLengthType.MAX_WIDTH, SIDE_BY_SIDE_MIN_WIDTH, Adw.LengthUnit.PX));
            this.breakpoint.add_setter(header, "orientation", Gtk.Orientation.VERTICAL);
            this.breakpoint.add_setter(split, "orientation", Gtk.Orientation.VERTICAL);
            this.breakpoint.add_setter(lower, "orientation", Gtk.Orientation.VERTICAL);
            this.breakpoint.add_setter(lower, "homogeneous", false);
            if (settings_row != null) {
                this.breakpoint.add_setter(settings_row, "orientation", Gtk.Orientation.VERTICAL);
                this.breakpoint.add_setter(settings_row, "homogeneous", false);
            }
            this.breakpoint.add_setter(this.action_clamp, "maximum-size", int.MAX);
            // Apilados, el scroll es el de la página: nada encoge ni tiene
            // scroll propio.
            this.breakpoint.add_setter(this.action_panel.scroller, "vscrollbar-policy", Gtk.PolicyType.NEVER);
            if (this.diagram != null) {
                this.breakpoint.add_setter(this.diagram, "shrinkable", false);
            }
            this.page.add_breakpoint(this.breakpoint);

            var scroll = new Gtk.ScrolledWindow();
            scroll.child = box;
            scroll.vexpand = true;
            // La cabecera queda fuera del scroll para estar siempre a la vista.
            var layout = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
            layout.append(header);
            layout.append(new Gtk.Separator(Gtk.Orientation.HORIZONTAL));
            layout.append(scroll);
            this.page.child = layout;
        }

        private void update_focus_note()
        {
            if (this.focus_note != null && this.current_device != null) {
                this.focus_note.visible = !this.focus.available
                    && this.profiles.active_apps(this.current_device.device_id).length > 0;
            }
        }

        // split: imagen con el panel de acciones al lado. lower: fila inferior,
        // donde van los ajustes y, si la imagen es apaisada, el panel.
        private void build_controls(DeviceInfo info, out Gtk.Box split, out Gtk.Box lower)
        {
            DeviceDefinition? definition = this.catalog.find(info);
            this.diagram = definition != null ? new DeviceDiagram(definition) : null;

            // Solo se pueden reasignar los controles que el firmware desvía.
            ControlInfo[] others = {};
            string[] fixed_names = {};
            foreach (ControlInfo control in info.controls) {
                if (control.has_flag(ControlInfo.FLAG_VIRTUAL)) {
                    continue;
                }
                string name = ControlNames.name_for_cid(control.cid);
                if (!control.has_flag(ControlInfo.FLAG_DIVERTABLE)) {
                    fixed_names += name;
                } else if (definition != null && definition.zone_for(control.cid) != null) {
                    this.diagram.add_control(control.cid, name);
                } else {
                    others += control;
                }
            }

            var left = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            left.hexpand = true;
            if (this.diagram != null) {
                this.diagram.control_selected.connect(this.on_control_selected);
                left.append(this.diagram);
            }
            this.grid = new ControlGrid(others);
            this.grid.control_selected.connect(this.on_control_selected);
            this.grid.visible = others.length > 0;
            left.append(this.grid);
            if (fixed_names.length > 0) {
                var note = new Gtk.Label(_("The device does not allow reassigning: %s.")
                    .printf(string.joinv(", ", fixed_names)));
                note.wrap = true;
                note.xalign = 0;
                note.add_css_class("dim-label");
                note.add_css_class("caption");
                left.append(note);
            }

            this.action_panel = new ActionPanel(info.device_id);
            this.action_panel.mapping_changed.connect(this.on_mapping_changed);

            bool wide = definition != null && definition.is_wide();
            split = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 24);
            lower = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 24);
            lower.homogeneous = true;
            split.append(left);
            if (!wide) {
                // Lado a lado se ocupa el alto de la ventana: la imagen se
                // centra y se adapta, y el panel lleva su propio scroll.
                split.vexpand = true;
                if (this.diagram != null) {
                    this.diagram.vexpand = true;
                    this.diagram.shrinkable = true;
                }
            }
            // Al lado de la imagen, ancho fijo: si dependiera del control
            // seleccionado, la imagen se movería al cambiar de uno a otro.
            this.action_clamp = new Adw.Clamp();
            this.action_clamp.child = this.action_panel;
            this.action_clamp.maximum_size = wide ? int.MAX : ACTION_PANEL_WIDTH;
            this.action_clamp.tightening_threshold = this.action_clamp.maximum_size;
            (wide ? lower : split).append(this.action_clamp);
            foreach (ControlInfo control in info.controls) {
                this.update_control(control.cid);
            }
            // Empezar con el primer control del dibujo ya seleccionado.
            if (definition != null && definition.zones.length > 0) {
                this.on_control_selected(definition.zones[0].cid);
            }
        }

        private void on_control_selected(uint16 cid)
        {
            foreach (ControlInfo control in this.current_device.controls) {
                if (control.cid == cid) {
                    if (this.diagram != null) {
                        this.diagram.select(cid);
                    }
                    this.grid.select(cid);
                    this.action_panel.show_control(control,
                        this.profiles.mapping_for(this.current_device.device_id, cid));
                }
            }
        }

        private void on_mapping_changed(uint16 cid, ControlMapping? mapping)
        {
            if (mapping != null) {
                this.profiles.set_mapping(mapping);
            } else {
                this.profiles.remove_mapping(this.current_device.device_id, cid);
            }
            this.update_control(cid);
        }

        private void update_control(uint16 cid)
        {
            ControlMapping? mapping = this.profiles.mapping_for(this.current_device.device_id, cid);
            string text = ActionLabels.describe_mapping(mapping);
            if (this.diagram != null) {
                this.diagram.set_action(cid, text, mapping != null);
            }
            this.grid.set_action(cid, text);
        }

        private async void edit_host_label(DeviceInfo info, HostInfo host)
        {
            var entry = new Gtk.Entry();
            entry.text = this.host_labels.get_label(info.device_id, host.index);
            entry.placeholder_text = _("For example, Windows 11");
            entry.activates_default = true;
            var dialog = new Adw.AlertDialog(_("Label for computer %d").printf(host.index + 1),
                _("The device knows it as “%s”. Leave it empty to use what the device reports.")
                    .printf(host.name));
            dialog.extra_child = entry;
            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("apply", _("Apply"));
            dialog.set_response_appearance("apply", Adw.ResponseAppearance.SUGGESTED);
            dialog.default_response = "apply";
            dialog.close_response = "cancel";
            if ((yield dialog.choose(this, null)) != "apply") {
                return;
            }
            try {
                this.host_labels.set_label(info.device_id, host.index, entry.text.strip());
            } catch (Error e) {
                this.toast(_("Could not save the label: %s").printf(e.message));
            }
            if (this.current_device == info) {
                this.show_device(info);
            }
        }

        // --- Guardar y perfiles ---

        private void on_save()
        {
            try {
                this.profiles.save();
            } catch (Error e) {
                this.toast(_("Could not save: %s").printf(e.message));
                return;
            }
            this.apply_to_daemon.begin(_("Saved"));
        }

        private async void apply_to_daemon(string done)
        {
            try {
                if (yield DaemonService.restart_if_used()) {
                    this.toast(_("%s and applied").printf(done));
                } else {
                    this.toast(_("%s. The mousa service is not enabled: not applied yet").printf(done));
                }
            } catch (Error e) {
                this.toast(_("%s, but it could not be applied: %s").printf(done, e.message));
            }
        }

        private delegate void ProfileOperation() throws Error;

        // Ejecuta una operación que cambia el perfil activo, resolviendo
        // antes los cambios sin guardar del dispositivo.
        private async void change_profile(owned ProfileOperation operation)
        {
            DeviceInfo info = this.current_device;
            string before = this.profiles.applied_json();
            try {
                if (yield this.resolve_unsaved(info.device_id)) {
                    operation();
                    // Abrir un perfil de aplicaciones no cambia nada en uso.
                    if (this.profiles.applied_json() != before) {
                        this.apply_to_daemon.begin(
                            _("Profile “%s” loaded").printf(this.profiles.active_name(info.device_id)));
                    }
                }
            } catch (Error e) {
                this.toast(_("Could not change the profile: %s").printf(e.message));
            }
            // También al cancelar: el selector debe volver al perfil activo.
            if (this.current_device == info) {
                this.show_device(info);
            }
        }

        // Devuelve false si el usuario cancela.
        private async bool resolve_unsaved(string device_id) throws Error
        {
            if (!this.profiles.is_dirty(device_id)) {
                return true;
            }
            var dialog = new Adw.AlertDialog(_("Save changes?"),
                _("The profile “%s” has unsaved changes.").printf(this.profiles.active_name(device_id)));
            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("discard", _("Discard"));
            dialog.add_response("save", _("Save"));
            dialog.set_response_appearance("discard", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.set_response_appearance("save", Adw.ResponseAppearance.SUGGESTED);
            dialog.default_response = "save";
            dialog.close_response = "cancel";
            switch (yield dialog.choose(this, null)) {
            case "save":
                this.profiles.save();
                return true;
            case "discard":
                this.profiles.discard(device_id);
                return true;
            default:
                return false;
            }
        }

        private async void create_profile(string device_id)
        {
            var entry = new Gtk.Entry();
            entry.placeholder_text = _("Profile name");
            entry.activates_default = true;
            var dialog = new Adw.AlertDialog(_("Add profile"),
                _("It starts as a copy of the current profile."));
            var only_apps = new Gtk.CheckButton.with_label(_("Use only in some applications"));
            var fields = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            fields.append(entry);
            fields.append(only_apps);
            dialog.extra_child = fields;
            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("create", _("Add"));
            dialog.set_response_appearance("create", Adw.ResponseAppearance.SUGGESTED);
            dialog.default_response = "create";
            dialog.close_response = "cancel";
            dialog.set_response_enabled("create", false);
            string[] existing = this.profiles.profile_names(device_id);
            entry.changed.connect(() => {
                string text = entry.text.strip();
                dialog.set_response_enabled("create", text != "" && !(text in existing));
            });
            if ((yield dialog.choose(this, null)) != "create") {
                return;
            }
            string name = entry.text.strip();
            if (!only_apps.active) {
                yield this.change_profile(() => this.profiles.create_profile(device_id, name, {}));
                return;
            }
            var chooser = new AppChooser({}, this.profiles.taken_apps(device_id, null));
            chooser.chosen.connect((apps) => {
                string[] selected = apps;
                this.change_profile.begin(
                    () => this.profiles.create_profile(device_id, name, selected));
            });
            chooser.present(this);
        }

        private void edit_apps(string device_id)
        {
            var chooser = new AppChooser(this.profiles.active_apps(device_id),
                this.profiles.taken_apps(device_id, this.profiles.active_name(device_id)));
            chooser.chosen.connect((apps) => {
                try {
                    this.profiles.set_active_apps(device_id, apps);
                } catch (Error e) {
                    this.toast(_("Could not change the applications: %s").printf(e.message));
                    return;
                }
                this.profile_bar.refresh();
                this.apply_to_daemon.begin(_("Applications saved"));
            });
            chooser.present(this);
        }

        private async void delete_profile(string device_id)
        {
            var dialog = new Adw.AlertDialog(_("Delete the profile?"),
                _("“%s” will be deleted and another profile of the device will be loaded.")
                    .printf(this.profiles.active_name(device_id)));
            dialog.add_response("cancel", _("Cancel"));
            dialog.add_response("delete", _("Delete"));
            dialog.set_response_appearance("delete", Adw.ResponseAppearance.DESTRUCTIVE);
            dialog.close_response = "cancel";
            if ((yield dialog.choose(this, null)) != "delete") {
                return;
            }
            // Los cambios sin guardar se van con el perfil que se elimina.
            this.profiles.discard(device_id);
            yield this.change_profile(() => this.profiles.delete_active(device_id));
        }
    }
}
