using Mousa.Hidpp;
using Mousa.Remapping;

namespace Mousa.Devices
{

    // Ajustes propios del dispositivo. Muestra el valor del perfil o, si no
    // lo fija, el leído del dispositivo; solo pasa al perfil lo que se toca.
    public class SettingsPanel : Gtk.Box
    {

        private const int DEFAULT_THRESHOLD = 10;
        private const int[] BACKLIGHT_MODES = { 0, 1, 3 };

        public signal void changed();

        private DeviceInfo info;
        private ProfileController profiles;
        private Adw.PreferencesGroup group;

        public static bool has_settings(DeviceInfo info)
        {
            return info.backlight != null || info.fn_swap >= 0
                || info.dpi_range != null || info.wheel != null || info.wheel_inverted >= 0
                || info.disable_supported > 0 || info.os_descriptors.length > 0;
        }

        public SettingsPanel(DeviceInfo info, ProfileController profiles)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 24);
            this.info = info;
            this.profiles = profiles;

            DeviceSettings current = profiles.profile.find_settings(info.device_id) ?? new DeviceSettings();
            if (info.dpi_range != null) {
                this.add_group(_("Pointer"));
                this.add_dpi(info.dpi_range, current);
            }
            if (info.wheel != null || info.wheel_inverted >= 0) {
                this.add_group(_("Main wheel"));
                this.add_wheel(current);
            }
            if (info.backlight == null && info.fn_swap < 0
                && info.disable_supported <= 0 && info.os_descriptors.length == 0) {
                return;
            }
            this.add_group(_("Keyboard settings"));
            if (info.backlight != null) {
                this.add_backlight(info.backlight, current);
            }
            if (info.fn_swap >= 0) {
                int value = current.fn_swap >= 0 ? current.fn_swap : info.fn_swap;
                this.add_switch(_("F1–F12 run their special function"),
                    _("Without holding the Fn key"), value == 1,
                    (settings, active) => settings.fn_swap = active ? 1 : 0);
            }
            this.add_disabled_keys(current);
            this.add_os(current);
        }

        private void add_group(string title)
        {
            this.group = new Adw.PreferencesGroup();
            this.group.title = title;
            this.group.hexpand = true;
            this.append(this.group);
        }

        private void add_dpi(DpiRange range, DeviceSettings current)
        {
            var row = new Adw.SpinRow.with_range(range.min, range.max, range.step);
            row.title = _("Speed (DPI)");
            row.subtitle = _("The higher it is, the further the pointer moves");
            row.snap_to_ticks = true;
            row.value = current.dpi > 0 ? current.dpi : this.info.dpi;
            row.notify["value"].connect(() => {
                this.settings().dpi = (int) row.value;
                this.changed();
            });
            this.group.add(row);
        }

        private void add_wheel(DeviceSettings current)
        {
            WheelInfo? wheel = this.info.wheel;
            if (wheel != null) {
                int mode = current.wheel_mode >= 0 ? current.wheel_mode : wheel.mode;
                var mode_row = new Adw.ComboRow();
                mode_row.title = _("Rotation");
                // En el orden de WheelMode.
                mode_row.model = new Gtk.StringList({
                    _("Automatic"), _("Always ratcheted"), _("Always free")
                });
                mode_row.selected = mode;
                this.group.add(mode_row);

                var threshold_row = new Adw.SpinRow.with_range(1, WheelInfo.MAX_THRESHOLD, 1);
                threshold_row.title = _("Free spin resistance");
                threshold_row.subtitle = _("The higher it is, the faster you have to spin the wheel to release it");
                int threshold = current.wheel_threshold >= 0 ? current.wheel_threshold : wheel.threshold;
                // Fuera de rango si el dispositivo está siempre por pasos.
                threshold_row.value = threshold > WheelInfo.MAX_THRESHOLD ? DEFAULT_THRESHOLD : threshold;
                threshold_row.sensitive = mode == WheelMode.AUTO;
                this.group.add(threshold_row);

                threshold_row.notify["value"].connect(() => {
                    this.settings().wheel_threshold = (int) threshold_row.value;
                    this.changed();
                });
                mode_row.notify["selected"].connect(() => {
                    DeviceSettings settings = this.settings();
                    settings.wheel_mode = (int) mode_row.selected;
                    settings.wheel_threshold = (int) threshold_row.value;
                    threshold_row.sensitive = mode_row.selected == WheelMode.AUTO;
                    this.changed();
                });
            }
            if (this.info.wheel_inverted >= 0) {
                int value = current.wheel_inverted >= 0 ? current.wheel_inverted : this.info.wheel_inverted;
                this.add_switch(_("Reverse direction"), _("The content follows your finger"),
                    value == 1, (settings, active) => settings.wheel_inverted = active ? 1 : 0);
            }
        }

        private delegate void SwitchHandler(DeviceSettings settings, bool active);

        private DeviceSettings settings()
        {
            return this.profiles.settings_for(this.info.device_id);
        }

        private void add_switch(string title, string subtitle, bool active, owned SwitchHandler handler)
        {
            var row = new Adw.SwitchRow();
            row.title = title;
            row.subtitle = subtitle;
            row.active = active;
            row.notify["active"].connect(() => {
                handler(this.settings(), row.active);
                this.changed();
            });
            this.group.add(row);
        }

        private void add_backlight(BacklightInfo backlight, DeviceSettings current)
        {
            this.add_switch(_("Backlight"), "",
                current.has_backlight_enabled ? current.backlight_enabled : backlight.enabled,
                (settings, active) => {
                    settings.has_backlight_enabled = true;
                    settings.backlight_enabled = active;
                });

            var mode_row = new Adw.ComboRow();
            mode_row.title = _("Backlight mode");
            mode_row.model = new Gtk.StringList({ _("On"), _("Auto"), _("Manual") });
            int mode = current.backlight_mode >= 0 ? current.backlight_mode : backlight.mode();
            for (uint i = 0; i < BACKLIGHT_MODES.length; i++) {
                if (BACKLIGHT_MODES[i] == mode) {
                    mode_row.selected = i;
                }
            }
            this.group.add(mode_row);

            var level_row = new Adw.SpinRow.with_range(0, 255, 1);
            level_row.title = _("Backlight level");
            level_row.subtitle = _("Manual mode only");
            level_row.value = current.backlight_level >= 0 ? current.backlight_level : backlight.level;
            level_row.sensitive = mode == 3;
            level_row.notify["value"].connect(() => {
                this.settings().backlight_level = (int) level_row.value;
                this.changed();
            });
            this.group.add(level_row);

            mode_row.notify["selected"].connect(() => {
                int selected = BACKLIGHT_MODES[mode_row.selected];
                this.settings().backlight_mode = selected;
                level_row.sensitive = selected == 3;
                this.changed();
            });
        }

        private void add_disabled_keys(DeviceSettings current)
        {
            if (this.info.disable_supported <= 0) {
                return;
            }
            string[] names = { _("Caps Lock"), _("Num Lock"), _("Scroll Lock"), "Insert", "Super" };
            int device_mask = int.max(0, this.info.disable_mask);
            int mask = current.disable_mask >= 0 ? current.disable_mask : device_mask;
            for (int i = 0; i < names.length; i++) {
                int bit = 1 << i;
                if ((this.info.disable_supported & bit) == 0) {
                    continue;
                }
                this.add_switch(_("Disable %s").printf(names[i]), "", (mask & bit) != 0,
                    (settings, active) => {
                        int value = settings.disable_mask >= 0 ? settings.disable_mask : device_mask;
                        settings.disable_mask = active ? value | bit : value & ~bit;
                    });
            }
        }

        private void add_os(DeviceSettings current)
        {
            if (this.info.os_descriptors.length == 0) {
                return;
            }
            string[] names = {};
            uint selected = Gtk.INVALID_LIST_POSITION;
            foreach (OsDescriptor descriptor in this.info.os_descriptors) {
                bool is_current = current.os != ""
                    ? descriptor.os_name().ascii_up() == current.os.ascii_up()
                    : (int) descriptor.platform == this.info.platform;
                if (is_current && selected == Gtk.INVALID_LIST_POSITION) {
                    selected = names.length;
                }
                names += descriptor.os_name();
            }
            var row = new Adw.ComboRow();
            row.title = _("Key layout for");
            row.model = new Gtk.StringList(names);
            row.selected = selected;
            row.notify["selected"].connect(() => {
                if (row.selected < names.length) {
                    this.settings().os = names[row.selected];
                    this.changed();
                }
            });
            this.group.add(row);
        }
    }
}
