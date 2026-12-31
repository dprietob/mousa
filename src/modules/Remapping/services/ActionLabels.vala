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
                return "Predeterminado";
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
                return action.scroll_delta >= 0 ? "Scroll arriba" : "Scroll abajo";
            case RemapActionKind.MACRO:
                return "Macro: " + join(action.macro_codes, ", ");
            case RemapActionKind.COMMAND:
                return "Comando: " + action.command;
            default:
                return "Desactivado";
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
                return describe(mapping.action) + (gestures != null ? " + gestos" : "");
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
            case Linux.Input.BTN_LEFT: return "Clic izquierdo";
            case Linux.Input.BTN_RIGHT: return "Clic derecho";
            case Linux.Input.BTN_MIDDLE: return "Clic central";
            default: return "Botón %d".printf(button);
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
            case Linux.Input.KEY_RIGHTCTRL: return "Ctrl der.";
            case Linux.Input.KEY_LEFTSHIFT: return "Mayús";
            case Linux.Input.KEY_RIGHTSHIFT: return "Mayús der.";
            case Linux.Input.KEY_LEFTALT: return "Alt";
            case Linux.Input.KEY_RIGHTALT: return "AltGr";
            case Linux.Input.KEY_LEFTMETA: return "Super";
            case Linux.Input.KEY_RIGHTMETA: return "Super der.";
            case Linux.Input.KEY_ESC: return "Esc";
            case Linux.Input.KEY_ENTER: return "Intro";
            case Linux.Input.KEY_SPACE: return "Espacio";
            case Linux.Input.KEY_BACKSPACE: return "Retroceso";
            case Linux.Input.KEY_DELETE: return "Supr";
            case Linux.Input.KEY_TAB: return "Tab";
            case Linux.Input.KEY_HOME: return "Inicio";
            case Linux.Input.KEY_END: return "Fin";
            case Linux.Input.KEY_CAPSLOCK: return "Bloq Mayús";
            case Linux.Input.KEY_VOLUMEUP: return "Subir volumen";
            case Linux.Input.KEY_VOLUMEDOWN: return "Bajar volumen";
            case Linux.Input.KEY_MUTE: return "Silencio";
            case Linux.Input.KEY_PLAYPAUSE: return "Reproducir/Pausar";
            case Linux.Input.KEY_NEXTSONG: return "Pista siguiente";
            case Linux.Input.KEY_PREVIOUSSONG: return "Pista anterior";
            case Linux.Input.KEY_PAGEUP: return "RePág";
            case Linux.Input.KEY_PAGEDOWN: return "AvPág";
            case Linux.Input.KEY_KPPLUS: return "+ (num.)";
            case Linux.Input.KEY_KPMINUS: return "- (num.)";
            case Linux.Input.KEY_UP: return "Arriba";
            case Linux.Input.KEY_DOWN: return "Abajo";
            case Linux.Input.KEY_LEFT: return "Izquierda";
            case Linux.Input.KEY_RIGHT: return "Derecha";
            }
            string name = KeyCodeNames.name_for_code(code);
            if (name.has_prefix("KEY_")) {
                return name.substring(4);
            }
            return "Tecla %s".printf(name);
        }
    }
}
