namespace Mousa.Devices
{

    // Imagen del dispositivo con una zona o un aro clicable por control y, si
    // la definición lo pide, un cartel junto a él con la acción asignada.
    // Zonas y carteles son botones reales: tienen foco, tooltip y teclado.
    public class DeviceDiagram : Gtk.Widget
    {

        private class Item : Object
        {
            public DeviceZone zone;
            public Gtk.Button area;
            public Gtk.Button? callout = null;
            public Gtk.Label? callout_action = null;
            public string name;
        }

        private const int CALLOUT_WIDTH = 160;
        private const int MARKER_SIZE = 24;
        private const double MIN_SCALE = 0.45;
        // Las imágenes grandes pueden encoger algo más, hasta este tamaño.
        private const double MIN_HEIGHT = 400;
        private const double MIN_WIDTH = 480;
        // Alto máximo en pantalla: más grande no aporta y obliga a hacer scroll.
        private const double MAX_HEIGHT = 560;

        public signal void control_selected(uint16 cid);

        // Si puede encogerse por debajo de lo que permite el ancho para
        // caber en el alto disponible.
        private bool _shrinkable = false;
        public bool shrinkable
        {
            get { return this._shrinkable; }
            set
            {
                this._shrinkable = value;
                this.queue_resize();
            }
        }

        private DeviceDefinition definition;
        private Gdk.Texture? texture = null;
        private Item[] items = {};
        // Paso de coordenadas de la definición a píxeles del widget.
        private double scale = 1;
        private double origin_x = 0;
        private double origin_y = 0;

        public DeviceDiagram(DeviceDefinition definition)
        {
            this.definition = definition;
            this.hexpand = true;
            this.overflow = Gtk.Overflow.HIDDEN;
            try {
                this.texture = Gdk.Texture.from_file(File.new_for_uri(definition.image_uri));
            } catch (Error e) {
                warning("No se pudo cargar %s: %s", definition.image_uri, e.message);
            }
        }

        public void add_control(uint16 cid, string name)
        {
            DeviceZone? zone = this.definition.zone_for(cid);
            if (zone == null) {
                return;
            }
            var item = new Item();
            item.zone = zone;
            item.name = name;
            item.area = new Gtk.Button();
            item.area.add_css_class(zone.is_marker() ? "device-marker" : "device-zone");
            item.area.clicked.connect(() => this.control_selected(cid));
            item.area.set_parent(this);

            if (zone.has_callout) {
                var title = new Gtk.Label(name);
                title.xalign = 0;
                title.ellipsize = Pango.EllipsizeMode.END;
                title.add_css_class("heading");
                item.callout_action = new Gtk.Label("");
                item.callout_action.xalign = 0;
                item.callout_action.ellipsize = Pango.EllipsizeMode.END;
                item.callout_action.add_css_class("caption");
                var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 4);
                box.append(title);
                box.append(item.callout_action);
                item.callout = new Gtk.Button();
                item.callout.child = box;
                item.callout.add_css_class("device-callout");
                item.callout.clicked.connect(() => this.control_selected(cid));
                item.callout.set_parent(this);
            }
            this.items += item;
        }

        // Acción asignada; assigned = false si es la de fábrica.
        public void set_action(uint16 cid, string description, bool assigned)
        {
            foreach (Item item in this.items) {
                if (item.zone.cid != cid) {
                    continue;
                }
                item.area.tooltip_text = "%s\n%s".printf(item.name, description);
                set_class(item.area, "assigned", assigned);
                if (item.callout != null) {
                    item.callout.tooltip_text = item.area.tooltip_text;
                    item.callout_action.label = description;
                    set_class(item.callout, "assigned", assigned);
                }
            }
        }

        public void select(uint16 cid)
        {
            foreach (Item item in this.items) {
                set_class(item.area, "selected", item.zone.cid == cid);
                if (item.callout != null) {
                    set_class(item.callout, "selected", item.zone.cid == cid);
                }
            }
        }

        private static void set_class(Gtk.Widget widget, string name, bool active)
        {
            if (active) {
                widget.add_css_class(name);
            } else {
                widget.remove_css_class(name);
            }
        }

        private double min_scale()
        {
            return double.min(MIN_SCALE, double.min(
                MIN_HEIGHT / this.definition.canvas_height,
                MIN_WIDTH / this.definition.canvas_width));
        }

        private double max_scale()
        {
            return double.max(this.min_scale(), double.min(1.0, MAX_HEIGHT / this.definition.canvas_height));
        }

        public override Gtk.SizeRequestMode get_request_mode()
        {
            return Gtk.SizeRequestMode.HEIGHT_FOR_WIDTH;
        }

        public override void measure(Gtk.Orientation orientation, int for_size,
            out int minimum, out int natural, out int minimum_baseline, out int natural_baseline)
        {
            minimum_baseline = -1;
            natural_baseline = -1;
            double w = this.definition.canvas_width;
            double h = this.definition.canvas_height;
            if (orientation == Gtk.Orientation.HORIZONTAL) {
                minimum = (int) Math.ceil(w * this.min_scale());
                natural = (int) Math.ceil(w * this.max_scale());
            } else if (for_size < 0) {
                minimum = (int) Math.ceil(h * this.min_scale());
                natural = (int) Math.ceil(h * this.max_scale());
            } else {
                natural = (int) Math.ceil(h * (for_size / w).clamp(this.min_scale(), this.max_scale()));
                minimum = this._shrinkable ? (int) Math.ceil(h * this.min_scale()) : natural;
            }
        }

        private double map_x(double x)
        {
            return this.origin_x + (x - this.definition.canvas_x) * this.scale;
        }

        private double map_y(double y)
        {
            return this.origin_y + (y - this.definition.canvas_y) * this.scale;
        }

        public override void size_allocate(int width, int height, int baseline)
        {
            double w = this.definition.canvas_width;
            double h = this.definition.canvas_height;
            this.scale = double.min(this.max_scale(), double.min(width / w, height / h));
            this.origin_x = (width - w * this.scale) / 2;
            this.origin_y = (height - h * this.scale) / 2;

            foreach (Item item in this.items) {
                DeviceZone zone = item.zone;
                if (zone.is_marker()) {
                    place(item.area, this.map_x(zone.x) - MARKER_SIZE / 2.0,
                        this.map_y(zone.y) - MARKER_SIZE / 2.0, MARKER_SIZE, MARKER_SIZE);
                } else {
                    place(item.area, this.map_x(zone.x), this.map_y(zone.y),
                        (int) (zone.width * this.scale), (int) (zone.height * this.scale));
                }
                if (item.callout != null) {
                    this.place_callout(item, width, height);
                }
            }
        }

        private void place_callout(Item item, int width, int height)
        {
            DeviceZone zone = item.zone;
            int callout_height;
            item.callout.measure(Gtk.Orientation.VERTICAL, CALLOUT_WIDTH, null, out callout_height, null, null);
            double x = this.map_x(zone.callout_x) - (zone.callout_on_left ? CALLOUT_WIDTH : 0);
            double y = this.map_y(zone.callout_y) - callout_height / 2.0;
            // El tamaño del cartel no escala: que no se salga del borde.
            place(item.callout,
                x.clamp(0, double.max(0, width - CALLOUT_WIDTH)),
                y.clamp(0, double.max(0, height - callout_height)),
                CALLOUT_WIDTH, callout_height);
        }

        private static void place(Gtk.Widget widget, double x, double y, int width, int height)
        {
            int min_w, min_h;
            widget.measure(Gtk.Orientation.HORIZONTAL, -1, out min_w, null, null, null);
            widget.measure(Gtk.Orientation.VERTICAL, -1, out min_h, null, null, null);
            var origin = Graphene.Point() { x = (float) x, y = (float) y };
            widget.allocate(int.max(width, min_w), int.max(height, min_h), -1,
                new Gsk.Transform().translate(origin));
        }

        public override void snapshot(Gtk.Snapshot snapshot)
        {
            if (this.texture != null) {
                var bounds = Graphene.Rect();
                bounds.init((float) this.map_x(0), (float) this.map_y(0),
                    (float) (this.definition.width * this.scale),
                    (float) (this.definition.height * this.scale));
                snapshot.append_scaled_texture(this.texture, Gsk.ScalingFilter.TRILINEAR, bounds);
            }
            foreach (Item item in this.items) {
                this.snapshot_child(item.area, snapshot);
            }
            foreach (Item item in this.items) {
                if (item.callout != null) {
                    this.snapshot_child(item.callout, snapshot);
                }
            }
        }

        public override void dispose()
        {
            foreach (Item item in this.items) {
                item.area.unparent();
                if (item.callout != null) {
                    item.callout.unparent();
                }
            }
            this.items = {};
            base.dispose();
        }
    }
}
