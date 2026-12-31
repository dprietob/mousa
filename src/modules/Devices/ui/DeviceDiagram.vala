namespace Mousa.Devices
{

    // Imagen del dispositivo con una zona clicable por control y, si la
    // definición lo pide, etiquetas unidas a su zona con una flecha.
    // Zonas y etiquetas son botones reales: tienen foco, tooltip y teclado.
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

        private const int CALLOUT_WIDTH = 150;
        private const double MIN_SCALE = 0.45;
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
        private uint16 selected_cid = 0;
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
            item.area.add_css_class("device-zone");
            item.area.clicked.connect(() => this.control_selected(cid));
            item.area.set_parent(this);

            if (zone.line.length >= 4) {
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
                item.callout.add_css_class("card");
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
            this.selected_cid = cid;
            foreach (Item item in this.items) {
                set_class(item.area, "selected", item.zone.cid == cid);
                if (item.callout != null) {
                    set_class(item.callout, "selected", item.zone.cid == cid);
                }
            }
            this.queue_draw();
        }

        private static void set_class(Gtk.Widget widget, string name, bool active)
        {
            if (active) {
                widget.add_css_class(name);
            } else {
                widget.remove_css_class(name);
            }
        }

        private double max_scale()
        {
            return double.max(MIN_SCALE, double.min(1.0, MAX_HEIGHT / this.definition.canvas_height));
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
                minimum = (int) Math.ceil(w * MIN_SCALE);
                natural = (int) Math.ceil(w * this.max_scale());
            } else if (for_size < 0) {
                minimum = (int) Math.ceil(h * MIN_SCALE);
                natural = (int) Math.ceil(h * this.max_scale());
            } else {
                natural = (int) Math.ceil(h * (for_size / w).clamp(MIN_SCALE, this.max_scale()));
                minimum = this._shrinkable ? (int) Math.ceil(h * MIN_SCALE) : natural;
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
                place(item.area,
                    this.map_x(zone.x + zone.width / 2), this.map_y(zone.y + zone.height / 2),
                    (int) (zone.width * this.scale), (int) (zone.height * this.scale), zone.rotation);
                if (item.callout != null) {
                    this.place_callout(item, width, height);
                }
            }
        }

        // La etiqueta queda detrás del primer punto de la flecha: encima si
        // esta baja, a la derecha si va hacia la izquierda, etc.
        private void place_callout(Item item, int width, int height)
        {
            double[] line = item.zone.line;
            double x = this.map_x(line[0]);
            double y = this.map_y(line[1]);
            double dx = line[2] - line[0];
            double dy = line[3] - line[1];
            int callout_height;
            item.callout.measure(Gtk.Orientation.VERTICAL, CALLOUT_WIDTH, null, out callout_height, null, null);
            if (dx.abs() > dy.abs()) {
                x += dx > 0 ? -CALLOUT_WIDTH / 2.0 : CALLOUT_WIDTH / 2.0;
            } else {
                y += dy > 0 ? -callout_height / 2.0 : callout_height / 2.0;
            }
            // El tamaño de la etiqueta no escala: que no se salga del borde.
            x = x.clamp(CALLOUT_WIDTH / 2.0, width - CALLOUT_WIDTH / 2.0);
            y = y.clamp(callout_height / 2.0, height - callout_height / 2.0);
            place(item.callout, x, y, CALLOUT_WIDTH, callout_height, 0);
        }

        // Coloca un hijo por su centro, girado.
        private static void place(Gtk.Widget widget, double center_x, double center_y,
            int width, int height, double rotation)
        {
            int min_w, min_h;
            widget.measure(Gtk.Orientation.HORIZONTAL, -1, out min_w, null, null, null);
            widget.measure(Gtk.Orientation.VERTICAL, -1, out min_h, null, null, null);
            int w = int.max(width, min_w);
            int h = int.max(height, min_h);
            var center = Graphene.Point() { x = (float) center_x, y = (float) center_y };
            var corner = Graphene.Point() { x = -w / 2f, y = -h / 2f };
            widget.allocate(w, h, -1,
                new Gsk.Transform().translate(center).rotate((float) rotation).translate(corner));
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
            this.draw_lines(snapshot);
            foreach (Item item in this.items) {
                if (item.callout != null) {
                    this.snapshot_child(item.callout, snapshot);
                }
            }
        }

        private void draw_lines(Gtk.Snapshot snapshot)
        {
            var bounds = Graphene.Rect();
            bounds.init(0, 0, this.get_width(), this.get_height());
            Cairo.Context cr = snapshot.append_cairo(bounds);
            Item? selected = null;
            foreach (Item item in this.items) {
                if (item.zone.cid == this.selected_cid) {
                    selected = item;
                } else {
                    this.draw_line(cr, item, this.get_color(), 1.2);
                }
            }
            // La seleccionada, la última: por encima de los cruces.
            if (selected != null) {
                this.draw_line(cr, selected,
                    Adw.StyleManager.get_default().get_accent_color_rgba(), 2);
            }
        }

        private void draw_line(Cairo.Context cr, Item item, Gdk.RGBA color, double line_width)
        {
            const double HEAD = 9;
            double[] line = item.zone.line;
            int last = line.length - 2;
            if (item.callout == null) {
                return;
            }
            double tip_x = this.map_x(line[last]);
            double tip_y = this.map_y(line[last + 1]);
            double angle = Math.atan2(line[last + 1] - line[last - 1], line[last] - line[last - 2]);

            Gdk.cairo_set_source_rgba(cr, color);
            cr.set_line_width(line_width);
            cr.move_to(this.map_x(line[0]), this.map_y(line[1]));
            for (int i = 2; i < last; i += 2) {
                cr.line_to(this.map_x(line[i]), this.map_y(line[i + 1]));
            }
            cr.line_to(tip_x - HEAD / 2 * Math.cos(angle), tip_y - HEAD / 2 * Math.sin(angle));
            cr.stroke();

            cr.move_to(tip_x, tip_y);
            cr.line_to(tip_x - HEAD * Math.cos(angle - 0.45), tip_y - HEAD * Math.sin(angle - 0.45));
            cr.line_to(tip_x - HEAD * Math.cos(angle + 0.45), tip_y - HEAD * Math.sin(angle + 0.45));
            cr.close_path();
            cr.fill();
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
