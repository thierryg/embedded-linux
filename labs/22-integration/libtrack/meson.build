# meson.build - builds libtrack.so.1, its header and its pkg-config file.
project('track', 'c', version: '1.2.0', default_options: ['warning_level=2'])

datadir = get_option('prefix') / get_option('datadir') / 'track'
lib = shared_library('track', 'track.c',
    c_args: ['-DDATADIR="@0@"'.format(datadir)],
    version: '1.2.0', soversion: '1',        # file libtrack.so.1.2.0, SONAME libtrack.so.1
    install: true)
install_headers('track.h')
import('pkgconfig').generate(lib, description: 'Names of music tracks')
