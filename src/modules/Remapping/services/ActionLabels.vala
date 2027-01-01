namespace Mousa.Remapping
{

    // Textos legibles de acciones y teclas para la GUI.
    public class ActionLabels : Object
    {

        // Descripción corta: el nombre de la acción rápida si coincide con
        // alguna; si no, sus parámetros. null = comportamiento de fábrica.
        public static string describe(RemapAction? action)
        {
            if (action == null) {
                return _("Default");
            }
            foreach (ActionPreset preset in ActionPreset.all()) {
                if (preset.action.equals(action)) {
                    return preset.label;
                }
            }
            switch (action.kind) {
            case RemapActionKind.KEY:
                return key_label(action.key_code);
            case RemapActionKind.COMBO:
                return join(action.combo_codes, "+");
            case RemapActionKind.MOUSE_BUTTON:
                return mouse_label(action.mouse_button);
            case RemapActionKind.SCROLL:
                return action.scroll_delta >= 0 ? _("Scroll up") : _("Scroll down");
            case RemapActionKind.MACRO:
                return _("Macro: %s").printf(join(action.macro_codes, ", "));
            case RemapActionKind.COMMAND:
                return _("Command: %s").printf(action.command);
            default:
                return _("Disabled");
            }
        }

        // Resumen de una asignación completa para las etiquetas del dibujo.
        public static string describe_mapping(ControlMapping? mapping)
        {
            if (mapping == null) {
                return describe(null);
            }
            GestureActions? gestures = mapping.gestures;
            if (mapping.cid != Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL) {
                return gestures != null
                    ? _("%s + gestures").printf(describe(mapping.action)) : describe(mapping.action);
            }
            if (gestures == null) {
                return describe(null);
            }
            foreach (RotationPreset preset in RotationPreset.all()) {
                if (preset.matches(gestures)) {
                    return preset.label;
                }
            }
            return "%s / %s".printf(describe(gestures.up), describe(gestures.down));
        }

        private static string mouse_label(int button)
        {
            switch (button) {
            case Linux.Input.BTN_LEFT: return _("Left click");
            case Linux.Input.BTN_RIGHT: return _("Right click");
            case Linux.Input.BTN_MIDDLE: return _("Middle click");
            default: return _("Button %d").printf(button);
            }
        }

        private static string join(uint16[] codes, string separator)
        {
            string[] labels = {};
            foreach (uint16 code in codes) {
                labels += key_label(code);
            }
            return string.joinv(separator, labels);
        }

        public static string key_label(int code)
        {
            switch (code) {
            case Linux.Input.KEY_LEFTCTRL: return "Ctrl";
            case Linux.Input.KEY_RIGHTCTRL: return _("Right Ctrl");
            case Linux.Input.KEY_LEFTSHIFT: return _("Shift");
            case Linux.Input.KEY_RIGHTSHIFT: return _("Right Shift");
            case Linux.Input.KEY_LEFTALT: return "Alt";
            case Linux.Input.KEY_RIGHTALT: return "AltGr";
            case Linux.Input.KEY_LEFTMETA: return "Super";
            case Linux.Input.KEY_RIGHTMETA: return _("Right Super");
            case Linux.Input.KEY_ESC: return "Esc";
            case Linux.Input.KEY_ENTER: return _("Enter");
            case Linux.Input.KEY_SPACE: return _("Space");
            case Linux.Input.KEY_BACKSPACE: return _("Backspace");
            case Linux.Input.KEY_DELETE: return C_("key", "Delete");
            case Linux.Input.KEY_TAB: return "Tab";
            case Linux.Input.KEY_HOME: return _("Home");
            case Linux.Input.KEY_END: return _("End");
            case Linux.Input.KEY_CAPSLOCK: return _("Caps Lock");
            case Linux.Input.KEY_VOLUMEUP: return _("Volume up");
            case Linux.Input.KEY_VOLUMEDOWN: return _("Volume down");
            case Linux.Input.KEY_MUTE: return _("Mute");
            case Linux.Input.KEY_PLAYPAUSE: return _("Play/Pause");
            case Linux.Input.KEY_NEXTSONG: return _("Next track");
            case Linux.Input.KEY_PREVIOUSSONG: return _("Previous track");
            case Linux.Input.KEY_PAGEUP: return _("Page Up");
            case Linux.Input.KEY_PAGEDOWN: return _("Page Down");
            case Linux.Input.KEY_KPPLUS: return "+ (num.)";
            case Linux.Input.KEY_KPMINUS: return "- (num.)";
            case Linux.Input.KEY_UP: return _("Up");
            case Linux.Input.KEY_DOWN: return _("Down");
            case Linux.Input.KEY_LEFT: return _("Left");
            case Linux.Input.KEY_RIGHT: return _("Right");
            }
            string name = KeyCodeNames.name_for_code(code);
            if (name.has_prefix("KEY_")) {
                return name.substring(4);
            }
            return _("%s key").printf(name);
        }
    }
}
