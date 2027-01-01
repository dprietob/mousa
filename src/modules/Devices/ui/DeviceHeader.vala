using Mousa.Hidpp;

namespace Mousa.Devices
{

    // Cabecera: identificación del dispositivo a la izquierda; batería y equipos
    // emparejados a la derecha, siempre en el mismo sitio.
    // En ventanas estrechas los equipos bajan a otra fila (orientation).
    public class DeviceHeader : Gtk.Box
    {

        private const int HOST_WIDTH = 164;

        // El usuario quiere cambiar la etiqueta de un equipo.
        public signal void host_label_requested(HostInfo host);

        public DeviceHeader(DeviceInfo info, HostLabels labels)
        {
            Object(orientation: Gtk.Orientation.HORIZONTAL, spacing: 32);
            var main = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 32);
            main.hexpand = true;
            Gtk.Widget identity = make_identity(info);
            identity.hexpand = true;
            main.append(identity);
            if (info.battery >= 0) {
                main.append(make_battery(info));
            }
            this.append(main);
            if (info.hosts.length > 0) {
                this.append(this.make_hosts(info, labels));
            }
        }

        private static Gtk.Label make_label(string text, string css_class)
        {
            var label = new Gtk.Label(text);
            label.xalign = 0;
            label.add_css_class(css_class);
            return label;
        }

        private static Gtk.Widget make_identity(DeviceInfo info)
        {
            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
            box.valign = Gtk.Align.CENTER;
            var name = make_label(info.name, "title-1");
            name.ellipsize = Pango.EllipsizeMode.END;
            name.tooltip_text = info.name;
            box.append(name);
            string[] origin = { info.node_path };
            if (info.slot > 0) {
                origin += _("slot %d").printf(info.slot);
            }
            if (info.dpi > 0) {
                origin += "%d DPI".printf(info.dpi);
            }
            var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 10);
            row.append(make_label(info.connection, "heading"));
            row.append(make_label(string.joinv(" · ", origin), "caption"));
            box.append(row);
            return box;
        }

        private static Gtk.Widget make_battery(DeviceInfo info)
        {
            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
            box.valign = Gtk.Align.CENTER;
            box.halign = Gtk.Align.END;
            box.add_css_class(info.battery_class());
            var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 10);
            var icon = new Gtk.Image.from_icon_name(
                "battery-level-%d-symbolic".printf((info.battery + 5) / 10 * 10));
            icon.pixel_size = 40;
            icon.add_css_class("battery-icon");
            row.append(icon);
            var percent = make_label(info.battery_text(), "title-1");
            percent.add_css_class("battery-percent");
            row.append(percent);
            box.append(row);
            var bar = new Gtk.LevelBar.for_interval(0, 100);
            // El color lo pone battery_class(), no los umbrales de GTK.
            bar.remove_offset_value(Gtk.LEVEL_BAR_OFFSET_LOW);
            bar.remove_offset_value(Gtk.LEVEL_BAR_OFFSET_HIGH);
            bar.remove_offset_value(Gtk.LEVEL_BAR_OFFSET_FULL);
            bar.value = info.battery;
            bar.width_request = 140;
            bar.add_css_class("battery");
            box.append(bar);
            return box;
        }

        private Gtk.Widget make_hosts(DeviceInfo info, HostLabels labels)
        {
            var row = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 12);
            row.halign = Gtk.Align.END;
            row.valign = Gtk.Align.CENTER;
            foreach (HostInfo host in info.hosts) {
                string title = host_title(host, labels.get_label(info.device_id, host.index));
                var card = new Gtk.Box(Gtk.Orientation.VERTICAL, 6);
                // Ancho fijo: un nombre largo se recorta y se ve en el tooltip.
                var name = make_label("%d. %s".printf(host.index + 1, title), "heading");
                name.ellipsize = Pango.EllipsizeMode.END;
                name.max_width_chars = 1;
                card.append(name);
                if (host.paired) {
                    var details = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 10);
                    details.append(make_label(host.bus_name(), "caption"));
                    if (host.current) {
                        var current = make_label(_("Current"), "accent");
                        current.add_css_class("caption");
                        details.append(current);
                    }
                    card.append(details);
                }
                // El sistema del equipo en uso se conoce; los demás se
                // pueden etiquetar a mano.
                if (host.paired && !host.current) {
                    HostInfo target = host;
                    // La etiqueta puede ocultar el nombre real: enseñar ambos.
                    string tooltip = title == host.name || host.name == ""
                        ? title : "%s (%s)".printf(title, host.name);
                    var button = new Gtk.Button();
                    button.child = card;
                    button.tooltip_text = _("%s\nClick to change the label").printf(tooltip);
                    button.clicked.connect(() => this.host_label_requested(target));
                    button.add_css_class("card");
                    button.add_css_class("host-card");
                    button.width_request = HOST_WIDTH;
                    row.append(button);
                } else {
                    card.add_css_class("card");
                    card.add_css_class("host-card");
                    card.width_request = HOST_WIDTH;
                    if (host.paired) {
                        card.tooltip_text = title;
                    }
                    row.append(card);
                }
            }
            return row;
        }

        // Por orden: lo que diga el usuario, el sistema que conste y el
        // nombre. El nombre no identifica al equipo: dos pueden compartirlo.
        private static string host_title(HostInfo host, string label)
        {
            if (!host.paired) {
                return _("Empty");
            }
            if (host.current) {
                return Environment.get_os_info(OsInfoKey.NAME) ?? "Linux";
            }
            if (label != "") {
                return label;
            }
            if (host.os_name() != "") {
                return host.os_name();
            }
            return host.name != "" ? host.name : _("Unknown");
        }
    }
}
