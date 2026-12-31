using LogiLinux.Hidpp;

namespace LogiLinux.Remapping
{

    // Lee la tabla de controles reprogramables del dispositivo y el estado
    // actual de mapping (divertido/sin divertir, remapeo) de cada control.
    public class ListControlsAction : Object
    {

        private Hidpp20Client client;

        public ListControlsAction(Hidpp20Client client)
        {
            this.client = client;
        }

        public ControlInfo[] execute()
        {
            ControlInfo[] controls = {};
            int feat_idx = this.client.reprog4_index();
            if (feat_idx < 0) {
                return controls;
            }
            int count = this.client.control_count(feat_idx);
            if (count < 0) {
                return controls;
            }
            for (int i = 0; i < count; i++) {
                ControlInfo? control = this.client.get_control(feat_idx, i);
                if (control == null) {
                    continue;
                }
                uint16 mapped_to;
                int flags = this.client.get_cid_reporting(feat_idx, control.cid, out mapped_to);
                if (flags >= 0) {
                    control.mapping_flags = (uint16) flags;
                    control.mapped_to = mapped_to;
                }
                controls += control;
            }
            return controls;
        }
    }
}
