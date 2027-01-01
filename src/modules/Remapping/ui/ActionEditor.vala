namespace Mousa.Remapping
{

    // Editor de una acción de remapeo: tipo + parámetros según el tipo.
    // Sin acción (null) significa que el control conserva su comportamiento.
    public class ActionEditor : Gtk.Box
    {

        // El usuario ha cambiado algo; no se emite desde set_action().
        public signal void changed();

        private bool loading = false;
        private Gtk.DropDown type_dropdown;
        private Gtk.Stack stack;
        private Gtk.Button key_capture_btn;
        private Gtk.Label key_label;
        private Gtk.Button combo_capture_btn;
        private Gtk.Label combo_label;
        private Gtk.Button macro_capture_btn;
        private Gtk.Label macro_label;
        private Gtk.DropDown mouse_dropdown;
        private Gtk.DropDown scroll_dropdown;
        private Gtk.Entry command_entry;

        private const int CAPTURE_NONE = 0;
        private const int CAPTURE_KEY = 1;
        private const int CAPTURE_COMBO = 2;
        private const int CAPTURE_MACRO = 3;

        private int capturing = CAPTURE_NONE;
        private uint16[] captured_codes = {};
        private uint16[] down_codes = {};
        private uint16[] pressed_sequence = {};

        private static string[] action_names()
        {
            return {
            _("Disabled"), _("Key"), _("Shortcut"), _("Mouse button"), _("Scroll"), _("Macro"), _("Command")
        };
        }

        private const uint16[] MOUSE_BUTTONS = {
            (uint16) Linux.Input.BTN_LEFT, (uint16) Linux.Input.BTN_RIGHT,
            (uint16) Linux.Input.BTN_MIDDLE, (uint16) Linux.Input.BTN_SIDE,
            (uint16) Linux.Input.BTN_EXTRA
        };

        // default_label y default_hint describen qué pasa sin acción asignada.
        public ActionEditor(string default_label, string default_hint)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 8);
            this.focusable = true;

            string[] type_names = { default_label };
            foreach (string name in action_names()) {
                type_names += name;
            }
            this.type_dropdown = new Gtk.DropDown.from_strings(type_names);
            this.type_dropdown.selected = 0;
            this.type_dropdown.notify["selected"].connect(this.on_type_changed);
            this.append(this.type_dropdown);

            this.stack = new Gtk.Stack();
            this.stack.vhomogeneous = false;
            this.stack.transition_type = Gtk.StackTransitionType.NONE;
            this.append(this.stack);

            var default_page = new Gtk.Label(default_hint);
            default_page.xalign = 0;
            default_page.wrap = true;
            default_page.add_css_class("dim-label");
            default_page.add_css_class("caption");
            this.stack.add_named(default_page, "default");

            // Desactivado
            var none_label = new Gtk.Label(_("The control will do nothing when pressed."));
            none_label.halign = Gtk.Align.START;
            none_label.add_css_class("dim-label");
            none_label.add_css_class("caption");
            this.stack.add_named(none_label, "none");

            // Tecla
            var key_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.key_capture_btn = new Gtk.Button.with_label(_("Capture key"));
            this.key_capture_btn.clicked.connect(() => this.start_capture(CAPTURE_KEY));
            this.key_label = new Gtk.Label(_("Not captured"));
            this.key_label.halign = Gtk.Align.START;
            key_box.append(this.key_capture_btn);
            key_box.append(this.key_label);
            this.stack.add_named(key_box, "key");

            // Combinación
            var combo_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.combo_capture_btn = new Gtk.Button.with_label(_("Capture shortcut"));
            this.combo_capture_btn.clicked.connect(() => this.start_capture(CAPTURE_COMBO));
            this.combo_label = new Gtk.Label(_("Not captured"));
            this.combo_label.halign = Gtk.Align.START;
            var combo_clear = new Gtk.Button.with_label(_("Clear"));
            combo_clear.clicked.connect(() => {
                this.captured_codes = {};
                this.update_labels();
                this.emit_changed();
            });
            combo_box.append(this.combo_capture_btn);
            combo_box.append(this.combo_label);
            combo_box.append(combo_clear);
            this.stack.add_named(combo_box, "combo");

            // Botón de ratón
            this.mouse_dropdown = new Gtk.DropDown.from_strings({
                _("Left click"), _("Right click"), _("Middle click"), _("Side (back)"), _("Extra (forward)")
            });
            this.mouse_dropdown.selected = 3;
            this.mouse_dropdown.notify["selected"].connect(this.emit_changed);
            this.stack.add_named(this.mouse_dropdown, "mouse");

            // Scroll
            this.scroll_dropdown = new Gtk.DropDown.from_strings({ _("Scroll up"), _("Scroll down") });
            this.scroll_dropdown.selected = 0;
            this.scroll_dropdown.notify["selected"].connect(this.emit_changed);
            this.stack.add_named(this.scroll_dropdown, "scroll");

            // Macro
            var macro_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.macro_capture_btn = new Gtk.Button.with_label(_("Capture keystrokes…"));
            this.macro_capture_btn.clicked.connect(this.on_macro_capture_clicked);
            this.macro_label = new Gtk.Label(_("No steps"));
            this.macro_label.halign = Gtk.Align.START;
            var macro_clear = new Gtk.Button.with_label(_("Clear"));
            macro_clear.clicked.connect(() => {
                this.captured_codes = {};
                this.update_labels();
                this.emit_changed();
            });
            macro_box.append(this.macro_capture_btn);
            macro_box.append(this.macro_label);
            macro_box.append(macro_clear);
            this.stack.add_named(macro_box, "macro");

            // Comando
            this.command_entry = new Gtk.Entry();
            this.command_entry.placeholder_text = _("Command to run, e.g. xdg-open .");
            this.command_entry.changed.connect(this.emit_changed);
            this.stack.add_named(this.command_entry, "command");

            var key_controller = new Gtk.EventControllerKey();
            key_controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE);
            key_controller.key_pressed.connect(this.on_key_pressed);
            key_controller.key_released.connect(this.on_key_released);
            this.add_controller(key_controller);

            this.on_type_changed();
        }

        private void on_type_changed()
        {
            string[] pages = { "default", "none", "key", "combo", "mouse", "scroll", "macro", "command" };
            uint sel = this.type_dropdown.selected;
            if (sel < pages.length) {
                this.stack.visible_child_name = pages[sel];
            }
            // Una captura a medias no sobrevive al cambio de tipo.
            this.capturing = CAPTURE_NONE;
            this.update_labels();
            this.emit_changed();
        }

        private void emit_changed()
        {
            if (!this.loading) {
                this.changed();
            }
        }

        // false mientras falte algo por rellenar (tecla, comando...).
        public bool is_complete()
        {
            switch (this.type_dropdown.selected) {
            case 2:
            case 3:
            case 6:
                return this.captured_codes.length > 0;
            case 7:
                return this.command_entry.text.strip() != "";
            default:
                return true;
            }
        }

        public RemapAction? get_action()
        {
            if (this.type_dropdown.selected == 0 || !this.is_complete()) {
                return null;
            }
            var action = new RemapAction();
            switch (this.type_dropdown.selected) {
            case 2:
                action.kind = RemapActionKind.KEY;
                action.key_code = this.captured_codes.length > 0 ? this.captured_codes[0] : 0;
                break;
            case 3:
                action.kind = RemapActionKind.COMBO;
                action.combo_codes = this.captured_codes;
                break;
            case 4:
                action.kind = RemapActionKind.MOUSE_BUTTON;
                uint sel = this.mouse_dropdown.selected;
                action.mouse_button = sel < MOUSE_BUTTONS.length ? MOUSE_BUTTONS[sel] : (uint16) Linux.Input.BTN_SIDE;
                break;
            case 5:
                action.kind = RemapActionKind.SCROLL;
                action.scroll_delta = this.scroll_dropdown.selected == 0 ? 1 : -1;
                break;
            case 6:
                action.kind = RemapActionKind.MACRO;
                action.macro_codes = this.captured_codes;
                break;
            case 7:
                action.kind = RemapActionKind.COMMAND;
                action.command = this.command_entry.text.strip();
                break;
            default:
                action.kind = RemapActionKind.NONE;
                break;
            }
            return action;
        }

        public void set_action(RemapAction? action)
        {
            this.loading = true;
            this.captured_codes = {};
            int type_index = 0;
            if (action != null) {
                switch (action.kind) {
                case RemapActionKind.KEY:
                    type_index = 2;
                    this.captured_codes = { action.key_code };
                    break;
                case RemapActionKind.COMBO:
                    type_index = 3;
                    this.captured_codes = action.combo_codes;
                    break;
                case RemapActionKind.MOUSE_BUTTON:
                    type_index = 4;
                    for (uint i = 0; i < MOUSE_BUTTONS.length; i++) {
                        if (MOUSE_BUTTONS[i] == action.mouse_button) {
                            this.mouse_dropdown.selected = i;
                        }
                    }
                    break;
                case RemapActionKind.SCROLL:
                    type_index = 5;
                    this.scroll_dropdown.selected = action.scroll_delta >= 0 ? 0 : 1;
                    break;
                case RemapActionKind.MACRO:
                    type_index = 6;
                    this.captured_codes = action.macro_codes;
                    break;
                case RemapActionKind.COMMAND:
                    type_index = 7;
                    this.command_entry.text = action.command;
                    break;
                default:
                    type_index = 1;
                    break;
                }
            }
            this.type_dropdown.selected = type_index;
            this.on_type_changed();
            this.loading = false;
        }

        private void start_capture(int kind)
        {
            this.capturing = kind;
            this.down_codes = {};
            this.pressed_sequence = {};
            if (kind != CAPTURE_MACRO) {
                this.captured_codes = {};
            }
            this.grab_focus();
            this.update_labels();
        }

        private void on_macro_capture_clicked()
        {
            if (this.capturing == CAPTURE_MACRO) {
                this.finish_capture();
            } else {
                this.start_capture(CAPTURE_MACRO);
            }
        }

        private void finish_capture()
        {
            this.capturing = CAPTURE_NONE;
            this.update_labels();
            this.emit_changed();
        }

        // Tanto Wayland como X11 dan el código evdev desplazado 8 posiciones.
        // Usar la tecla física evita depender del idioma del teclado.
        private static int evdev_code(uint keycode)
        {
            return (int) keycode - 8;
        }

        private bool on_key_pressed(uint keyval, uint keycode, Gdk.ModifierType state)
        {
            if (this.capturing == CAPTURE_NONE) {
                return false;
            }
            int code = evdev_code(keycode);
            if (code <= 0) {
                return true;
            }
            if (!contains_code(this.down_codes, (uint16) code)) {
                this.down_codes += (uint16) code;
            }
            if (!contains_code(this.pressed_sequence, (uint16) code)) {
                this.pressed_sequence += (uint16) code;
            }
            return true;
        }

        private void on_key_released(uint keyval, uint keycode, Gdk.ModifierType state)
        {
            if (this.capturing == CAPTURE_NONE) {
                return;
            }
            int code = evdev_code(keycode);
            if (code <= 0) {
                return;
            }
            uint16[] remaining = {};
            foreach (uint16 c in this.down_codes) {
                if (c != (uint16) code) {
                    remaining += c;
                }
            }
            this.down_codes = remaining;

            if (this.capturing == CAPTURE_MACRO) {
                this.captured_codes += (uint16) code;
                this.pressed_sequence = {};
                this.update_labels();
                return;
            }
            if (this.down_codes.length == 0 && this.pressed_sequence.length > 0) {
                this.captured_codes = this.pressed_sequence;
                this.finish_capture();
            }
        }

        private static bool contains_code(uint16[] codes, uint16 code)
        {
            foreach (uint16 c in codes) {
                if (c == code) {
                    return true;
                }
            }
            return false;
        }

        private void update_labels()
        {
            this.key_capture_btn.label = this.capturing == CAPTURE_KEY
                ? _("Waiting for a key…") : _("Capture key");
            this.key_label.label = this.captured_codes.length > 0
                ? ActionLabels.key_label(this.captured_codes[0]) : _("Not captured");

            this.combo_capture_btn.label = this.capturing == CAPTURE_COMBO
                ? _("Release the keys to finish…") : _("Capture shortcut");
            this.combo_label.label = this.codes_text(this.captured_codes, "+");

            this.macro_capture_btn.label = this.capturing == CAPTURE_MACRO
                ? _("Stop capturing") : _("Capture keystrokes…");
            this.macro_label.label = this.codes_text(this.captured_codes, ", ");
        }

        private string codes_text(uint16[] codes, string separator)
        {
            if (codes.length == 0) {
                return _("Not captured");
            }
            string text = "";
            bool first = true;
            foreach (uint16 code in codes) {
                if (!first) {
                    text += separator;
                }
                text += ActionLabels.key_label(code);
                first = false;
            }
            return text;
        }
    }
}
