using Mousa.Hidpp;
using Mousa.Devices;
using Mousa.Input;

namespace Mousa.Remapping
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
                    if (mapping.gestures != null) {
                        diversion.execute_raw_xy(mapping.cid, false);
                    }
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
                    if (mapping.gestures != null) {
                        diversion.execute_raw_xy(mapping.cid, true);
                    }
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

        // Desplazamiento acumulado mínimo (en cuentas del sensor) para
        // considerar que ha habido gesto en vez de una pulsación simple.
        private const int GESTURE_THRESHOLD = 50;

        private void session_loop(DeviceSession session, int feat_idx)
        {
            uint16 pressed_cid = 0;
            uint16 gesture_cid = 0;
            int gesture_dx = 0;
            int gesture_dy = 0;
            while (this.running) {
                ControlEvent? ev = session.client.read_event(feat_idx, 250);
                if (ev == null) {
                    continue;
                }
                if (ev.kind == ControlEventKind.KEY_PRESS) {
                    ControlMapping? mapping = this.profile.find(session.device_id, ev.cid);
                    if (mapping == null) {
                        continue;
                    }
                    pressed_cid = ev.cid;
                    if (mapping.gestures != null) {
                        // No ejecutar aún: se acumula el movimiento y se
                        // clasifica al soltar.
                        gesture_cid = ev.cid;
                        gesture_dx = 0;
                        gesture_dy = 0;
                    } else {
                        this.executor.execute_press(mapping.action);
                    }
                } else if (ev.kind == ControlEventKind.RAW_XY && gesture_cid != 0) {
                    gesture_dx += ev.dx;
                    gesture_dy += ev.dy;
                } else if (ev.kind == ControlEventKind.KEY_RELEASE) {
                    if (gesture_cid != 0) {
                        ControlMapping? mapping = this.profile.find(session.device_id, gesture_cid);
                        RemapAction? gesture_action = null;
                        if (mapping != null && mapping.gestures != null) {
                            gesture_action = this.classify_gesture(mapping.gestures, gesture_dx, gesture_dy);
                        }
                        if (gesture_action != null) {
                            stdout.printf("Gesto %s cid=0x%04X dx=%d dy=%d -> %s\n",
                                session.device_id, gesture_cid, gesture_dx, gesture_dy,
                                gesture_action.to_string());
                            this.executor.execute_press(gesture_action);
                            this.executor.execute_release(gesture_action);
                        } else if (mapping != null) {
                            // Pulsación sin desplazamiento: acción normal.
                            this.executor.execute_press(mapping.action);
                            this.executor.execute_release(mapping.action);
                        }
                        gesture_cid = 0;
                        gesture_dx = 0;
                        gesture_dy = 0;
                    } else if (pressed_cid != 0) {
                        ControlMapping? mapping = this.profile.find(session.device_id, pressed_cid);
                        if (mapping != null) {
                            this.executor.execute_release(mapping.action);
                        }
                    }
                    pressed_cid = 0;
                }
            }
        }

        private RemapAction? classify_gesture(GestureActions gestures, int dx, int dy)
        {
            int abs_x = dx >= 0 ? dx : -dx;
            int abs_y = dy >= 0 ? dy : -dy;
            if (abs_x >= abs_y) {
                if (dx >= GESTURE_THRESHOLD) {
                    return gestures.right;
                }
                if (dx <= -GESTURE_THRESHOLD) {
                    return gestures.left;
                }
            } else {
                // En coordenadas rel/from HID, dy negativo es hacia arriba.
                if (dy <= -GESTURE_THRESHOLD) {
                    return gestures.up;
                }
                if (dy >= GESTURE_THRESHOLD) {
                    return gestures.down;
                }
            }
            return null;
        }
    }
}
