namespace LogiLinux.Input
{

    // Crea un teclado+ratón virtuales con /dev/uinput y emite eventos.
    // Es la vía válida bajo Wayland para injectar teclas y botones: el
    // compositor los ve como hardware real (sin X11/XTest).
    public class UinputInjector : Object
    {

        private int fd = -1;
        public bool created { get; private set; default = false; }

        public UinputInjector()
        {
        }

        ~UinputInjector()
        {
            this.destroy();
        }

        public void create(string name) throws Error
        {
            this.fd = Posix.open("/dev/uinput", Posix.O_WRONLY | Posix.O_NONBLOCK);
            if (this.fd < 0) {
                throw new FileError.FAILED(
                    "No se pudo abrir /dev/uinput (errno %d). Revisa la regla udev/tmpfiles del grupo «input»."
                        .printf(Posix.errno));
            }

            this.set_bit(Linux.UserspaceInput.UI_SET_EVBIT, Linux.Input.EV_KEY);
            this.set_bit(Linux.UserspaceInput.UI_SET_EVBIT, Linux.Input.EV_REL);
            // Todas las teclas/botones (los BTN_* comparten el rango KEY_*).
            for (int code = 1; code <= 0x2FF; code++) {
                this.set_bit(Linux.UserspaceInput.UI_SET_KEYBIT, code);
            }
            this.set_bit(Linux.UserspaceInput.UI_SET_RELBIT, Linux.Input.REL_X);
            this.set_bit(Linux.UserspaceInput.UI_SET_RELBIT, Linux.Input.REL_Y);
            this.set_bit(Linux.UserspaceInput.UI_SET_RELBIT, Linux.Input.REL_WHEEL);
            this.set_bit(Linux.UserspaceInput.UI_SET_RELBIT, Linux.Input.REL_HWHEEL);

            Linux.UserspaceInput.UserSetup setup = {};
            for (int i = 0; i < 80; i++) {
                setup.name[i] = 0;
            }
            for (int i = 0; i < name.length && i < 79; i++) {
                setup.name[i] = (char) name[i];
            }
            setup.id.bustype = (uint16) Linux.Input.BUS_USB;
            setup.id.vendor = 0x046D;
            setup.id.product = 0x0001;
            setup.id.version = 1;

            if (Posix.ioctl(this.fd, Linux.UserspaceInput.UI_DEV_SETUP, &setup) < 0) {
                throw new FileError.FAILED("UI_DEV_SETUP falló (errno %d)." .printf(Posix.errno));
            }
            if (Posix.ioctl(this.fd, Linux.UserspaceInput.UI_DEV_CREATE) < 0) {
                throw new FileError.FAILED("UI_DEV_CREATE falló (errno %d)." .printf(Posix.errno));
            }
            this.created = true;
        }

        public void destroy()
        {
            if (this.fd >= 0 && this.created) {
                Posix.ioctl(this.fd, Linux.UserspaceInput.UI_DEV_DESTROY);
                this.created = false;
            }
            if (this.fd >= 0) {
                Posix.close(this.fd);
                this.fd = -1;
            }
        }

        private void set_bit(int request, int code)
        {
            Posix.ioctl(this.fd, request, code);
        }

        // struct input_event en x86_64: timeval(16) + type u16 + code u16 + value s32.
        private void emit(uint16 type, uint16 code, int32 value)
        {
            uint8[] ev = new uint8[24];
            ev[16] = (uint8) type;
            ev[17] = (uint8) (type >> 8);
            ev[18] = (uint8) code;
            ev[19] = (uint8) (code >> 8);
            uint32 v = (uint32) value;
            ev[20] = (uint8) v;
            ev[21] = (uint8) (v >> 8);
            ev[22] = (uint8) (v >> 16);
            ev[23] = (uint8) (v >> 24);
            Posix.write(this.fd, ev, (size_t) 24);
        }

        public void sync()
        {
            this.emit((uint16) Linux.Input.EV_SYN, (uint16) Linux.Input.SYN_REPORT, 0);
        }

        public void key_down(uint16 code)
        {
            this.emit((uint16) Linux.Input.EV_KEY, code, 1);
            this.sync();
        }

        public void key_up(uint16 code)
        {
            this.emit((uint16) Linux.Input.EV_KEY, code, 0);
            this.sync();
        }

        public void press_key(uint16 code)
        {
            this.key_down(code);
            this.key_up(code);
        }

        // Pulsa una combinación (p. ej. Ctrl+C) y la suelta.
        public void press_combo(uint16[] codes)
        {
            foreach (uint16 code in codes) {
                this.emit((uint16) Linux.Input.EV_KEY, code, 1);
            }
            this.sync();
            for (int i = codes.length - 1; i >= 0; i--) {
                this.emit((uint16) Linux.Input.EV_KEY, codes[i], 0);
            }
            this.sync();
        }

        public void mouse_button_down(uint16 code)
        {
            this.key_down(code);
        }

        public void mouse_button_up(uint16 code)
        {
            this.key_up(code);
        }

        public void move(int32 dx, int32 dy)
        {
            if (dx != 0) {
                this.emit((uint16) Linux.Input.EV_REL, (uint16) Linux.Input.REL_X, dx);
            }
            if (dy != 0) {
                this.emit((uint16) Linux.Input.EV_REL, (uint16) Linux.Input.REL_Y, dy);
            }
            this.sync();
        }

        public void scroll(int32 wheel, int32 hwheel)
        {
            if (wheel != 0) {
                this.emit((uint16) Linux.Input.EV_REL, (uint16) Linux.Input.REL_WHEEL, wheel);
            }
            if (hwheel != 0) {
                this.emit((uint16) Linux.Input.EV_REL, (uint16) Linux.Input.REL_HWHEEL, hwheel);
            }
            this.sync();
        }
    }
}
