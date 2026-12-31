namespace Mousa.Remapping
{

    // Editor de acciones por dirección. Sirve para los gestos (mantener
    // pulsado y mover, cuatro direcciones) y para los dos sentidos de giro
    // de una rueda, que se guardan como up/down.
    public class GestureEditor : Gtk.Box
    {

        public signal void changed();

        private ActionEditor up_editor;
        private ActionEditor down_editor;
        private ActionEditor? left_editor = null;
        private ActionEditor? right_editor = null;

        public GestureEditor.gestures()
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 16);
            const string LABEL = "Sin gesto";
            const string HINT = "Al mover en esta dirección actúa como una pulsación normal.";
            this.up_editor = this.add_row("Arriba", LABEL, HINT);
            this.down_editor = this.add_row("Abajo", LABEL, HINT);
            this.left_editor = this.add_row("Izquierda", LABEL, HINT);
            this.right_editor = this.add_row("Derecha", LABEL, HINT);
        }

        public GestureEditor.rotation()
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 16);
            const string LABEL = "Predeterminado del dispositivo";
            const string HINT = "Desplaza en horizontal.";
            this.up_editor = this.add_row("Girar hacia delante", LABEL, HINT);
            this.down_editor = this.add_row("Girar hacia atrás", LABEL, HINT);
        }

        private ActionEditor add_row(string title, string default_label, string default_hint)
        {
            var row = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
            var label = new Gtk.Label(title);
            label.xalign = 0;
            label.add_css_class("caption-heading");
            var editor = new ActionEditor(default_label, default_hint);
            editor.changed.connect(() => this.changed());
            row.append(label);
            row.append(editor);
            this.append(row);
            return editor;
        }

        public GestureActions? get_gestures()
        {
            var gestures = new GestureActions();
            gestures.up = this.up_editor.get_action();
            gestures.down = this.down_editor.get_action();
            if (this.left_editor != null) {
                gestures.left = this.left_editor.get_action();
                gestures.right = this.right_editor.get_action();
            }
            if (gestures.up == null && gestures.down == null
                && gestures.left == null && gestures.right == null) {
                return null;
            }
            return gestures;
        }

        public void set_gestures(GestureActions? gestures)
        {
            this.up_editor.set_action(gestures != null ? gestures.up : null);
            this.down_editor.set_action(gestures != null ? gestures.down : null);
            if (this.left_editor != null) {
                this.left_editor.set_action(gestures != null ? gestures.left : null);
                this.right_editor.set_action(gestures != null ? gestures.right : null);
            }
        }
    }
}
