namespace Mousa.Remapping
{

    // Acción rápida predefinida de la GUI.
    public class ActionPreset : Object
    {

        public string label { get; private set; }
        public RemapAction action { get; private set; }

        private static ActionPreset[]? catalog = null;

        private ActionPreset(string label, RemapAction action)
        {
            this.label = label;
            this.action = action;
        }

        public static unowned ActionPreset[] all()
        {
            if (catalog == null) {
                catalog = build();
            }
            return catalog;
        }

        private static ActionPreset[] build()
        {
            const uint16 CTRL = (uint16) Linux.Input.KEY_LEFTCTRL;
            const uint16 META = (uint16) Linux.Input.KEY_LEFTMETA;
            return {
                new ActionPreset(_("Copy"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_C })),
                new ActionPreset(_("Paste"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_V })),
                new ActionPreset(_("Cut"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_X })),
                new ActionPreset(_("Undo"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_Z })),
                new ActionPreset(_("Select all"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_A })),
                new ActionPreset(_("New tab"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_T })),
                new ActionPreset(_("Close tab"), RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_W })),
                new ActionPreset(_("Back"), RemapAction.button((uint16) Linux.Input.BTN_SIDE)),
                new ActionPreset(_("Forward"), RemapAction.button((uint16) Linux.Input.BTN_EXTRA)),
                new ActionPreset(_("Volume up"), RemapAction.key((uint16) Linux.Input.KEY_VOLUMEUP)),
                new ActionPreset(_("Volume down"), RemapAction.key((uint16) Linux.Input.KEY_VOLUMEDOWN)),
                new ActionPreset(_("Mute"), RemapAction.key((uint16) Linux.Input.KEY_MUTE)),
                new ActionPreset(_("Play/Pause"), RemapAction.key((uint16) Linux.Input.KEY_PLAYPAUSE)),
                new ActionPreset(_("Lock screen"), RemapAction.combo({ META, (uint16) Linux.Input.KEY_L }))
            };
        }
    }
}
