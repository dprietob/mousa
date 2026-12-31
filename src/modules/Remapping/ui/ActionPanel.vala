using Mousa.Devices;
using Mousa.Hidpp;

namespace Mousa.Remapping
{

    // Panel para asignar la acción del control seleccionado. Un selector
    // alterna entre elegir una acción rápida o definir una a medida: son dos
    // formas de editar la misma asignación. El botón de gesto añade además
    // una acción por dirección, y la rueda horizontal, que no se pulsa, tiene
    // una por sentido de giro.
    public class ActionPanel : Gtk.Box
    {

        private const string PAGE_PRESETS = "presets";
        private const string PAGE_CUSTOM = "custom";
        private const string DEFAULT_LABEL = "Predeterminado del dispositivo";

        // El usuario ha cambiado la asignación (null = de fábrica).
        public signal void mapping_changed(uint16 cid, ControlMapping? mapping);

        // La ventana le quita el scroll propio cuando va debajo de la imagen.
        public Gtk.ScrolledWindow scroller { get; private set; }

        private string device_id;
        private ControlInfo? control = null;
        private Gtk.Label title;
        private Gtk.Label hint;
        private Adw.ToggleGroup mode;
        private PresetList presets;
        private PresetList rotation_presets;
        private ActionEditor action_editor;
        private GestureEditor rotation_editor;
        private Gtk.Box gesture_section;
        private GestureEditor gesture_editor;

        public ActionPanel(string device_id)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
            this.device_id = device_id;
            this.valign = Gtk.Align.START;
            this.width_request = 350;
            this.overflow = Gtk.Overflow.HIDDEN;
            this.add_css_class("card");

            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            box.margin_start = box.margin_end = 18;
            box.margin_top = box.margin_bottom = 18;
            this.scroller = new Gtk.ScrolledWindow();
            this.scroller.hscrollbar_policy = Gtk.PolicyType.NEVER;
            this.scroller.propagate_natural_height = true;
            this.scroller.min_content_height = 320;
            this.scroller.child = box;
            this.append(this.scroller);

            this.title = new Gtk.Label("Selecciona un control");
            this.title.xalign = 0;
            this.title.wrap = true;
            this.title.add_css_class("title-2");
            box.append(this.title);
            this.hint = new Gtk.Label("Pulsa en la imagen el botón que quieras configurar.");
            this.hint.xalign = 0;
            this.hint.wrap = true;
            this.hint.add_css_class("caption");
            box.append(this.hint);

            this.mode = new Adw.ToggleGroup();
            this.mode.homogeneous = true;
            this.mode.add(make_toggle(PAGE_PRESETS, "Acciones rápidas"));
            this.mode.add(make_toggle(PAGE_CUSTOM, "Personalizada"));
            this.mode.notify["active-name"].connect(this.update_visibility);
            box.append(this.mode);

            this.build_button_editors(box);
            this.build_rotation_editors(box);
            this.build_gestures(box);
            this.update_visibility();
        }

        private static Adw.Toggle make_toggle(string name, string label)
        {
            var toggle = new Adw.Toggle();
            toggle.name = name;
            toggle.label = label;
            return toggle;
        }

        private void build_button_editors(Gtk.Box box)
        {
            string[] labels = { DEFAULT_LABEL };
            foreach (ActionPreset preset in ActionPreset.all()) {
                labels += preset.label;
            }
            this.presets = new PresetList(labels);
            this.presets.preset_activated.connect((index) => {
                this.action_editor.set_action(index == 0 ? null : ActionPreset.all()[index - 1].action);
                this.emit_mapping();
            });
            box.append(this.presets);

            this.action_editor = new ActionEditor(DEFAULT_LABEL,
                "El control hace lo que trae de fábrica.");
            this.action_editor.changed.connect(() => {
                // Mientras falte la tecla o el comando se conserva lo anterior.
                if (this.action_editor.is_complete()) {
                    this.emit_mapping();
                }
            });
            box.append(this.action_editor);
        }

        private void build_rotation_editors(Gtk.Box box)
        {
            string[] labels = { DEFAULT_LABEL };
            foreach (RotationPreset preset in RotationPreset.all()) {
                labels += preset.label;
            }
            this.rotation_presets = new PresetList(labels);
            this.rotation_presets.preset_activated.connect((index) => {
                this.rotation_editor.set_gestures(index == 0 ? null : RotationPreset.all()[index - 1].turns);
                this.emit_mapping();
            });
            box.append(this.rotation_presets);

            this.rotation_editor = new GestureEditor.rotation();
            this.rotation_editor.changed.connect(this.emit_mapping);
            box.append(this.rotation_editor);
        }

        private void build_gestures(Gtk.Box box)
        {
            this.gesture_section = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            this.gesture_section.margin_top = 12;
            var label = new Gtk.Label("Gestos");
            label.xalign = 0;
            label.add_css_class("heading");
            this.gesture_section.append(label);
            this.gesture_editor = new GestureEditor.gestures();
            this.gesture_editor.changed.connect(this.emit_mapping);
            this.gesture_section.append(this.gesture_editor);
            box.append(this.gesture_section);
        }

        private bool is_rotation()
        {
            return this.control != null && this.control.cid == ControlInfo.CID_THUMB_WHEEL;
        }

        private bool has_gestures()
        {
            return this.control != null && this.control.cid == ControlInfo.CID_GESTURE_BUTTON;
        }

        private void update_visibility()
        {
            bool shown = this.control != null;
            bool custom = this.mode.active_name == PAGE_CUSTOM;
            this.mode.visible = shown;
            this.presets.visible = shown && !this.is_rotation() && !custom;
            this.action_editor.visible = shown && !this.is_rotation() && custom;
            this.rotation_presets.visible = shown && this.is_rotation() && !custom;
            this.rotation_editor.visible = shown && this.is_rotation() && custom;
            this.gesture_section.visible = this.has_gestures();
        }

        // Fila de la acción rápida asignada: 0 = de fábrica, -1 = a medida.
        private int assigned_preset()
        {
            if (this.is_rotation()) {
                GestureActions? turns = this.rotation_editor.get_gestures();
                if (turns == null) {
                    return 0;
                }
                for (int i = 0; i < RotationPreset.all().length; i++) {
                    if (RotationPreset.all()[i].matches(turns)) {
                        return i + 1;
                    }
                }
                return -1;
            }
            RemapAction? action = this.action_editor.get_action();
            if (action == null) {
                return 0;
            }
            for (int i = 0; i < ActionPreset.all().length; i++) {
                if (ActionPreset.all()[i].action.equals(action)) {
                    return i + 1;
                }
            }
            return -1;
        }

        private void update_marks()
        {
            int index = this.assigned_preset();
            this.presets.mark(this.is_rotation() ? -1 : index);
            this.rotation_presets.mark(this.is_rotation() ? index : -1);
        }

        public void show_control(ControlInfo control, ControlMapping? mapping)
        {
            this.control = null; // los editores no deben emitir al cargar
            GestureActions? gestures = mapping != null ? mapping.gestures : null;
            this.action_editor.set_action(mapping != null ? mapping.action : null);
            this.gesture_editor.set_gestures(gestures);
            this.rotation_editor.set_gestures(gestures);
            this.control = control;

            this.title.label = ControlNames.name_for_cid(control.cid);
            this.hint.label = ControlNames.hint_for_cid(control.cid);
            this.hint.visible = this.hint.label != "";
            // Abrir por donde está lo asignado.
            this.mode.active_name = this.assigned_preset() < 0 ? PAGE_CUSTOM : PAGE_PRESETS;
            this.update_marks();
            this.update_visibility();
            this.scroller.vadjustment.value = 0;
        }

        private void emit_mapping()
        {
            if (this.control == null) {
                return;
            }
            RemapAction? action = null;
            GestureActions? gestures = null;
            if (this.is_rotation()) {
                gestures = this.rotation_editor.get_gestures();
            } else {
                action = this.action_editor.get_action();
                if (this.has_gestures()) {
                    gestures = this.gesture_editor.get_gestures();
                }
            }
            ControlMapping? mapping = null;
            if (action != null || gestures != null) {
                // Con gestos el control queda desviado, así que sin acción
                // propia la pulsación simple no hace nada.
                mapping = new ControlMapping(this.device_id, this.control.cid, action ?? new RemapAction());
                mapping.gestures = gestures;
            }
            this.update_marks();
            this.mapping_changed(this.control.cid, mapping);
        }
    }
}
