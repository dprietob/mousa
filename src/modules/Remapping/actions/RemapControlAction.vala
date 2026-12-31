using Mousa.Hidpp;
using Mousa.Input;

namespace Mousa.Remapping
{

    // Bucle de remapeo: desvía un control y traduce sus pulsaciones a
    // eventos del dispositivo virtual uinput. En esta demo la acción es
    // reemitir el botón lateral BTN_SIDE (Back) por el camino virtual:
    // como el control está divertido, el evento nativo queda suprimido y
    // cualquier efecto observable viene de esta traducción.
    public class RemapControlAction : Object
    {

        private Hidpp20Client client;
        private UinputInjector injector;

        public RemapControlAction(Hidpp20Client client, UinputInjector injector)
        {
            this.client = client;
            this.injector = injector;
        }

        // Devuelve el número de pulsaciones traducidas.
        public int execute(uint16 cid, int seconds)
        {
            int feat_idx = this.client.reprog4_index();
            if (feat_idx < 0) {
                return 0;
            }
            var diversion = new SetDiversionAction(this.client);
            if (!diversion.execute(cid, true)) {
                return 0;
            }

            int presses = 0;
            bool is_down = false;
            int64 deadline = GLib.get_monotonic_time() + (int64) seconds * 1000000;
            while (GLib.get_monotonic_time() < deadline) {
                ControlEvent? ev = this.client.read_event(feat_idx, 250);
                if (ev == null) {
                    continue;
                }
                if (ev.kind == ControlEventKind.STATE_CHANGED) {
                    bool now_down = ev.contains(cid);
                    if (now_down && !is_down) {
                        this.injector.mouse_button_down((uint16) Linux.Input.BTN_SIDE);
                        is_down = true;
                        presses++;
                        stdout.printf("remap: press cid=0x%04X -> BTN_SIDE down (#%d)\n", cid, presses);
                    } else if (!now_down && is_down) {
                        this.injector.mouse_button_up((uint16) Linux.Input.BTN_SIDE);
                        is_down = false;
                        stdout.printf("remap: release -> BTN_SIDE up\n");
                    }
                }
            }
            if (is_down) {
                this.injector.mouse_button_up((uint16) Linux.Input.BTN_SIDE);
            }
            diversion.execute(cid, false);
            return presses;
        }
    }
}
