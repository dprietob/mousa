import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Shell from 'gi://Shell';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const NAME = 'io.github.dprietob.mousa.Focus';
const PATH = '/io/github/dprietob/mousa/Focus';
const INTERFACE = `
<node>
  <interface name="${NAME}">
    <property name="FocusedApp" type="s" access="read"/>
  </interface>
</node>`;

export default class MousaExtension extends Extension {
    enable() {
        this._app = this._currentApp();
        this._object = Gio.DBusExportedObject.wrapJSObject(INTERFACE, this);
        this._object.export(Gio.DBus.session, PATH);
        this._owner = Gio.bus_own_name_on_connection(
            Gio.DBus.session, NAME, Gio.BusNameOwnerFlags.NONE, null, null);
        Shell.WindowTracker.get_default().connectObject('notify::focus-app', () => {
            const app = this._currentApp();
            if (app !== this._app) {
                this._app = app;
                this._object.emit_property_changed('FocusedApp', new GLib.Variant('s', app));
            }
        }, this);
    }

    disable() {
        Shell.WindowTracker.get_default().disconnectObject(this);
        Gio.bus_unown_name(this._owner);
        this._owner = 0;
        this._object.unexport();
        this._object = null;
        this._app = '';
    }

    // Identificador .desktop de la aplicación, o '' si no hay ninguna.
    _currentApp() {
        const app = Shell.WindowTracker.get_default().focus_app;
        return app && !app.is_window_backed() ? app.get_id() : '';
    }

    get FocusedApp() {
        return this._app;
    }
}
