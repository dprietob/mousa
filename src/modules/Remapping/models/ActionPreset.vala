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
                new ActionPreset("Copiar", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_C })),
                new ActionPreset("Pegar", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_V })),
                new ActionPreset("Cortar", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_X })),
                new ActionPreset("Deshacer", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_Z })),
                new ActionPreset("Seleccionar todo", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_A })),
                new ActionPreset("Pestaña nueva", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_T })),
                new ActionPreset("Cerrar pestaña", RemapAction.combo({ CTRL, (uint16) Linux.Input.KEY_W })),
                new ActionPreset("Atrás", RemapAction.button((uint16) Linux.Input.BTN_SIDE)),
                new ActionPreset("Adelante", RemapAction.button((uint16) Linux.Input.BTN_EXTRA)),
                new ActionPreset("Subir volumen", RemapAction.key((uint16) Linux.Input.KEY_VOLUMEUP)),
                new ActionPreset("Bajar volumen", RemapAction.key((uint16) Linux.Input.KEY_VOLUMEDOWN)),
                new ActionPreset("Silencio", RemapAction.key((uint16) Linux.Input.KEY_MUTE)),
                new ActionPreset("Reproducir/Pausar", RemapAction.key((uint16) Linux.Input.KEY_PLAYPAUSE)),
                new ActionPreset("Bloquear pantalla", RemapAction.combo({ META, (uint16) Linux.Input.KEY_L }))
            };
        }
    }
}
