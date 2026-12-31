using Mousa.Hidpp;

namespace Mousa.Devices
{

    // Snapshot leído de un dispositivo (la GUI trabaja sobre esto y cierra
    // la sesión HID++ inmediatamente, sin competir con el daemon).
    public class DeviceInfo : Object
    {

        public string device_id { get; set; default = ""; }
        public string name { get; set; default = ""; }
        public string subtitle { get; set; default = ""; }
        public int battery { get; set; default = -1; }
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
            if (this.battery < 0) {
                return "Batería desconocida";
            }
            return "Batería: %d%%".printf(this.battery);
        }
    }
}
