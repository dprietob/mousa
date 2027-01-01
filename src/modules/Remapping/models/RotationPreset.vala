namespace Mousa.Remapping
{

    // Acción rápida para una rueda: una acción por sentido de giro.
    public class RotationPreset : Object
    {

        public string label { get; private set; }
        public GestureActions turns { get; private set; }

        private static RotationPreset[]? catalog = null;

        private RotationPreset(string label, RemapAction up, RemapAction down)
        {
            this.label = label;
            this.turns = new GestureActions();
            this.turns.up = up;
            this.turns.down = down;
        }

        public bool matches(GestureActions other)
        {
            return other.up != null && other.down != null
                && this.turns.up.equals(other.up) && this.turns.down.equals(other.down);
        }

        public static unowned RotationPreset[] all()
        {
            if (catalog == null) {
                const uint16 CTRL = (uint16) Linux.Input.KEY_LEFTCTRL;
                catalog = {
                    new RotationPreset(_("Volume"),
                        RemapAction.key((uint16) Linux.Input.KEY_VOLUMEUP),
                        RemapAction.key((uint16) Linux.Input.KEY_VOLUMEDOWN)),
                    new RotationPreset(_("Switch tabs"),
                        RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_PAGEDOWN }),
                        RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_PAGEUP })),
                    // Teclado numérico: + y - no dependen del idioma.
                    new RotationPreset(_("Zoom"),
                        RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_KPPLUS }),
                        RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_KPMINUS }))
                };
            }
            return catalog;
        }
    }
}
