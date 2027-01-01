using Mousa.Hidpp;

namespace Mousa.Devices
{

    // Snapshot leído de un dispositivo (la GUI trabaja sobre esto y cierra
    // la sesión HID++ inmediatamente, sin competir con el daemon).
    public class DeviceInfo : Object
    {

        public string device_id { get; set; default = ""; }
        public string name { get; set; default = ""; }
        public DeviceKind kind { get; set; default = DeviceKind.UNKNOWN; }
        // PIDs con los que se identifica el modelo, uno por transporte.
        public uint16[] model_ids = {};

        // Conexión: «Logi Bolt», «Bluetooth»...; slot = 0 si es directa.
        public string connection { get; set; default = ""; }
        public string node_path { get; set; default = ""; }
        public int slot { get; set; default = 0; }

        public int battery { get; set; default = -1; }
        public int dpi { get; set; default = -1; }
        public DpiRange? dpi_range { get; set; default = null; }
        public WheelInfo? wheel { get; set; default = null; }
        public int wheel_inverted { get; set; default = -1; }
        public HostInfo[] hosts = {};
        public ControlInfo[] controls = {};

        // Ajustes actuales leídos del dispositivo (-1/0xFF = no disponible).
        public BacklightInfo? backlight { get; set; default = null; }
        public int fn_swap { get; set; default = -1; }
        public int disable_supported { get; set; default = -1; }
        public int disable_mask { get; set; default = -1; }
        public OsDescriptor[] os_descriptors = {};
        public int platform { get; set; default = -1; }

        public string battery_text()
        {
            return this.battery < 0 ? _("Unknown battery") : "%d%%".printf(this.battery);
        }

        // Clase CSS del nivel de batería (ver data/style.css).
        public string battery_class()
        {
            if (this.battery <= 20) {
                return "battery-low";
            }
            return this.battery <= 50 ? "battery-medium" : "battery-high";
        }
    }
}
