namespace Mousa.Devices
{

    // Control señalado en la imagen, en las coordenadas de la definición.
    public class DeviceZone : Object
    {

        public uint16 cid { get; set; default = 0; }
        // Con tamaño, rectángulo clicable (x, y = esquina superior izquierda).
        // Sin tamaño, un aro centrado en x, y.
        public double x { get; set; default = 0; }
        public double y { get; set; default = 0; }
        public double width { get; set; default = 0; }
        public double height { get; set; default = 0; }

        // Cartel con el nombre y la acción. El punto es el centro de su borde
        // más cercano al control; se extiende desde ahí hacia un lado.
        public bool has_callout { get; set; default = false; }
        public double callout_x { get; set; default = 0; }
        public double callout_y { get; set; default = 0; }
        public bool callout_on_left { get; set; default = false; }

        public bool is_marker()
        {
            return this.width <= 0 || this.height <= 0;
        }
    }

    // Aspecto de un modelo: imagen y zonas (data/devices/<modelo>/device.json).
    public class DeviceDefinition : Object
    {

        public uint16[] models = {};
        public string image_uri { get; set; default = ""; }
        // Tamaño de la imagen en el sistema de coordenadas de las zonas. Si
        // se sustituye por otra de distinta resolución no hay que tocarlas.
        public double width { get; set; default = 0; }
        public double height { get; set; default = 0; }
        // Área total, con sitio alrededor de la imagen para los carteles.
        public double canvas_x { get; set; default = 0; }
        public double canvas_y { get; set; default = 0; }
        public double canvas_width { get; set; default = 0; }
        public double canvas_height { get; set; default = 0; }
        public DeviceZone[] zones = {};

        // Las imágenes apaisadas llevan el editor debajo en vez de al lado.
        public bool is_wide()
        {
            return this.canvas_width > this.canvas_height * 2;
        }

        public DeviceZone? zone_for(uint16 cid)
        {
            foreach (DeviceZone zone in this.zones) {
                if (zone.cid == cid) {
                    return zone;
                }
            }
            return null;
        }
    }
}
