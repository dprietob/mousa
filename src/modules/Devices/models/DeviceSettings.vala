namespace Mousa.Devices
{

    // Ajustes propios de un dispositivo (sección "settings" del JSON).
    // Los campos con -1 / has_* a false significan «no tocar».
    public class DeviceSettings : Object
    {

        public string device_id { get; set; default = ""; }

        // BACKLIGHT2
        public bool has_backlight_enabled { get; set; default = false; }
        public bool backlight_enabled { get; set; default = false; }
        public int backlight_mode { get; set; default = -1; }
        public int backlight_level { get; set; default = -1; }

        // K375S_FN_INVERSION (0x40A3): -1 sin tocar, 0/1 valor.
        public int fn_swap { get; set; default = -1; }

        // KEYBOARD_DISABLE_KEYS (0x4521): máscara de bits; -1 sin tocar.
        public int disable_mask { get; set; default = -1; }

        // MULTIPLATFORM (0x4531): nombre de SO ("windows", "macos", ...).
        public string os { get; set; default = ""; }
    }
}
