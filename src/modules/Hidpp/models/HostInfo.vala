namespace Mousa.Hidpp
{

    // Equipo emparejado en uno de los canales Easy-Switch (HOSTS_INFO 0x1815).
    public class HostInfo : Object
    {

        public int index { get; set; default = 0; }
        public bool paired { get; set; default = false; }
        public bool current { get; set; default = false; }
        public int bus_type { get; set; default = 0; }
        public string name { get; set; default = ""; }
        // Solo lo rellenan los hosts cuyo software se lo comunica al dispositivo.
        public int os_type { get; set; default = 0; }
        public int os_version { get; set; default = 0; }

        public string bus_name()
        {
            switch (this.bus_type) {
            case 1: return "Unifying";
            case 2: return "USB";
            case 3: return "Bluetooth";
            case 4: return "Bluetooth LE";
            case 5: return "Logi Bolt";
            default: return "";
            }
        }

        // Nombre del SO comunicado por el host, o "" si no lo ha comunicado.
        public string os_name()
        {
            switch (this.os_type) {
            case 1: return this.os_version > 0 ? "Windows %d".printf(this.os_version) : "Windows";
            case 2: return "Windows Embedded";
            case 3: return "Linux";
            case 4: return "ChromeOS";
            case 5: return "Android";
            case 6: return "macOS";
            case 7: return "iOS";
            default: return "";
            }
        }
    }
}
