using Mousa.Hidpp;
using Mousa.Remapping;

namespace Mousa.Devices
{

    // Ajustes propios del dispositivo. Muestra el valor del perfil o, si no
    // lo fija, el leído del dispositivo; solo pasa al perfil lo que se toca.
    public class SettingsPanel : Gtk.Box
    {

        private const int[] BACKLIGHT_MODES = { 0, 1, 3 };

        public signal void changed();

        private DeviceInfo info;
        private ProfileController profiles;
        private Adw.PreferencesGroup group;

        public static bool has_settings(DeviceInfo info)
        {
            return info.backlight != null || info.fn_swap >= 0
                || info.disable_supported > 0 || info.os_descriptors.length > 0;
        }

        public SettingsPanel(DeviceInfo info, ProfileController profiles)
        {
            Object(orientation: Gtk.Orientation.VERTICAL, spacing: 0);
            this.info = info;
            this.profiles = profiles;
            this.group = new Adw.PreferencesGroup();
            this.group.title = "Ajustes del dispositivo";
            this.append(this.group);

            DeviceSettings current = profiles.profile.find_settings(info.device_id) ?? new DeviceSettings();
            if (info.backlight != null) {
                this.add_backlight(info.backlight, current);
            }
            if (info.fn_swap >= 0) {
                int value = current.fn_swap >= 0 ? current.fn_swap : info.fn_swap;
                this.add_switch("F1-F12 ejecutan su función especial",
                    "Sin mantener pulsada la tecla Fn", value == 1,
                    (settings, active) => settings.fn_swap = active ? 1 : 0);
            }
            this.add_disabled_keys(current);
            this.add_os(current);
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
            this.add_switch("Retroiluminación", "",
                current.has_backlight_enabled ? current.backlight_enabled : backlight.enabled,
                (settings, active) => {
                    settings.has_backlight_enabled = true;
                    settings.backlight_enabled = active;
                });

            var mode_row = new Adw.ComboRow();
            mode_row.title = "Modo de retroiluminación";
            mode_row.model = new Gtk.StringList({ "Activada", "Automática", "Manual" });
            int mode = current.backlight_mode >= 0 ? current.backlight_mode : backlight.mode();
            for (uint i = 0; i < BACKLIGHT_MODES.length; i++) {
                if (BACKLIGHT_MODES[i] == mode) {
                    mode_row.selected = i;
                }
            }
            this.group.add(mode_row);

            var level_row = new Adw.SpinRow.with_range(0, 255, 1);
            level_row.title = "Nivel de retroiluminación";
            level_row.subtitle = "Solo en modo manual";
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
            string[] names = { "Bloq Mayús", "Bloq Num", "Bloq Despl", "Insert", "Super" };
            int device_mask = int.max(0, this.info.disable_mask);
            int mask = current.disable_mask >= 0 ? current.disable_mask : device_mask;
            for (int i = 0; i < names.length; i++) {
                int bit = 1 << i;
                if ((this.info.disable_supported & bit) == 0) {
                    continue;
                }
                this.add_switch("Desactivar %s".printf(names[i]), "", (mask & bit) != 0,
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
            row.title = "Distribución de teclas para";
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
