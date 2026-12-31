namespace Mousa.Devices
{

    // Zona clicable de la imagen, en las coordenadas de la definición.
    public class DeviceZone : Object
    {

        public uint16 cid { get; set; default = 0; }
        public double x { get; set; default = 0; }
        public double y { get; set; default = 0; }
        public double width { get; set; default = 0; }
        public double height { get; set; default = 0; }
        // Giro en grados sobre el centro de la zona.
        public double rotation { get; set; default = 0; }
        // Flecha de la etiqueta a la zona: x0, y0, x1, y1... El primer punto
        // es donde nace en la etiqueta y el último, la punta. Vacía = la zona
        // no lleva etiqueta.
        public double[] line = {};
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
        // Área total, con sitio alrededor de la imagen para las etiquetas.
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
