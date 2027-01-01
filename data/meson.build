app_id = 'io.github.dprietob.mousa'
datadir = get_option('datadir')

desktop_file = i18n.merge_file(
  input: app_id + '.desktop.in',
  output: app_id + '.desktop',
  type: 'desktop',
  po_dir: '../po',
  install: true,
  install_dir: datadir / 'applications',
)

desktop_file_validate = find_program('desktop-file-validate', required: false)
if desktop_file_validate.found()
  test('validate-desktop', desktop_file_validate,
    args: [desktop_file.full_path()],
    depends: desktop_file,
  )
endif

metainfo_localized = i18n.merge_file(
  input: app_id + '.metainfo.xml.in',
  output: app_id + '.metainfo.xml.localized',
  po_dir: '../po',
)

# msgfmt conserva los atributos translatable, que AppStream no admite.
metainfo_file = custom_target(
  'metainfo',
  input: metainfo_localized,
  output: app_id + '.metainfo.xml',
  command: [find_program('python3'), files('strip-translatable.py'), '@INPUT@', '@OUTPUT@'],
  install: true,
  install_dir: datadir / 'metainfo',
)

appstreamcli = find_program('appstreamcli', required: false)
if appstreamcli.found()
  test('validate-metainfo', appstreamcli,
    args: ['validate', '--no-net', '--explain', metainfo_file.full_path()],
    depends: metainfo_file,
  )
endif

install_data(
  'icons/scalable/apps' / app_id + '.svg',
  install_dir: datadir / 'icons/hicolor/scalable/apps',
)

install_data(
  app_id + '.gschema.xml',
  install_dir: datadir / 'glib-2.0' / 'schemas',
)

# También en la carpeta de compilación, para ejecutar sin instalar.
gnome.compile_schemas(
  build_by_default: true,
  depend_files: files(app_id + '.gschema.xml'),
)
gnome.post_install(
  glib_compile_schemas: true,
  gtk_update_icon_cache: true,
  update_desktop_database: true,
)
