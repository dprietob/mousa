namespace Mousa.Remapping
{

    // Editor de las cuatro direcciones de un gesto (mantener pulsado el
    // control y mover el ratón).
    public class GestureEditor : Gtk.Box
    {

        private ActionEditor up_editor;
        private ActionEditor down_editor;
        private ActionEditor left_editor;
        private ActionEditor right_editor;

        public GestureEditor()
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 10);
            var title = new Gtk.Label("<b>Gestos (mantener pulsado y mover)</b>");
            title.use_markup = true;
            title.halign = Gtk.Align.START;
            this.append(title);
            this.append(this.make_row("Arriba", out this.up_editor));
            this.append(this.make_row("Abajo", out this.down_editor));
            this.append(this.make_row("Izquierda", out this.left_editor));
            this.append(this.make_row("Derecha", out this.right_editor));
        }

        private Gtk.Box make_row(string label_text, out ActionEditor editor)
        {
            var row = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
            var label = new Gtk.Label(label_text);
            label.halign = Gtk.Align.START;
            editor = new ActionEditor();
            row.append(label);
            row.append(editor);
            return row;
        }

        public GestureActions? get_gestures()
        {
            var gestures = new GestureActions();
            gestures.up = this.non_none(this.up_editor.get_action());
            gestures.down = this.non_none(this.down_editor.get_action());
            gestures.left = this.non_none(this.left_editor.get_action());
            gestures.right = this.non_none(this.right_editor.get_action());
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
            this.left_editor.set_action(gestures != null ? gestures.left : null);
            this.right_editor.set_action(gestures != null ? gestures.right : null);
        }

        private RemapAction? non_none(RemapAction action)
        {
            return action.kind == RemapActionKind.NONE ? null : action;
        }
    }
}
