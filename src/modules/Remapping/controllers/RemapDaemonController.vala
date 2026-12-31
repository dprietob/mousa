using LogiLinux.Hidpp;
using LogiLinux.Devices;
using LogiLinux.Input;

namespace LogiLinux.Remapping
{

    // Sesión de dispositivo con sus mapeos ya desviados.
    public class AppliedSession : Object
    {

        public DeviceSession session;
        public ControlMapping[] mappings = {};
        public int feat_idx;
    }

    // Coordina el daemon: conecta los dispositivos que tengan mapeos en el
    // perfil, los desvía, y traduce sus eventos con un hilo por dispositivo.
    public class RemapDaemonController : Object
    {

        private RemapProfile profile;
        private UinputInjector injector;
        private ActionExecutor executor;
        private Thread<int>[] threads = {};
        private AppliedSession[] applied = {};
        private bool running = false;

        public RemapDaemonController(RemapProfile profile, UinputInjector injector)
        {
            this.profile = profile;
            this.injector = injector;
            this.executor = new ActionExecutor(injector);
        }

        public int active_sessions { get; private set; default = 0; }
        public int active_mappings { get; private set; default = 0; }

        public void start() throws Error
        {
            Array<HidNode> nodes = DeviceDiscovery.discover();
            for (int i = 0; i < (int) nodes.length; i++) {
                HidNode node = nodes.index(i);
                if (node.vid != 0x046D) {
                    continue;
                }
                DeviceSession[] sessions;
                try {
                    sessions = DeviceConnector.connect_node(node);
                } catch (Error e) {
                    warning("No se pudo abrir %s: %s", node.path, e.message);
                    continue;
                }
                foreach (DeviceSession session in sessions) {
                    this.apply_session(session);
                }
            }

            this.running = true;
            foreach (var entry in this.applied) {
                DeviceSession captured = entry.session;
                try {
                    this.threads += Thread.create<int>(() => {
                        this.session_loop(captured, entry.feat_idx);
                        return 0;
                    }, true);
                } catch (Error e) {
                    warning("No se pudo crear el hilo de %s: %s", captured.device_id, e.message);
                }
            }
            this.active_sessions = this.applied.length;
            stdout.printf("Daemon activo: %d dispositivos, %d controles desviados\n",
                this.active_sessions, this.active_mappings);
        }

        public void stop()
        {
            this.running = false;
            foreach (Thread<int> thread in this.threads) {
                thread.join();
            }
            this.threads = {};

            foreach (var entry in this.applied) {
                var diversion = new SetDiversionAction(entry.session.client);
                foreach (var mapping in entry.mappings) {
                    diversion.execute(mapping.cid, false);
                }
                entry.session.close();
            }
            this.applied = {};
        }

        private void apply_session(DeviceSession session)
        {
            ControlMapping[] mappings = this.profile.mappings_for(session.device_id);
            if (mappings.length == 0) {
                session.close();
                return;
            }
            int feat_idx = session.client.reprog4_index();
            if (feat_idx < 0) {
                warning("%s no expone REPROG_CONTROLS_V4; se ignora", session.device_id);
                session.close();
                return;
            }

            // Validar cada cid contra la tabla real del dispositivo.
            var list_action = new ListControlsAction(session.client);
            ControlInfo[] controls = list_action.execute();
            var diversion = new SetDiversionAction(session.client);
            var entry = new AppliedSession();
            entry.session = session;
            entry.feat_idx = feat_idx;
            ControlMapping[] applied_mappings = {};
            foreach (var mapping in mappings) {
                ControlInfo? control = null;
                foreach (var c in controls) {
                    if (c.cid == mapping.cid) {
                        control = c;
                        break;
                    }
                }
                if (control == null) {
                    warning("%s: cid 0x%04X no existe en el dispositivo; se ignora",
                        session.device_id, mapping.cid);
                    continue;
                }
                if (!control.has_flag(ControlInfo.FLAG_DIVERTABLE)) {
                    warning("%s: cid 0x%04X no es desviable; se ignora",
                        session.device_id, mapping.cid);
                    continue;
                }
                if (diversion.execute(mapping.cid, true)) {
                    applied_mappings += mapping;
                    this.active_mappings++;
                    stdout.printf("Desviado %s cid=0x%04X -> %s\n",
                        session.device_id, mapping.cid, mapping.action.to_string());
                } else {
                    warning("%s: no se pudo desviar cid 0x%04X (%s)",
                        session.device_id, mapping.cid, session.client.last_error);
                }
            }
            entry.mappings = applied_mappings;
            if (entry.mappings.length > 0) {
                this.applied += entry;
            } else {
                session.close();
            }
        }

        private void session_loop(DeviceSession session, int feat_idx)
        {
            uint16 pressed_cid = 0;
            while (this.running) {
                ControlEvent? ev = session.client.read_event(feat_idx, 250);
                if (ev == null) {
                    continue;
                }
                if (ev.kind == ControlEventKind.KEY_PRESS) {
                    ControlMapping? mapping = this.profile.find(session.device_id, ev.cid);
                    if (mapping != null) {
                        this.executor.execute_press(mapping.action);
                        pressed_cid = ev.cid;
                    }
                } else if (ev.kind == ControlEventKind.KEY_RELEASE && pressed_cid != 0) {
                    ControlMapping? mapping = this.profile.find(session.device_id, pressed_cid);
                    if (mapping != null) {
                        this.executor.execute_release(mapping.action);
                    }
                    pressed_cid = 0;
                }
                // RAW_XY se procesará en la fase de gestos.
            }
        }
    }
}
