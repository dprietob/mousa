using LogiLinux.Devices;

namespace LogiLinux {

public class Window : Gtk.ApplicationWindow {
	private Gtk.ListBox listbox;

	public Window(Gtk.Application app) {
		Object(application: app, title: "Logi Linux", width_request: 520, height_request: 420);
		this.build_ui();
		this.refresh();
	}

	private void build_ui() {
		var header = new Adw.HeaderBar();
		header.title_widget = new Adw.WindowTitle("Logi Linux", "Configuración de dispositivos Logitech");

		var refresh_btn = new Gtk.Button.with_label("Actualizar");
		refresh_btn.clicked.connect(this.refresh);
		header.pack_end(refresh_btn);

		var title = new Gtk.Label("<big><b>Dispositivos detectados</b></big>");
		title.use_markup = true;
		title.halign = Gtk.Align.START;
		title.margin_top = 18;
		title.margin_start = 18;
		title.margin_end = 18;

		this.listbox = new Gtk.ListBox();
		this.listbox.selection_mode = Gtk.SelectionMode.NONE;
		this.listbox.margin_top = 12;
		this.listbox.margin_start = 18;
		this.listbox.margin_end = 18;
		this.listbox.add_css_class("boxed-list");

		var hint = new Gtk.Label(
			"Los dispositivos emparejados en el receptor Bolt/Unifying aparecen al sondear el receptor.\n" +
			"Para acceder a HID++ instala la regla udev de packaging/99-logi-linux.rules con sudo, " +
			"añade tu usuario al grupo «input» y re-inicia sesión.");
		hint.wrap = true;
		hint.margin_top = 14;
		hint.margin_start = 18;
		hint.margin_end = 18;
		hint.margin_bottom = 18;
		hint.add_css_class("dim-label");

		this.set_titlebar(header);

		var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 0);
		box.append(title);
		box.append(this.listbox);
		box.append(hint);
		this.set_child(box);
	}

	private void refresh() {
		// Vacía la lista sin depender de APIs nuevas de GTK.
		Gtk.Widget? child = this.listbox.get_first_child();
		while (child != null) {
			Gtk.Widget? next = child.get_next_sibling();
			this.listbox.remove(child);
			child = next;
		}

		Array<HidNode> nodes = DeviceDiscovery.discover();
		bool any_logitech = false;
		for (int i = 0; i < (int) nodes.length; i++) {
			HidNode n = nodes.index(i);
			if (n.vid == 0x046D) {
				any_logitech = true;
			}
			var name_label = new Gtk.Label(n.display_name());
			name_label.use_markup = true;
			name_label.halign = Gtk.Align.START;

			var sub_label = new Gtk.Label(n.subtitle());
			sub_label.halign = Gtk.Align.START;
			sub_label.add_css_class("dim-label");
			sub_label.add_css_class("caption-heading");

			var inner = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
			inner.margin_top = 8;
			inner.margin_bottom = 8;
			inner.margin_start = 12;
			inner.margin_end = 12;
			inner.append(name_label);
			inner.append(sub_label);

			this.listbox.append(inner);
		}
		if (!any_logitech) {
			var empty = new Gtk.Label("No se detecta ningún dispositivo Logitech");
			empty.margin_top = 12;
			empty.margin_bottom = 12;
			this.listbox.append(empty);
		}
	}
}

}
