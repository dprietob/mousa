using Mousa.Input;

namespace Mousa.Remapping
{

    // Ejecuta las acciones configuradas sobre el dispositivo virtual uinput.
    // Las acciones de botón de ratón mantienen el estado entre press/release;
    // el resto se dispara solo en la pulsación. Serializa con un mutex porque
    // varios hilos de dispositivo pueden ejecutar a la vez.
    public class ActionExecutor : Object
    {

        private UinputInjector injector;
        private Mutex mutex = Mutex();

        public ActionExecutor(UinputInjector injector)
        {
            this.injector = injector;
        }

        public virtual void execute_press(RemapAction action)
        {
            this.mutex.lock();
            switch (action.kind) {
            case RemapActionKind.KEY:
                this.injector.press_key(action.key_code);
                break;
            case RemapActionKind.COMBO:
                this.injector.press_combo(action.combo_codes);
                break;
            case RemapActionKind.MOUSE_BUTTON:
                this.injector.mouse_button_down(action.mouse_button);
                break;
            case RemapActionKind.SCROLL:
                this.injector.scroll(action.scroll_delta, 0);
                break;
            case RemapActionKind.MACRO:
                foreach (uint16 code in action.macro_codes) {
                    this.injector.press_key(code);
                }
                break;
            case RemapActionKind.COMMAND:
                try {
                    Process.spawn_command_line_async(action.command);
                } catch (Error e) {
                    warning("No se pudo lanzar «%s»: %s", action.command, e.message);
                }
                break;
            case RemapActionKind.NONE:
                break;
            }
            this.mutex.unlock();
        }

        public virtual void scroll_horizontal(int delta)
        {
            this.mutex.lock();
            this.injector.scroll(0, delta);
            this.mutex.unlock();
        }

        public virtual void execute_release(RemapAction action)
        {
            this.mutex.lock();
            if (action.kind == RemapActionKind.MOUSE_BUTTON) {
                this.injector.mouse_button_up(action.mouse_button);
            }
            this.mutex.unlock();
        }
    }
}
