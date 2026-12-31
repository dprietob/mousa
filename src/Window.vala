using Mousa.Devices;
using Mousa.Remapping;
using Mousa.Hidpp;

namespace Mousa
{

    // Ventana principal: lista de dispositivos (sidebar) y, a la derecha,
    // controles + editor de acciones + ajustes del dispositivo seleccionado.
    // La GUI edita el perfil JSON; el daemon lo aplica al (re)arrancar.
    public class Window : Gtk.ApplicationWindow
    {

        private DevicesController controller;
        private ProfileController profiles;
        private Gtk.ListBox device_list;
        private Gtk.Box detail_box;
        private Gtk.FlowBox controls_flow;
        private Adw.ToastOverlay toast_overlay;

        private DeviceInfo? current_device = null;
        private ControlInfo? current_control = null;
        private ActionEditor? action_editor = null;
        private GestureEditor? gesture_editor = null;

        // Widgets de ajustes (se recrean por dispositivo).
        private Gtk.Switch? backlight_switch = null;
        private Gtk.DropDown? backlight_mode_dropdown = null;
        private Gtk.SpinButton? backlight_level_spin = null;
        private Gtk.Switch? fn_switch = null;
        private Gtk.CheckButton[] disable_checks = {};
        private uint[] disable_bits = {};
        private Gtk.DropDown? os_dropdown = null;
        private OsDescriptor[] os_list = {};

        public Window(Gtk.Application app)
        {
            Object(application: app, title: "Mousa", width_request: 960, height_request: 620);
            string config_path = Path.build_filename(
                Environment.get_home_dir(), ".config", "mousa", "mappings.json");
            this.profiles = new ProfileController(config_path);
            this.controller = new DevicesController();
            this.controller.loaded.connect(this.on_devices_loaded);
            this.build_ui();
            this.controller.load_async();
        }

        private void build_ui()
        {
            var header = new Adw.HeaderBar();
            header.title_widget = new Adw.WindowTitle("Mousa", "Configuración de dispositivos Logitech");

            var refresh_btn = new Gtk.Button.with_label("Actualizar");
            refresh_btn.clicked.connect(() => this.controller.load_async());
            header.pack_start(refresh_btn);

            var save_btn = new Gtk.Button.with_label("Guardar");
            save_btn.add_css_class("suggested-action");
            save_btn.clicked.connect(this.on_save);
            header.pack_end(save_btn);
            this.set_titlebar(header);

            var sidebar_title = new Gtk.Label("<b>Dispositivos</b>");
            sidebar_title.use_markup = true;
            sidebar_title.halign = Gtk.Align.START;
            sidebar_title.margin_start = 12;
            sidebar_title.margin_top = 12;
            sidebar_title.margin_bottom = 6;

            this.device_list = new Gtk.ListBox();
            this.device_list.selection_mode = Gtk.SelectionMode.SINGLE;
            this.device_list.row_selected.connect(this.on_device_selected);
            var sidebar_scroll = new Gtk.ScrolledWindow();
            sidebar_scroll.set_child(this.device_list);
            sidebar_scroll.width_request = 260;
            sidebar_scroll.hexpand = false;
            sidebar_scroll.vexpand = true;

            var sidebar = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
            sidebar.append(sidebar_title);
            sidebar.append(sidebar_scroll);

            this.detail_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            this.detail_box.margin_start = 18;
            this.detail_box.margin_end = 18;
            this.detail_box.margin_top = 18;
            this.detail_box.margin_bottom = 18;
            var detail_scroll = new Gtk.ScrolledWindow();
            detail_scroll.set_child(this.detail_box);
            detail_scroll.hexpand = true;
            detail_scroll.vexpand = true;

            var placeholder = new Gtk.Label("Cargando dispositivos…");
            placeholder.add_css_class("dim-label");
            this.detail_box.append(placeholder);

            var main_box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 0);
            main_box.append(sidebar);
            main_box.append(new Gtk.Separator(Gtk.Orientation.VERTICAL));
            main_box.append(detail_scroll);

            this.toast_overlay = new Adw.ToastOverlay();
            this.toast_overlay.child = main_box;
            this.set_child(this.toast_overlay);
        }

        private void on_devices_loaded()
        {
            this.clear_listbox(this.device_list);
            Gtk.ListBoxRow? first_row = null;
            for (uint i = 0; i < this.controller.devices.get_n_items(); i++) {
                var info = (DeviceInfo) this.controller.devices.get_item(i);
                var row = new Gtk.ListBoxRow();
                var name_label = new Gtk.Label("<b>%s</b>".printf(info.name));
                name_label.use_markup = true;
                name_label.halign = Gtk.Align.START;
                var sub_label = new Gtk.Label("%s · %s".printf(info.subtitle, info.battery_text()));
                sub_label.halign = Gtk.Align.START;
                sub_label.add_css_class("dim-label");
                sub_label.add_css_class("caption-heading");
                var text_col = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
                text_col.append(name_label);
                text_col.append(sub_label);
                string row_icon_name = info.name.contains("Keys")
                    ? "input-keyboard-symbolic" : "input-mouse-symbolic";
                var row_icon = new Gtk.Image.from_icon_name(row_icon_name);
                row_icon.pixel_size = 28;
                var inner = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 10);
                inner.margin_top = 8;
                inner.margin_bottom = 8;
                inner.margin_start = 12;
                inner.margin_end = 12;
                inner.append(row_icon);
                inner.append(text_col);
                row.set_child(inner);
                this.device_list.append(row);
                if (first_row == null) {
                    first_row = row;
                }
            }
            if (first_row != null) {
                this.device_list.select_row(first_row);
            } else {
                this.clear_box(this.detail_box);
                var empty = new Gtk.Label("No se detecta ningún dispositivo Logitech");
                this.detail_box.append(empty);
            }
        }

        private void on_device_selected(Gtk.ListBoxRow? row)
        {
            if (row == null) {
                return;
            }
            int index = row.get_index();
            if (index < 0 || index >= (int) this.controller.devices.get_n_items()) {
                return;
            }
            var info = (DeviceInfo) this.controller.devices.get_item((uint) index);
            this.show_device(info);
        }

        private void show_device(DeviceInfo info)
        {
            this.apply_current_editor();
            this.current_device = info;
            this.current_control = null;
            this.action_editor = null;
            this.gesture_editor = null;
            this.backlight_switch = null;
            this.backlight_mode_dropdown = null;
            this.backlight_level_spin = null;
            this.fn_switch = null;
            this.disable_checks = {};
            this.disable_bits = {};
            this.os_dropdown = null;
            this.os_list = {};

            this.clear_box(this.detail_box);

            var header_box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 14);
            string icon_name = info.name.contains("Keys")
                ? "input-keyboard-symbolic" : "input-mouse-symbolic";
            var icon = new Gtk.Image.from_icon_name(icon_name);
            icon.pixel_size = 48;
            icon.valign = Gtk.Align.START;
            header_box.append(icon);

            var text_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
            var name_label = new Gtk.Label("<big><b>%s</b></big>".printf(info.name));
            name_label.use_markup = true;
            name_label.halign = Gtk.Align.START;
            text_box.append(name_label);
            var sub_label = new Gtk.Label(info.subtitle);
            sub_label.halign = Gtk.Align.START;
            sub_label.add_css_class("dim-label");
            text_box.append(sub_label);
            if (info.battery >= 0) {
                var battery_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);
                var level_bar = new Gtk.LevelBar();
                level_bar.min_value = 0;
                level_bar.max_value = 100;
                level_bar.value = info.battery;
                level_bar.width_request = 160;
                level_bar.valign = Gtk.Align.CENTER;
                battery_row.append(level_bar);
                battery_row.append(new Gtk.Label(info.battery_text()));
                text_box.append(battery_row);
            }
            header_box.append(text_box);
            this.detail_box.append(header_box);

            this.build_settings_section(info);
            this.build_controls_section(info);
        }

        private void build_settings_section(DeviceInfo info)
        {
            bool has_settings = info.backlight != null || info.fn_swap >= 0
                || info.disable_supported >= 0 || info.os_descriptors.length > 0;
            if (!has_settings) {
                return;
            }
            DeviceSettings? prof = this.profiles.profile.find_settings(info.device_id);

            var section = new Gtk.Box(Gtk.Orientation.VERTICAL, 8);
            section.margin_top = 12;
            var title = new Gtk.Label("<b>Ajustes del dispositivo</b>");
            title.use_markup = true;
            title.halign = Gtk.Align.START;
            section.append(title);

            if (info.backlight != null) {
                BacklightInfo bl = info.backlight;
                var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
                row.append(new Gtk.Label("Retroiluminación activada"));
                bool active = prof != null && prof.has_backlight_enabled
                    ? prof.backlight_enabled : bl.enabled;
                this.backlight_switch = new Gtk.Switch();
                this.backlight_switch.active = active;
                this.backlight_switch.halign = Gtk.Align.START;
                row.append(this.backlight_switch);
                section.append(row);

                int mode = prof != null && prof.backlight_mode >= 0 ? prof.backlight_mode : bl.mode();
                this.backlight_mode_dropdown = new Gtk.DropDown.from_strings({
                    "Activada", "Automática", "Manual"
                });
                this.backlight_mode_dropdown.selected = mode == 1 ? 1 : (mode == 3 ? 2 : 0);
                section.append(this.backlight_mode_dropdown);

                double level = prof != null && prof.backlight_level >= 0
                    ? prof.backlight_level : bl.level;
                this.backlight_level_spin = new Gtk.SpinButton.with_range(0, 255, 1);
                this.backlight_level_spin.value = level;
                var level_row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
                level_row.append(new Gtk.Label("Nivel (modo manual)"));
                level_row.append(this.backlight_level_spin);
                section.append(level_row);
            }

            if (info.fn_swap >= 0) {
                var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
                row.append(new Gtk.Label("F1-F12 ejecutan su función especial por defecto"));
                this.fn_switch = new Gtk.Switch();
                this.fn_switch.active = prof != null && prof.fn_swap >= 0
                    ? prof.fn_swap == 1 : info.fn_swap == 1;
                this.fn_switch.halign = Gtk.Align.START;
                row.append(this.fn_switch);
                section.append(row);
            }

            if (info.disable_supported >= 0) {
                string[] names = { "CapsLock", "NumLock", "ScrollLock", "Insert", "Win" };
                uint[] bits = { 0x01, 0x02, 0x04, 0x08, 0x10 };
                for (int i = 0; i < names.length; i++) {
                    if ((info.disable_supported & bits[i]) == 0) {
                        continue;
                    }
                    var check = new Gtk.CheckButton.with_label("Desactivar %s".printf(names[i]));
                    int mask = prof != null && prof.disable_mask >= 0
                        ? prof.disable_mask : info.disable_mask;
                    check.active = mask >= 0 && (mask & bits[i]) != 0;
                    this.disable_checks += check;
                    this.disable_bits += bits[i];
                    section.append(check);
                }
            }

            if (info.os_descriptors.length > 0) {
                this.os_list = info.os_descriptors;
                string[] labels = {};
                uint selected = 0;
                for (uint i = 0; i < this.os_list.length; i++) {
                    labels += this.os_list[i].os_name();
                    bool is_current = prof != null && prof.os != ""
                        ? this.os_list[i].os_name().ascii_up() == prof.os.ascii_up()
                        : (int) this.os_list[i].platform == info.platform;
                    if (is_current) {
                        selected = i;
                    }
                }
                this.os_dropdown = new Gtk.DropDown.from_strings(labels);
                this.os_dropdown.selected = selected;
                var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
                row.append(new Gtk.Label("Sistema operativo"));
                row.append(this.os_dropdown);
                section.append(row);
            }

            this.detail_box.append(section);
        }

        private void build_controls_section(DeviceInfo info)
        {
            var title = new Gtk.Label("<b>Controles</b>");
            title.use_markup = true;
            title.halign = Gtk.Align.START;
            title.margin_top = 12;
            this.detail_box.append(title);

            this.controls_flow = new Gtk.FlowBox();
            this.controls_flow.selection_mode = Gtk.SelectionMode.NONE;
            this.controls_flow.max_children_per_line = 2;
            this.controls_flow.min_children_per_line = 2;
            this.controls_flow.column_spacing = 8;
            this.controls_flow.row_spacing = 8;
            this.controls_flow.homogeneous = true;
            this.controls_flow.child_activated.connect(this.on_control_activated);
            string card_icon = info.name.contains("Keys")
                ? "input-keyboard-symbolic" : "input-mouse-symbolic";
            foreach (ControlInfo control in info.controls) {
                ControlMapping? mapping = this.profiles.mapping_for(info.device_id, control.cid);
                string summary = mapping != null
                    ? mapping.action.to_string()
                    : "Nativo (task 0x%04X)".printf(control.task_id);
                var child = new Gtk.FlowBoxChild();
                var name_label = new Gtk.Label("<b>%s</b>".printf(ControlNames.name_for_cid(control.cid)));
                name_label.use_markup = true;
                name_label.halign = Gtk.Align.START;
                name_label.wrap = true;
                var sub_label = new Gtk.Label("cid 0x%04X · %s".printf(control.cid, summary));
                sub_label.halign = Gtk.Align.START;
                sub_label.add_css_class("dim-label");
                sub_label.wrap = true;
                var inner = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
                inner.margin_top = 8;
                inner.margin_bottom = 8;
                inner.margin_start = 12;
                inner.margin_end = 12;
                var icon = new Gtk.Image.from_icon_name(card_icon);
                icon.pixel_size = 20;
                icon.halign = Gtk.Align.START;
                inner.append(icon);
                inner.append(name_label);
                inner.append(sub_label);
                child.set_child(inner);
                this.controls_flow.append(child);
            }
            this.controls_flow.hexpand = true;

            // Master-detalle: tarjetas a la izquierda, editor a la derecha.
            var split = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 14);
            split.append(this.controls_flow);

            var editor_frame = new Gtk.Frame(null);
            editor_frame.width_request = 320;
            editor_frame.valign = Gtk.Align.START;
            var editor_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 8);
            editor_box.margin_start = 12;
            editor_box.margin_end = 12;
            editor_box.margin_top = 12;
            editor_box.margin_bottom = 12;
            var editor_title = new Gtk.Label("Acción del control seleccionado");
            editor_title.halign = Gtk.Align.START;
            editor_title.add_css_class("dim-label");
            editor_box.append(editor_title);

            // Acciones rápidas predefinidas (al estilo Logi Options+).
            var presets_label = new Gtk.Label("<b>Acciones rápidas</b>");
            presets_label.use_markup = true;
            presets_label.halign = Gtk.Align.START;
            editor_box.append(presets_label);
            var presets_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.add_preset(presets_box, "Copiar", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_C }));
            this.add_preset(presets_box, "Pegar", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_V }));
            this.add_preset(presets_box, "Cortar", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_X }));
            this.add_preset(presets_box, "Deshacer", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_Z }));
            this.add_preset(presets_box, "Seleccionar todo", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_A }));
            this.add_preset(presets_box, "Pestaña nueva", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_T }));
            this.add_preset(presets_box, "Cerrar pestaña", this.preset_combo({ Linux.Input.KEY_LEFTCTRL, Linux.Input.KEY_W }));
            this.add_preset(presets_box, "Atrás (navegador)", this.preset_mouse((uint16) Linux.Input.BTN_SIDE));
            this.add_preset(presets_box, "Adelante (navegador)", this.preset_mouse((uint16) Linux.Input.BTN_EXTRA));
            this.add_preset(presets_box, "Subir volumen", this.preset_key((uint16) Linux.Input.KEY_VOLUMEUP));
            this.add_preset(presets_box, "Bajar volumen", this.preset_key((uint16) Linux.Input.KEY_VOLUMEDOWN));
            this.add_preset(presets_box, "Silencio", this.preset_key((uint16) Linux.Input.KEY_MUTE));
            this.add_preset(presets_box, "Reproducir/Pausar", this.preset_key((uint16) Linux.Input.KEY_PLAYPAUSE));
            this.add_preset(presets_box, "Bloquear pantalla", this.preset_combo({ Linux.Input.KEY_LEFTMETA, Linux.Input.KEY_L }));
            editor_box.append(presets_box);

            this.action_editor = new ActionEditor();
            editor_box.append(this.action_editor);
            this.gesture_editor = new GestureEditor();
            this.gesture_editor.visible = false;
            editor_box.append(this.gesture_editor);
            editor_frame.set_child(editor_box);
            split.append(editor_frame);
            this.detail_box.append(split);
        }

        private void add_preset(Gtk.Box box, string label, RemapAction action)
        {
            var button = new Gtk.Button.with_label(label);
            button.halign = Gtk.Align.START;
            button.clicked.connect(() => {
                if (this.action_editor != null) {
                    this.action_editor.set_action(action);
                }
            });
            box.append(button);
        }

        private RemapAction preset_key(uint16 code)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.KEY;
            action.key_code = code;
            return action;
        }

        private RemapAction preset_mouse(uint16 code)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.MOUSE_BUTTON;
            action.mouse_button = code;
            return action;
        }

        private RemapAction preset_combo(int[] linux_codes)
        {
            var action = new RemapAction();
            action.kind = RemapActionKind.COMBO;
            uint16[] codes = {};
            foreach (int code in linux_codes) {
                codes += (uint16) code;
            }
            action.combo_codes = codes;
            return action;
        }

        private void on_control_activated(Gtk.FlowBoxChild child)
        {
            if (this.current_device == null) {
                return;
            }
            int index = child.get_index();
            if (index < 0 || index >= this.current_device.controls.length) {
                return;
            }
            this.apply_current_editor();
            ControlInfo control = this.current_device.controls[index];
            this.current_control = control;
            ControlMapping? mapping = this.profiles.mapping_for(this.current_device.device_id, control.cid);
            if (this.action_editor != null) {
                this.action_editor.set_action(mapping != null ? mapping.action : null);
            }
            if (this.gesture_editor != null) {
                this.gesture_editor.visible = control.cid == 0x00C3;
                this.gesture_editor.set_gestures(mapping != null ? mapping.gestures : null);
            }
        }

        private void apply_current_editor()
        {
            if (this.current_device == null || this.current_control == null
                || this.action_editor == null) {
                return;
            }
            string device_id = this.current_device.device_id;
            uint16 cid = this.current_control.cid;
            RemapAction action = this.action_editor.get_action();
            GestureActions? gestures = null;
            if (this.gesture_editor != null && this.gesture_editor.visible) {
                gestures = this.gesture_editor.get_gestures();
            }
            if (action.kind == RemapActionKind.NONE && gestures == null) {
                this.profiles.remove_mapping(device_id, cid);
            } else {
                var mapping = new ControlMapping(device_id, cid, action);
                mapping.gestures = gestures;
                this.profiles.set_mapping(mapping);
            }
        }

        private void apply_settings_widgets()
        {
            if (this.current_device == null) {
                return;
            }
            bool any = this.backlight_switch != null || this.fn_switch != null
                || this.disable_checks.length > 0 || this.os_dropdown != null;
            if (!any) {
                return;
            }
            DeviceSettings settings = this.profiles.settings_for(this.current_device.device_id);
            if (this.backlight_switch != null) {
                settings.has_backlight_enabled = true;
                settings.backlight_enabled = this.backlight_switch.active;
                uint sel = this.backlight_mode_dropdown.selected;
                settings.backlight_mode = sel == 1 ? 1 : (sel == 2 ? 3 : 0);
            }
            if (this.backlight_level_spin != null) {
                settings.backlight_level = (int) this.backlight_level_spin.value;
            }
            if (this.fn_switch != null) {
                settings.fn_swap = this.fn_switch.active ? 1 : 0;
            }
            if (this.disable_checks.length > 0) {
                int mask = 0;
                for (int i = 0; i < this.disable_checks.length; i++) {
                    if (this.disable_checks[i].active) {
                        mask |= (int) this.disable_bits[i];
                    }
                }
                settings.disable_mask = mask;
            }
            if (this.os_dropdown != null && this.os_list.length > 0) {
                uint sel = this.os_dropdown.selected;
                if (sel < this.os_list.length) {
                    settings.os = this.os_list[sel].os_name();
                }
            }
        }

        private void on_save()
        {
            this.apply_current_editor();
            this.apply_settings_widgets();
            try {
                this.profiles.save();
                this.show_device(this.current_device);
                this.toast_overlay.add_toast(new Adw.Toast(
                    "Perfil guardado. Reinicia el daemon para aplicarlo."));
            } catch (Error e) {
                this.toast_overlay.add_toast(new Adw.Toast("Error al guardar: %s".printf(e.message)));
            }
        }

        private void clear_listbox(Gtk.ListBox listbox)
        {
            Gtk.Widget? child = listbox.get_first_child();
            while (child != null) {
                Gtk.Widget? next = child.get_next_sibling();
                listbox.remove(child);
                child = next;
            }
        }

        private void clear_box(Gtk.Box box)
        {
            Gtk.Widget? child = box.get_first_child();
            while (child != null) {
                Gtk.Widget? next = child.get_next_sibling();
                box.remove(child);
                child = next;
            }
        }
    }
}
