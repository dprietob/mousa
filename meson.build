project(
  'mousa',
  ['vala', 'c'],
  version: '0.1.0',
  meson_version: '>= 0.62.0',
  default_options: ['warning_level=2'],
)

gnome = import('gnome')
i18n = import('i18n')

config_data = configuration_data()
config_data.set_quoted('CONFIG_APP_ID', 'io.github.dprietob.mousa')
config_data.set_quoted('CONFIG_GETTEXT_PACKAGE', meson.project_name())
config_data.set_quoted('CONFIG_LOCALEDIR', get_option('prefix') / get_option('localedir'))
config_data.set_quoted('CONFIG_VERSION', meson.project_version())
configure_file(output: 'config.h', configuration: config_data)

add_project_arguments(
  '-DGETTEXT_PACKAGE="@0@"'.format(meson.project_name()),
  '-I' + meson.current_build_dir(),
  language: 'c',
)

subdir('data')
subdir('po')

# Fuentes compartidas por la GUI y la herramienta de sondeo, organizadas por
# módulos como en el resto de proyectos: cada módulo tiene models/ (datos),
# services/ (lógica sin estado), actions/, controllers/ y ui/.
shared_sources = files(
  'src/modules/Hidpp/models/FeatureEntry.vala',
  'src/modules/Hidpp/models/ControlInfo.vala',
  'src/modules/Hidpp/models/ControlEvent.vala',
  'src/modules/Hidpp/models/BacklightInfo.vala',
  'src/modules/Hidpp/models/OsDescriptor.vala',
  'src/modules/Hidpp/models/HostInfo.vala',
  'src/modules/Hidpp/models/WheelInfo.vala',
  'src/modules/Hidpp/models/DpiRange.vala',
  'src/modules/Hidpp/services/HidppTransport.vala',
  'src/modules/Hidpp/services/Hidpp20Client.vala',
  'src/modules/Hidpp/services/NotificationBuffer.vala',
  'src/modules/Hidpp/services/ReceiverClient.vala',
  'src/modules/Devices/models/HidNode.vala',
  'src/modules/Devices/models/DeviceSession.vala',
  'src/modules/Devices/models/DeviceSettings.vala',
  'src/modules/Devices/models/DeviceKind.vala',
  'src/modules/Devices/models/DeviceInfo.vala',
  'src/modules/Devices/services/DeviceDiscovery.vala',
  'src/modules/Devices/services/DeviceConnector.vala',
  'src/modules/Devices/services/ControlNames.vala',
  'src/modules/Input/services/UinputInjector.vala',
  'src/modules/Focus/services/FocusWatcher.vala',
  'src/modules/Remapping/models/RemapAction.vala',
  'src/modules/Remapping/models/GestureActions.vala',
  'src/modules/Remapping/models/ControlMapping.vala',
  'src/modules/Remapping/models/AppProfile.vala',
  'src/modules/Remapping/models/RemapProfile.vala',
  'src/modules/Remapping/services/KeyCodeNames.vala',
  'src/modules/Remapping/services/ActionExecutor.vala',
  'src/modules/Remapping/actions/ListControlsAction.vala',
  'src/modules/Remapping/actions/SetDiversionAction.vala',
  'src/modules/Remapping/actions/RemapControlAction.vala',
  'src/modules/Remapping/controllers/DeviceRemapper.vala',
  'src/modules/Remapping/controllers/NodeWorker.vala',
  'src/modules/Remapping/controllers/RemapDaemonController.vala',
)

gui_sources = shared_sources + files(
  'src/Main.vala',
  'src/Window.vala',
  'src/modules/Devices/controllers/DevicesController.vala',
  'src/modules/Devices/models/DeviceDefinition.vala',
  'src/modules/Devices/services/DeviceCatalog.vala',
  'src/modules/Devices/services/HostLabels.vala',
  'src/modules/Devices/ui/DeviceDiagram.vala',
  'src/modules/Devices/ui/DeviceHeader.vala',
  'src/modules/Devices/ui/SettingsPanel.vala',
  'src/modules/Remapping/models/ActionPreset.vala',
  'src/modules/Remapping/models/RotationPreset.vala',
  'src/modules/Remapping/services/ActionLabels.vala',
  'src/modules/Remapping/services/AppNames.vala',
  'src/modules/Remapping/services/DaemonService.vala',
  'src/modules/Remapping/services/ProfileStore.vala',
  'src/modules/Remapping/controllers/ProfileController.vala',
  'src/modules/Remapping/ui/ActionEditor.vala',
  'src/modules/Remapping/ui/GestureEditor.vala',
  'src/modules/Remapping/ui/PresetList.vala',
  'src/modules/Remapping/ui/ActionPanel.vala',
  'src/modules/Remapping/ui/ControlGrid.vala',
  'src/modules/Remapping/ui/ProfileBar.vala',
  'src/modules/Remapping/ui/AppChooser.vala',
)

probe_sources = shared_sources + files(
  'src/ProbeMain.vala',
)

glib_dep = dependency('glib-2.0', version: '>= 2.76')
gobject_dep = dependency('gobject-2.0', version: '>= 2.76')
gio_dep = dependency('gio-2.0', version: '>= 2.76')
json_dep = dependency('json-glib-1.0')
gtk4_dep = dependency('gtk4', version: '>= 4.12')
adw_dep = dependency('libadwaita-1', version: '>= 1.7')

# DeviceDiagram usa funciones de libm
m_dep = meson.get_compiler('c').find_library('m', required: false)

vala_args = [
  '--pkg=posix',
  '--pkg=linux',
  '--enable-experimental',
]

# Estilos y definiciones de dispositivos incluidos en el binario de la GUI
gui_resources = gnome.compile_resources(
  'mousa-resources',
  'data/mousa.gresource.xml',
  source_dir: 'data',
)

# GUI principal (GTK4 + libadwaita)
executable(
  'mousa',
  gui_sources + gui_resources,
  files('src/Config.vapi'),
  dependencies: [glib_dep, gobject_dep, gio_dep, json_dep, gtk4_dep, adw_dep, m_dep],
  vala_args: vala_args,
  install: true,
)

# Herramienta de sondeo / diagnóstico HID++ (sin GUI)
executable(
  'mousa-probe',
  probe_sources,
  dependencies: [glib_dep, gobject_dep, gio_dep, json_dep],
  vala_args: vala_args,
  install: true,
)

# Daemon de remapeo (segundo plano, pensado para systemd --user)
executable(
  'mousa-daemon',
  shared_sources + files('src/DaemonMain.vala'),
  dependencies: [glib_dep, gobject_dep, gio_dep, json_dep],
  vala_args: vala_args,
  install: true,
)

# Pruebas sin hardware (meson test -C build)
test('reconexion', executable(
  'reconnect-test',
  shared_sources + files('tests/ReconnectTest.vala'),
  dependencies: [glib_dep, gobject_dep, gio_dep, json_dep],
  vala_args: vala_args,
))

configure_file(
  input: 'packaging/mousa.service.in',
  output: 'mousa.service',
  configuration: { 'bindir': get_option('prefix') / get_option('bindir') },
  install_dir: get_option('prefix') / 'lib' / 'systemd' / 'user',
)

# Extensión de GNOME Shell para los perfiles por aplicación
install_subdir(
  'packaging/gnome-extension/mousa@io.github.dprietob.mousa',
  install_dir: get_option('prefix') / get_option('datadir') / 'gnome-shell' / 'extensions',
)

# Integración con el sistema: permisos sobre hidraw/uinput y carga del
# módulo uinput al arrancar (ver packaging/).
if get_option('system_files')
  install_data(
    'packaging/70-mousa.rules',
    install_dir: '/usr/lib/udev/rules.d',
  )
  install_data(
    'packaging/mousa-uinput.conf',
    install_dir: '/usr/lib/modules-load.d',
  )
endif
