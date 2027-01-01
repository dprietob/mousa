using Mousa.Hidpp;
using Mousa.Devices;

namespace Mousa.Remapping
{

    // Aplica el perfil a un dispositivo conectado y traduce sus eventos a
    // acciones. Vive lo que dura una conexión: al reconectar se crea otro.
    public class DeviceRemapper : Object
    {

        // Acciones por vuelta completa de la rueda del pulgar.
        private const int THUMB_ACTIONS_PER_TURN = 12;
        // Desplazamiento acumulado mínimo (en cuentas del sensor) para
        // considerar que ha habido gesto en vez de una pulsación simple.
        private const int GESTURE_THRESHOLD = 50;

        // Índice de WIRELESS_DEVICE_STATUS, o -1 si no la tiene.
        public int status_idx { get; private set; default = -1; }

        private Hidpp20Client client;
        private string device_id;
        private RemapProfile profile;
        private ActionExecutor executor;

        private int feat_idx = -1;
        private ControlMapping[] applied = {};
        // Rueda del pulgar desviada: índice de su feature (-1 = sin desviar),
        // unidades de giro por acción y giro acumulado.
        private int thumb_idx = -1;
        private int thumb_step = 1;
        private int thumb_rotation = 0;

        private uint16[] pressed = {};
        private uint16 gesture_cid = 0;
        private int gesture_dx = 0;
        private int gesture_dy = 0;

        public DeviceRemapper(Hidpp20Client client, string device_id,
            RemapProfile profile, ActionExecutor executor)
        {
            this.client = client;
            this.device_id = device_id;
            this.profile = profile;
            this.executor = executor;
        }

        // Desvía los controles y aplica los ajustes. Devuelve false si el
        // dispositivo ha dejado de responder y conviene reintentarlo.
        public bool apply()
        {
            this.status_idx = this.client.wireless_status_index();
            ControlMapping[] mappings = this.profile.mappings_for(this.device_id);
            if (mappings.length > 0 && !this.divert(mappings)) {
                return false;
            }
            DeviceSettings? settings = this.profile.find_settings(this.device_id);
            if (settings != null) {
                this.apply_settings(settings);
            }
            return this.client.ping(1500) != null;
        }

        private bool divert(ControlMapping[] mappings)
        {
            this.feat_idx = this.client.reprog4_index();
            if (this.feat_idx < 0) {
                warning("%s: sin acceso a los controles (%s)", this.device_id, this.client.last_error);
                return false;
            }
            // Validar cada cid contra la tabla real del dispositivo.
            ControlInfo[] controls = new ListControlsAction(this.client).execute();
            if (controls.length == 0 || controls.length != this.client.control_count(this.feat_idx)) {
                return false; // tabla a medias: ha dejado de responder
            }
            foreach (ControlMapping mapping in mappings) {
                if (mapping.cid == ControlInfo.CID_THUMB_WHEEL) {
                    if (!this.divert_thumb_wheel()) {
                        return false;
                    }
                    continue;
                }
                ControlInfo? control = null;
                foreach (ControlInfo candidate in controls) {
                    if (candidate.cid == mapping.cid) {
                        control = candidate;
                    }
                }
                if (control == null || !control.has_flag(ControlInfo.FLAG_DIVERTABLE)) {
                    warning("%s: el control 0x%04X no se puede reasignar; se ignora",
                        this.device_id, mapping.cid);
                    continue;
                }
                bool done = this.client.set_diverted(this.feat_idx, mapping.cid, true);
                if (done && mapping.gestures != null) {
                    done = this.client.set_raw_xy(this.feat_idx, mapping.cid, true);
                }
                if (!done) {
                    warning("%s: no se pudo desviar 0x%04X (%s)",
                        this.device_id, mapping.cid, this.client.last_error);
                    return false;
                }
                this.applied += mapping;
            }
            return true;
        }

        private bool divert_thumb_wheel()
        {
            int index = this.client.thumb_wheel_index();
            if (index < 0 && this.client.ping(1500) != null) {
                warning("%s: no tiene rueda horizontal; se ignora", this.device_id);
                return true;
            }
            int resolution = this.client.thumb_wheel_resolution();
            if (resolution <= 0 || !this.client.set_thumb_wheel_diverted(true)) {
                warning("%s: no se pudo desviar la rueda horizontal (%s)",
                    this.device_id, this.client.last_error);
                return false;
            }
            this.thumb_idx = index;
            this.thumb_step = int.max(1, resolution / THUMB_ACTIONS_PER_TURN);
            return true;
        }

        public int applied_count()
        {
            return this.applied.length + (this.thumb_idx >= 0 ? 1 : 0);
        }

        // Comprueba si el dispositivo conserva lo aplicado: al despertar lo
        // mantiene; al apagarse lo pierde.
        public bool is_still_applied()
        {
            if (this.applied.length == 0) {
                return false; // sin nada que consultar: aplicar de nuevo
            }
            uint16 mapped_to;
            int flags = this.client.get_cid_reporting(this.feat_idx, this.applied[0].cid, out mapped_to);
            return flags >= 0 && (flags & ControlInfo.MAPPING_DIVERTED) != 0;
        }

        // Devuelve los controles a su comportamiento de fábrica.
        public void restore()
        {
            this.release_all();
            if (this.applied_count() == 0 || this.client.ping(1000) == null) {
                return; // ausente: al volver ya no tendrá los desvíos
            }
            if (this.thumb_idx >= 0) {
                this.client.set_thumb_wheel_diverted(false);
            }
            foreach (ControlMapping mapping in this.applied) {
                if (mapping.gestures != null) {
                    this.client.set_raw_xy(this.feat_idx, mapping.cid, false);
                }
                this.client.set_diverted(this.feat_idx, mapping.cid, false);
            }
        }

        // Suelta lo que estuviera pulsado: si el dispositivo se va a mitad de
        // una pulsación, nunca llegará el aviso de que se ha soltado.
        public void release_all()
        {
            this.gesture_cid = 0;
            foreach (uint16 cid in this.pressed) {
                this.handle_release(cid);
            }
            this.pressed = {};
            this.thumb_rotation = 0;
        }

        // payload: notificación sin report id ni número de dispositivo.
        public void handle(uint8[] payload)
        {
            if (this.feat_idx < 0) {
                return;
            }
            ControlEvent? ev = Hidpp20Client.parse_event(payload, this.feat_idx, this.thumb_idx);
            if (ev == null) {
                return;
            }
            if (ev.kind == ControlEventKind.THUMB_WHEEL) {
                this.handle_thumb_wheel(ev.rotation);
                return;
            }
            if (ev.kind == ControlEventKind.RAW_XY) {
                if (this.gesture_cid != 0) {
                    this.gesture_dx += ev.dx;
                    this.gesture_dy += ev.dy;
                }
                return;
            }
            // STATE_CHANGED: diferencia entre el conjunto anterior y el nuevo.
            uint16[] previous = this.pressed;
            this.pressed = ev.pressed_cids;
            foreach (uint16 cid in previous) {
                if (!ev.contains(cid)) {
                    this.handle_release(cid);
                }
            }
            foreach (uint16 cid in ev.pressed_cids) {
                if (!(cid in previous)) {
                    this.handle_press(cid);
                }
            }
        }

        private void handle_press(uint16 cid)
        {
            ControlMapping? mapping = this.profile.find(this.device_id, cid);
            if (mapping == null) {
                return;
            }
            if (mapping.gestures != null) {
                this.gesture_cid = cid;
                this.gesture_dx = 0;
                this.gesture_dy = 0;
            } else {
                this.executor.execute_press(mapping.action);
            }
        }

        private void handle_release(uint16 cid)
        {
            ControlMapping? mapping = this.profile.find(this.device_id, cid);
            if (mapping == null) {
                return;
            }
            if (mapping.gestures == null) {
                this.executor.execute_release(mapping.action);
                return;
            }
            if (cid != this.gesture_cid) {
                return;
            }
            this.gesture_cid = 0;
            RemapAction action = this.classify_gesture(
                mapping.gestures, this.gesture_dx, this.gesture_dy) ?? mapping.action;
            this.executor.execute_press(action);
            this.executor.execute_release(action);
        }

        // Lanza una acción por cada paso de giro acumulado. Un sentido sin
        // acción sigue desplazando en horizontal, como de fábrica.
        private void handle_thumb_wheel(int rotation)
        {
            if ((rotation > 0) != (this.thumb_rotation > 0)) {
                this.thumb_rotation = 0; // cambio de sentido
            }
            this.thumb_rotation += rotation;
            ControlMapping? mapping = this.profile.find(this.device_id, ControlInfo.CID_THUMB_WHEEL);
            GestureActions? turns = mapping != null ? mapping.gestures : null;
            while (this.thumb_rotation.abs() >= this.thumb_step) {
                int direction = this.thumb_rotation > 0 ? 1 : -1;
                this.thumb_rotation -= direction * this.thumb_step;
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

        private void apply_settings(DeviceSettings settings)
        {
            Hidpp20Client client = this.client;
            string id = this.device_id;

            if (settings.has_backlight_enabled || settings.backlight_mode >= 0) {
                BacklightInfo? info = client.get_backlight();
                if (info != null) {
                    bool enabled = settings.has_backlight_enabled ? settings.backlight_enabled : info.enabled;
                    int mode = settings.backlight_mode >= 0 ? settings.backlight_mode : info.mode();
                    if (client.set_backlight(enabled, mode)) {
                        message("Ajuste %s: backlight enabled=%s mode=%d",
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
                    message("Ajuste %s: fn_swap=%d", id, settings.fn_swap);
                } else {
                    warning("%s: no se pudo aplicar fn_swap", id);
                }
            }
            if (settings.disable_mask >= 0) {
                if (client.set_disable_mask(settings.disable_mask)) {
                    message("Ajuste %s: disable_mask=0x%02X", id, settings.disable_mask);
                } else {
                    warning("%s: no se pudo aplicar disable_mask", id);
                }
            }
            if (settings.os != "") {
                if (client.set_os_by_name(settings.os)) {
                    message("Ajuste %s: os=%s", id, settings.os);
                } else {
                    warning("%s: SO «%s» no disponible en el dispositivo", id, settings.os);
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
