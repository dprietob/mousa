namespace Mousa.Remapping
{

    // Lista de acciones rápidas, con una marca en la que está asignada.
    public class PresetList : Gtk.Box
    {

        public signal void preset_activated(int index);

        private Gtk.Image[] marks = {};

        public PresetList(string[] labels)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
            var list = new Gtk.ListBox();
            list.selection_mode = Gtk.SelectionMode.NONE;
            list.add_css_class("boxed-list");
            foreach (string text in labels) {
                var row = new Adw.ActionRow();
                row.title = text;
                row.activatable = true;
                var mark = new Gtk.Image.from_icon_name("object-select-symbolic");
                mark.visible = false;
                row.add_suffix(mark);
                this.marks += mark;
                list.append(row);
            }
            list.row_activated.connect((row) => this.preset_activated(row.get_index()));
            this.append(list);
        }

        // -1 = ninguna.
        public void mark(int index)
        {
            for (int i = 0; i < this.marks.length; i++) {
                this.marks[i].visible = i == index;
            }
        }
    }
}
