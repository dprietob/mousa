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

        private enum ControlState
        {
            NATIVE,
            DIVERTED,
            RAW_XY, // desviado y con el movimiento, para gestos
        }

        private class Control
        {
            public uint16 cid;
            public ControlState state = ControlState.NATIVE;
        }

        // Última aplicación indicada con use_app.
        public string app { get; private set; default = ""; }

        // Índice de WIRELESS_DEVICE_STATUS, o -1 si no la tiene.
        public int status_idx { get; private set; default = -1; }

        private Hidpp20Client client;
        private string device_id;
        private RemapProfile profile;
        private ActionExecutor executor;

        private int feat_idx = -1;
        // Controles que usa algún perfil y las acciones del que está en uso.
        private Control[] controls = {};
        private ControlMapping[] mappings = {};
        private AppProfile? app_profile = null;
        private bool ready = false;
        // Rueda del pulgar: índice de su feature (-1 = no se usa), unidades de giro por acción y giro acumulado.
        private int thumb_idx = -1;
        private bool thumb_diverted = false;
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
        public bool apply(string app)
        {
            this.status_idx = this.client.wireless_status_index();
            uint16[] cids = this.profile.configured_cids(this.device_id);
            if (cids.length > 0 && !this.prepare(cids)) {
                return false;
            }
            if (!this.use_app(app)) {
                return false;
            }
            DeviceSettings? settings = this.profile.find_settings(this.device_id);
            if (settings != null) {
                this.apply_settings(settings);
            }
            return this.client.ping(1500) != null;
        }

        // Averigua el estado de los controles que usa algún perfil,
        // validándolos contra la tabla real del dispositivo.
        private bool prepare(uint16[] cids)
        {
            this.feat_idx = this.client.reprog4_index();
            if (this.feat_idx < 0) {
                warning("%s: cannot access the controls (%s)", this.device_id, this.client.last_error);
                return false;
            }
            ControlInfo[] table = new ListControlsAction(this.client).execute();
            if (table.length == 0 || table.length != this.client.control_count(this.feat_idx)) {
                return false; // tabla a medias: ha dejado de responder
            }
            foreach (uint16 cid in cids) {
                if (cid == ControlInfo.CID_THUMB_WHEEL) {
                    if (!this.prepare_thumb_wheel()) {
                        return false;
                    }
                    continue;
                }
                bool divertable = false;
                foreach (ControlInfo candidate in table) {
                    if (candidate.cid == cid) {
                        divertable = candidate.has_flag(ControlInfo.FLAG_DIVERTABLE);
                    }
                }
                if (!divertable) {
                    warning("%s: control 0x%04X cannot be reassigned; ignored",
                        this.device_id, cid);
                    continue;
                }
                // Puede quedar algún desvío de antes de la reconexión.
                uint16 mapped_to;
                int flags = this.client.get_cid_reporting(this.feat_idx, cid, out mapped_to);
                if (flags < 0) {
                    return false;
                }
                var control = new Control();
                control.cid = cid;
                if ((flags & ControlInfo.MAPPING_RAW_XY) != 0) {
                    control.state = ControlState.RAW_XY;
                } else if ((flags & ControlInfo.MAPPING_DIVERTED) != 0) {
                    control.state = ControlState.DIVERTED;
                }
                this.controls += control;
            }
            return true;
        }

        private bool prepare_thumb_wheel()
        {
            int index = this.client.thumb_wheel_index();
            if (index < 0 && this.client.ping(1500) != null) {
                warning("%s: has no horizontal wheel; ignored", this.device_id);
                return true;
            }
            int resolution = this.client.thumb_wheel_resolution();
            if (resolution <= 0 || !this.client.set_thumb_wheel_diverted(false)) {
                warning("%s: could not prepare the horizontal wheel (%s)",
                    this.device_id, this.client.last_error);
                return false;
            }
            this.thumb_idx = index;
            this.thumb_step = int.max(1, resolution / THUMB_ACTIONS_PER_TURN);
            return true;
        }

        // Cambia al perfil de una aplicación. Solo escribe en el dispositivo
        // si cambia qué controles están desviados. No debe llamarse con algo
        // pulsado: se soltaría con la acción del otro perfil.
        public bool use_app(string app)
        {
            AppProfile? next = this.profile.app_profile_for(this.device_id, app);
            bool same = this.ready && next == this.app_profile;
            this.app = app;
            if (same) {
                return true;
            }
            this.app_profile = next;
            this.mappings = next != null ? next.mappings : this.profile.mappings_for(this.device_id);
            this.thumb_rotation = 0;
            foreach (Control control in this.controls) {
                ControlMapping? mapping = this.find(control.cid);
                ControlState wanted = mapping == null ? ControlState.NATIVE
                    : mapping.gestures != null ? ControlState.RAW_XY : ControlState.DIVERTED;
                if (!this.set_state(control, wanted)) {
                    warning("%s: could not configure 0x%04X (%s)",
                        this.device_id, control.cid, this.client.last_error);
                    return false;
                }
            }
            bool thumb = this.thumb_idx >= 0 && this.find(ControlInfo.CID_THUMB_WHEEL) != null;
            if (thumb != this.thumb_diverted) {
                if (!this.client.set_thumb_wheel_diverted(thumb)) {
                    warning("%s: could not configure the horizontal wheel (%s)",
                        this.device_id, this.client.last_error);
                    return false;
                }
                this.thumb_diverted = thumb;
            }
            this.ready = true;
            return true;
        }

        private bool set_state(Control control, ControlState wanted)
        {
            if (control.state == wanted) {
                return true;
            }
            if (control.state == ControlState.RAW_XY
                && !this.client.set_raw_xy(this.feat_idx, control.cid, false)) {
                return false;
            }
            if (!this.client.set_diverted(this.feat_idx, control.cid, wanted != ControlState.NATIVE)) {
                return false;
            }
            if (wanted == ControlState.RAW_XY
                && !this.client.set_raw_xy(this.feat_idx, control.cid, true)) {
                return false;
            }
            control.state = wanted;
            return true;
        }

        public bool is_busy()
        {
            return this.pressed.length > 0;
        }

        public string profile_name()
        {
            return this.app_profile != null ? this.app_profile.name : "general";
        }

        public int applied_count()
        {
            int count = this.thumb_diverted ? 1 : 0;
            foreach (Control control in this.controls) {
                if (control.state != ControlState.NATIVE) {
                    count++;
                }
            }
            return count;
        }

        private ControlMapping? find(uint16 cid)
        {
            foreach (ControlMapping mapping in this.mappings) {
                if (mapping.cid == cid) {
                    return mapping;
                }
            }
            return null;
        }

        // Comprueba si el dispositivo conserva lo aplicado: al despertar lo
        // mantiene; al apagarse lo pierde.
        public bool is_still_applied()
        {
            foreach (Control control in this.controls) {
                if (control.state != ControlState.NATIVE) {
                    uint16 mapped_to;
                    int flags = this.client.get_cid_reporting(this.feat_idx, control.cid, out mapped_to);
                    return flags >= 0 && (flags & ControlInfo.MAPPING_DIVERTED) != 0;
                }
            }
            return false; // sin nada que consultar: aplicar de nuevo
        }

        // Devuelve los controles a su comportamiento de fábrica.
        public void restore()
        {
            this.release_all();
            if (this.applied_count() == 0 || this.client.ping(1000) == null) {
                return; // ausente: al volver ya no tendrá los desvíos
            }
            if (this.thumb_diverted) {
                this.client.set_thumb_wheel_diverted(false);
                this.thumb_diverted = false;
            }
            foreach (Control control in this.controls) {
                this.set_state(control, ControlState.NATIVE);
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
                if (this.thumb_diverted) {
                    this.handle_thumb_wheel(ev.rotation);
                }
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
            ControlMapping? mapping = this.find(cid);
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
            ControlMapping? mapping = this.find(cid);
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
            ControlMapping? mapping = this.find(ControlInfo.CID_THUMB_WHEEL);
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
                        message("%s: backlight enabled=%s mode=%d",
                            id, enabled.to_string(), mode);
                    } else {
                        warning("%s: could not apply backlight", id);
                    }
                }
            }
            if (settings.backlight_level >= 0) {
                if (!client.set_backlight_level((uint8) settings.backlight_level)) {
                    warning("%s: could not apply backlight_level", id);
                }
            }
            if (settings.fn_swap >= 0) {
                if (client.set_fn_swap(settings.fn_swap == 1)) {
                    message("%s: fn_swap=%d", id, settings.fn_swap);
                } else {
                    warning("%s: could not apply fn_swap", id);
                }
            }
            if (settings.disable_mask >= 0) {
                if (client.set_disable_mask(settings.disable_mask)) {
                    message("%s: disable_mask=0x%02X", id, settings.disable_mask);
                } else {
                    warning("%s: could not apply disable_mask", id);
                }
            }
            if (settings.os != "") {
                if (client.set_os_by_name(settings.os)) {
                    message("%s: os=%s", id, settings.os);
                } else {
                    warning("%s: the device has no “%s” layout", id, settings.os);
                }
            }
            if (settings.dpi > 0 && !client.set_dpi(settings.dpi)) {
                warning("%s: could not apply dpi", id);
            }
            if (settings.wheel_mode >= 0 || settings.wheel_threshold >= 0) {
                WheelInfo? wheel = client.get_wheel();
                if (wheel == null || !client.set_wheel(
                    settings.wheel_mode >= 0 ? (WheelMode) settings.wheel_mode : wheel.mode,
                    settings.wheel_threshold >= 0 ? settings.wheel_threshold : wheel.threshold)) {
                    warning("%s: could not apply the wheel mode", id);
                }
            }
            if (settings.wheel_inverted >= 0
                && !client.set_wheel_inverted(settings.wheel_inverted == 1)) {
                warning("%s: could not reverse the wheel", id);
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
