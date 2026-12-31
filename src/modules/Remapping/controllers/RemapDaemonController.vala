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
        // Rueda del pulgar desviada: índice de su feature (-1 = sin desviar),
        // unidades de giro por acción y giro acumulado.
        public int thumb_idx = -1;
        public int thumb_step = 0;
        public int thumb_rotation = 0;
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
        public int configured_devices { get; private set; default = 0; }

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
                        this.session_loop(entry);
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
                if (entry.thumb_idx >= 0) {
                    entry.session.client.set_thumb_wheel_diverted(false);
                }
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
            DeviceSettings? settings = this.profile.find_settings(session.device_id);
            if (mappings.length == 0 && settings == null) {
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
                if (mapping.cid == ControlInfo.CID_THUMB_WHEEL) {
                    this.divert_thumb_wheel(entry);
                    continue;
                }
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
            if (settings != null) {
                this.apply_device_settings(session, settings);
                this.configured_devices++;
            }
            if (entry.mappings.length > 0 || entry.thumb_idx >= 0) {
                this.applied += entry;
            } else {
                session.close();
            }
        }

        // Acciones por vuelta completa de la rueda del pulgar.
        private const int THUMB_ACTIONS_PER_TURN = 12;

        private void divert_thumb_wheel(AppliedSession entry)
        {
            Hidpp20Client client = entry.session.client;
            int resolution = client.thumb_wheel_resolution();
            if (resolution <= 0 || !client.set_thumb_wheel_diverted(true)) {
                warning("%s: no se pudo desviar la rueda horizontal (%s)",
                    entry.session.device_id, client.last_error);
                return;
            }
            entry.thumb_idx = client.thumb_wheel_index();
            entry.thumb_step = int.max(1, resolution / THUMB_ACTIONS_PER_TURN);
            this.active_mappings++;
            stdout.printf("Desviada la rueda horizontal de %s\n", entry.session.device_id);
        }

        // Lanza una acción por cada paso de giro acumulado. Un sentido sin
        // acción sigue desplazando en horizontal, como de fábrica.
        private void handle_thumb_wheel(AppliedSession entry, int rotation)
        {
            if ((rotation > 0) != (entry.thumb_rotation > 0)) {
                entry.thumb_rotation = 0; // cambio de sentido
            }
            entry.thumb_rotation += rotation;
            ControlMapping? mapping = this.profile.find(
                entry.session.device_id, ControlInfo.CID_THUMB_WHEEL);
            GestureActions? turns = mapping != null ? mapping.gestures : null;
            while (entry.thumb_rotation.abs() >= entry.thumb_step) {
                int direction = entry.thumb_rotation > 0 ? 1 : -1;
                entry.thumb_rotation -= direction * entry.thumb_step;
                RemapAction? action = null;
                if (turns != null) {
                    action = direction < 0 ? turns.up : turns.down;
                }
                if (action != null) {
                    this.executor.execute_press(action);
                    this.executor.execute_release(action);
                } else {
                    this.executor.scroll_horizontal(direction);
                }
            }
        }

        // Desplazamiento acumulado mínimo (en cuentas del sensor) para
        // considerar que ha habido gesto en vez de una pulsación simple.
        private const int GESTURE_THRESHOLD = 50;

        private void apply_device_settings(DeviceSession session, DeviceSettings settings)
        {
            Hidpp20Client client = session.client;
            string id = session.device_id;

            if (settings.has_backlight_enabled || settings.backlight_mode >= 0) {
                BacklightInfo? info = client.get_backlight();
                if (info != null) {
                    bool enabled = settings.has_backlight_enabled ? settings.backlight_enabled : info.enabled;
                    int mode = settings.backlight_mode >= 0 ? settings.backlight_mode : info.mode();
                    if (client.set_backlight(enabled, mode)) {
                        stdout.printf("Ajuste %s: backlight enabled=%s mode=%d\n",
                            id, enabled.to_string(), mode);
                    } else {
                        warning("%s: no se pudo aplicar backlight", id);
                    }
                }
            }
            if (settings.backlight_level >= 0) {
                if (!client.set_backlight_level((uint8) settings.backlight_level)) {
                    warning("%s: no se pudo aplicar backlight_level", id);
                }
            }
            if (settings.fn_swap >= 0) {
                if (client.set_fn_swap(settings.fn_swap == 1)) {
                    stdout.printf("Ajuste %s: fn_swap=%d\n", id, settings.fn_swap);
                } else {
                    warning("%s: no se pudo aplicar fn_swap", id);
                }
            }
            if (settings.disable_mask >= 0) {
                if (client.set_disable_mask(settings.disable_mask)) {
                    stdout.printf("Ajuste %s: disable_mask=0x%02X\n", id, settings.disable_mask);
                } else {
                    warning("%s: no se pudo aplicar disable_mask", id);
                }
            }
            if (settings.os != "") {
                if (client.set_os_by_name(settings.os)) {
                    stdout.printf("Ajuste %s: os=%s\n", id, settings.os);
                } else {
                    warning("%s: SO «%s» no disponible en el dispositivo", id, settings.os);
                }
            }
        }

        private void session_loop(AppliedSession entry)
        {
            DeviceSession session = entry.session;
            uint16[] pressed = {};
            uint16 gesture_cid = 0;
            int gesture_dx = 0;
            int gesture_dy = 0;
            while (this.running) {
                ControlEvent? ev = session.client.read_event(entry.feat_idx, 250, entry.thumb_idx);
                if (ev == null) {
                    continue;
                }
                if (ev.kind == ControlEventKind.THUMB_WHEEL) {
                    this.handle_thumb_wheel(entry, ev.rotation);
                    continue;
                }
                if (ev.kind == ControlEventKind.RAW_XY) {
                    if (gesture_cid != 0) {
                        gesture_dx += ev.dx;
                        gesture_dy += ev.dy;
                    }
                    continue;
                }

                // STATE_CHANGED: diff entre el conjunto anterior y el nuevo.
                foreach (uint16 old_cid in pressed) {
                    if (!ev.contains(old_cid)) {
                        this.handle_release(session, old_cid, ref gesture_cid, ref gesture_dx, ref gesture_dy);
                    }
                }
                foreach (uint16 new_cid in ev.pressed_cids) {
                    if (!pressed_contains(pressed, new_cid)) {
                        this.handle_press(session, new_cid, ref gesture_cid, ref gesture_dx, ref gesture_dy);
                    }
                }
                pressed = ev.pressed_cids;
            }
        }

        private static bool pressed_contains(uint16[] pressed, uint16 cid)
        {
            foreach (uint16 c in pressed) {
                if (c == cid) {
                    return true;
                }
            }
            return false;
        }

        private void handle_press(DeviceSession session, uint16 cid,
            ref uint16 gesture_cid, ref int gesture_dx, ref int gesture_dy)
        {
            ControlMapping? mapping = this.profile.find(session.device_id, cid);
            if (mapping == null) {
                return;
            }
            if (mapping.gestures != null) {
                gesture_cid = cid;
                gesture_dx = 0;
                gesture_dy = 0;
            } else {
                this.executor.execute_press(mapping.action);
            }
        }

        private void handle_release(DeviceSession session, uint16 cid,
            ref uint16 gesture_cid, ref int gesture_dx, ref int gesture_dy)
        {
            if (cid == gesture_cid && gesture_cid != 0) {
                ControlMapping? mapping = this.profile.find(session.device_id, cid);
                RemapAction? gesture_action = null;
                if (mapping != null && mapping.gestures != null) {
                    gesture_action = this.classify_gesture(mapping.gestures, gesture_dx, gesture_dy);
                }
                if (gesture_action != null) {
                    stdout.printf("Gesto %s cid=0x%04X dx=%d dy=%d -> %s\n",
                        session.device_id, cid, gesture_dx, gesture_dy,
                        gesture_action.to_string());
                    this.executor.execute_press(gesture_action);
                    this.executor.execute_release(gesture_action);
                } else if (mapping != null) {
                    this.executor.execute_press(mapping.action);
                    this.executor.execute_release(mapping.action);
                }
                gesture_cid = 0;
                gesture_dx = 0;
                gesture_dy = 0;
                return;
            }
            ControlMapping? mapping = this.profile.find(session.device_id, cid);
            if (mapping != null && mapping.gestures == null) {
                this.executor.execute_release(mapping.action);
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
