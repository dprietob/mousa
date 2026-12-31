namespace Mousa.Remapping
{

    // Editor de una acción de remapeo: tipo + parámetros según el tipo.
    // La captura de teclas escucha el teclado físico (keysym -> código evdev).
    public class ActionEditor : Gtk.Box
    {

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

        private const string[] TYPE_NAMES = {
            "Ninguna", "Tecla", "Combinación", "Botón de ratón", "Scroll", "Macro", "Comando"
        };

        private const uint16[] MOUSE_BUTTONS = {
            (uint16) Linux.Input.BTN_LEFT, (uint16) Linux.Input.BTN_RIGHT,
            (uint16) Linux.Input.BTN_MIDDLE, (uint16) Linux.Input.BTN_SIDE,
            (uint16) Linux.Input.BTN_EXTRA
        };

        public ActionEditor()
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 8);
            this.focusable = true;

            this.type_dropdown = new Gtk.DropDown.from_strings(TYPE_NAMES);
            this.type_dropdown.selected = 0;
            this.type_dropdown.notify["selected"].connect(this.on_type_changed);
            this.append(this.type_dropdown);

            this.stack = new Gtk.Stack();
            this.stack.transition_type = Gtk.StackTransitionType.NONE;
            this.append(this.stack);

            // Ninguna
            var none_label = new Gtk.Label("El control no hará nada al pulsarlo.");
            none_label.halign = Gtk.Align.START;
            this.stack.add_titled(none_label, "none", "Ninguna");

            // Tecla
            var key_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.key_capture_btn = new Gtk.Button.with_label("Pulsa una tecla…");
            this.key_capture_btn.clicked.connect(() => this.start_capture(CAPTURE_KEY));
            this.key_label = new Gtk.Label("Sin capturar");
            this.key_label.halign = Gtk.Align.START;
            key_box.append(this.key_capture_btn);
            key_box.append(this.key_label);
            this.stack.add_titled(key_box, "key", "Tecla");

            // Combinación
            var combo_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.combo_capture_btn = new Gtk.Button.with_label("Pulsa la combinación…");
            this.combo_capture_btn.clicked.connect(() => this.start_capture(CAPTURE_COMBO));
            this.combo_label = new Gtk.Label("Sin capturar");
            this.combo_label.halign = Gtk.Align.START;
            var combo_clear = new Gtk.Button.with_label("Borrar");
            combo_clear.clicked.connect(() => {
                this.captured_codes = {};
                this.update_labels();
            });
            combo_box.append(this.combo_capture_btn);
            combo_box.append(this.combo_label);
            combo_box.append(combo_clear);
            this.stack.add_titled(combo_box, "combo", "Combinación");

            // Botón de ratón
            this.mouse_dropdown = new Gtk.DropDown.from_strings({
                "Izquierdo", "Derecho", "Central", "Lateral (atrás)", "Extra (adelante)"
            });
            this.mouse_dropdown.selected = 3;
            this.stack.add_titled(this.mouse_dropdown, "mouse", "Botón de ratón");

            // Scroll
            this.scroll_dropdown = new Gtk.DropDown.from_strings({ "Hacia arriba", "Hacia abajo" });
            this.scroll_dropdown.selected = 0;
            this.stack.add_titled(this.scroll_dropdown, "scroll", "Scroll");

            // Macro
            var macro_box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            this.macro_capture_btn = new Gtk.Button.with_label("Capturar pulsaciones…");
            this.macro_capture_btn.clicked.connect(this.on_macro_capture_clicked);
            this.macro_label = new Gtk.Label("Sin pasos");
            this.macro_label.halign = Gtk.Align.START;
            var macro_clear = new Gtk.Button.with_label("Borrar");
            macro_clear.clicked.connect(() => {
                this.captured_codes = {};
                this.update_labels();
            });
            macro_box.append(this.macro_capture_btn);
            macro_box.append(this.macro_label);
            macro_box.append(macro_clear);
            this.stack.add_titled(macro_box, "macro", "Macro");

            // Comando
            this.command_entry = new Gtk.Entry();
            this.command_entry.placeholder_text = "Comando a ejecutar, p. ej. xdg-open .";
            this.stack.add_titled(this.command_entry, "command", "Comando");

            var key_controller = new Gtk.EventControllerKey();
            key_controller.set_propagation_phase(Gtk.PropagationPhase.CAPTURE);
            key_controller.key_pressed.connect(this.on_key_pressed);
            key_controller.key_released.connect(this.on_key_released);
            this.add_controller(key_controller);

            this.on_type_changed();
        }

        private void on_type_changed()
        {
            string[] pages = { "none", "key", "combo", "mouse", "scroll", "macro", "command" };
            uint sel = this.type_dropdown.selected;
            if (sel < pages.length) {
                this.stack.visible_child_name = pages[sel];
            }
        }

        public RemapAction get_action()
        {
            var action = new RemapAction();
            switch (this.type_dropdown.selected) {
            case 1:
                action.kind = RemapActionKind.KEY;
                action.key_code = this.captured_codes.length > 0 ? this.captured_codes[0] : 0;
                break;
            case 2:
                action.kind = RemapActionKind.COMBO;
                action.combo_codes = this.captured_codes;
                break;
            case 3:
                action.kind = RemapActionKind.MOUSE_BUTTON;
                uint sel = this.mouse_dropdown.selected;
                action.mouse_button = sel < MOUSE_BUTTONS.length ? MOUSE_BUTTONS[sel] : (uint16) Linux.Input.BTN_SIDE;
                break;
            case 4:
                action.kind = RemapActionKind.SCROLL;
                action.scroll_delta = this.scroll_dropdown.selected == 0 ? 1 : -1;
                break;
            case 5:
                action.kind = RemapActionKind.MACRO;
                action.macro_codes = this.captured_codes;
                break;
            case 6:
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
            this.captured_codes = {};
            int type_index = 0;
            if (action != null) {
                switch (action.kind) {
                case RemapActionKind.KEY:
                    type_index = 1;
                    this.captured_codes = { action.key_code };
                    break;
                case RemapActionKind.COMBO:
                    type_index = 2;
                    this.captured_codes = action.combo_codes;
                    break;
                case RemapActionKind.MOUSE_BUTTON:
                    type_index = 3;
                    for (uint i = 0; i < MOUSE_BUTTONS.length; i++) {
                        if (MOUSE_BUTTONS[i] == action.mouse_button) {
                            this.mouse_dropdown.selected = i;
                        }
                    }
                    break;
                case RemapActionKind.SCROLL:
                    type_index = 4;
                    this.scroll_dropdown.selected = action.scroll_delta >= 0 ? 0 : 1;
                    break;
                case RemapActionKind.MACRO:
                    type_index = 5;
                    this.captured_codes = action.macro_codes;
                    break;
                case RemapActionKind.COMMAND:
                    type_index = 6;
                    this.command_entry.text = action.command;
                    break;
                default:
                    break;
                }
            }
            this.type_dropdown.selected = type_index;
            this.on_type_changed();
            this.update_labels();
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
                this.capturing = CAPTURE_NONE;
                this.update_labels();
            } else {
                this.start_capture(CAPTURE_MACRO);
            }
        }

        private void finish_capture()
        {
            this.capturing = CAPTURE_NONE;
            this.update_labels();
        }

        private bool on_key_pressed(uint keyval, uint keycode, Gdk.ModifierType state)
        {
            if (this.capturing == CAPTURE_NONE) {
                return false;
            }
            int code = code_for_keyval(keyval);
            if (code < 0) {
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
            int code = code_for_keyval(keyval);
            if (code < 0) {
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
                if (!contains_code(this.captured_codes, (uint16) code)
                    || this.pressed_sequence.length > 0) {
                    this.captured_codes += (uint16) code;
                }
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
            string key_text = this.capturing == CAPTURE_KEY ? "Pulsa una tecla…" : "Pulsa una tecla…";
            this.key_capture_btn.label = key_text;
            this.key_label.label = this.captured_codes.length > 0
                ? KeyCodeNames.name_for_code(this.captured_codes[0]) : "Sin capturar";

            this.combo_capture_btn.label = this.capturing == CAPTURE_COMBO
                ? "Suelta las teclas para terminar…" : "Pulsa la combinación…";
            this.combo_label.label = this.codes_text(this.captured_codes, "+");

            this.macro_capture_btn.label = this.capturing == CAPTURE_MACRO
                ? "Detener captura" : "Capturar pulsaciones…";
            this.macro_label.label = this.codes_text(this.captured_codes, ", ");
        }

        private string codes_text(uint16[] codes, string separator)
        {
            if (codes.length == 0) {
                return "Sin capturar";
            }
            string text = "";
            bool first = true;
            foreach (uint16 code in codes) {
                if (!first) {
                    text += separator;
                }
                text += KeyCodeNames.name_for_code(code);
                first = false;
            }
            return text;
        }

        // keysym de GDK -> código evdev, vía nombre canónico de KeyCodeNames.
        private static int code_for_keyval(uint keyval)
        {
            string? name = Gdk.keyval_name((uint32) keyval);
            if (name == null) {
                return -1;
            }
            switch (name) {
            case "Control_L": return KeyCodeNames.code_for_name("LEFTCTRL");
            case "Control_R": return KeyCodeNames.code_for_name("RIGHTCTRL");
            case "Shift_L": return KeyCodeNames.code_for_name("LEFTSHIFT");
            case "Shift_R": return KeyCodeNames.code_for_name("RIGHTSHIFT");
            case "Alt_L": return KeyCodeNames.code_for_name("LEFTALT");
            case "Alt_R": return KeyCodeNames.code_for_name("RIGHTALT");
            case "Super_L": return KeyCodeNames.code_for_name("LEFTMETA");
            case "Super_R": return KeyCodeNames.code_for_name("RIGHTMETA");
            case "Caps_Lock": return KeyCodeNames.code_for_name("CAPSLOCK");
            case "Escape": return KeyCodeNames.code_for_name("ESC");
            case "Return": return KeyCodeNames.code_for_name("ENTER");
            case "BackSpace": return KeyCodeNames.code_for_name("BACKSPACE");
            case "Tab": return KeyCodeNames.code_for_name("TAB");
            case "space": return KeyCodeNames.code_for_name("SPACE");
            case "Delete": return KeyCodeNames.code_for_name("DELETE");
            case "Insert": return KeyCodeNames.code_for_name("INSERT");
            case "Home": return KeyCodeNames.code_for_name("HOME");
            case "End": return KeyCodeNames.code_for_name("END");
            case "Page_Up": return KeyCodeNames.code_for_name("PAGEUP");
            case "Page_Down": return KeyCodeNames.code_for_name("PAGEDOWN");
            case "Up": return KeyCodeNames.code_for_name("UP");
            case "Down": return KeyCodeNames.code_for_name("DOWN");
            case "Left": return KeyCodeNames.code_for_name("LEFT");
            case "Right": return KeyCodeNames.code_for_name("RIGHT");
            case "minus": return KeyCodeNames.code_for_name("MINUS");
            case "equal": return KeyCodeNames.code_for_name("EQUAL");
            case "comma": return KeyCodeNames.code_for_name("COMMA");
            case "period": return KeyCodeNames.code_for_name("DOT");
            case "slash": return KeyCodeNames.code_for_name("SLASH");
            case "semicolon": return KeyCodeNames.code_for_name("SEMICOLON");
            case "apostrophe": return KeyCodeNames.code_for_name("APOSTROPHE");
            case "bracketleft": return KeyCodeNames.code_for_name("LEFTBRACE");
            case "bracketright": return KeyCodeNames.code_for_name("RIGHTBRACE");
            case "backslash": return KeyCodeNames.code_for_name("BACKSLASH");
            case "grave": return KeyCodeNames.code_for_name("GRAVE");
            case "XF86AudioRaiseVolume": return KeyCodeNames.code_for_name("VOLUMEUP");
            case "XF86AudioLowerVolume": return KeyCodeNames.code_for_name("VOLUMEDOWN");
            case "XF86AudioMute": return KeyCodeNames.code_for_name("MUTE");
            case "XF86AudioPlay": case "XF86AudioPause": return KeyCodeNames.code_for_name("PLAYPAUSE");
            case "XF86AudioStop": return KeyCodeNames.code_for_name("STOP");
            case "XF86AudioNext": return KeyCodeNames.code_for_name("NEXTSONG");
            case "XF86AudioPrev": return KeyCodeNames.code_for_name("PREVIOUSSONG");
            case "XF86Eject": return KeyCodeNames.code_for_name("EJECTCD");
            default:
                return KeyCodeNames.code_for_name(name.ascii_up());
            }
        }
    }
}
