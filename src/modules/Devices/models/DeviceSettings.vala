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

        // ADJUSTABLE_DPI; -1 sin tocar.
        public int dpi { get; set; default = -1; }

        // SMARTSHIFT: un WheelMode y su umbral; -1 sin tocar.
        public int wheel_mode { get; set; default = -1; }
        public int wheel_threshold { get; set; default = -1; }

        // HIRES_WHEEL: sentido invertido; -1 sin tocar, 0/1 valor.
        public int wheel_inverted { get; set; default = -1; }

        public DeviceSettings copy()
        {
            var result = new DeviceSettings();
            result.device_id = this.device_id;
            result.has_backlight_enabled = this.has_backlight_enabled;
            result.backlight_enabled = this.backlight_enabled;
            result.backlight_mode = this.backlight_mode;
            result.backlight_level = this.backlight_level;
            result.fn_swap = this.fn_swap;
            result.disable_mask = this.disable_mask;
            result.os = this.os;
            result.dpi = this.dpi;
            result.wheel_mode = this.wheel_mode;
            result.wheel_threshold = this.wheel_threshold;
            result.wheel_inverted = this.wheel_inverted;
            return result;
        }
    }
}
