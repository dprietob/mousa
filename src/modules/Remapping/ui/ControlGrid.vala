using Mousa.Devices;
using Mousa.Hidpp;

namespace Mousa.Remapping
{

    // Controles sin sitio en la imagen (o de un modelo sin imagen).
    public class ControlGrid : Gtk.Box
    {

        public signal void control_selected(uint16 cid);

        private HashTable<int, Gtk.ToggleButton> buttons =
            new HashTable<int, Gtk.ToggleButton>(direct_hash, direct_equal);
        private HashTable<int, Gtk.Label> labels =
            new HashTable<int, Gtk.Label>(direct_hash, direct_equal);

        public ControlGrid(ControlInfo[] controls)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
            var flow = new Adw.WrapBox();
            flow.child_spacing = 8;
            flow.line_spacing = 8;
            foreach (ControlInfo control in controls) {
                uint16 cid = control.cid;
                var name = new Gtk.Label(ControlNames.name_for_cid(cid));
                name.xalign = 0;
                name.add_css_class("heading");
                var action = new Gtk.Label("");
                action.xalign = 0;
                action.add_css_class("caption");
                var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
                box.append(name);
                box.append(action);
                var button = new Gtk.ToggleButton();
                button.child = box;
                button.add_css_class("card");
                button.add_css_class("device-callout");
                button.clicked.connect(() => this.control_selected(cid));
                this.buttons.set(cid, button);
                this.labels.set(cid, action);
                flow.append(button);
            }
            this.append(flow);
        }

        public void set_action(uint16 cid, string description)
        {
            Gtk.Label? label = this.labels.get(cid);
            if (label != null) {
                label.label = description;
            }
        }

        public void select(uint16 cid)
        {
            this.buttons.foreach((key, button) => {
                button.active = key == cid;
            });
        }
    }
}
