#!/usr/bin/env python3
"""Validate a freshly assembled app and replace only the previous build output."""
from pathlib import Path
import os
import shutil
import sys


def validate(app, framework):
    app, framework = Path(app), Path(framework)
    if app.is_symlink() or not app.is_dir():
        raise ValueError('App staging must be a real directory')
    root = app.resolve()
    expected = {
        'Contents/Info.plist', 'Contents/MacOS/kclip',
        'Contents/Resources/AppIcon.icns', 'Contents/Resources/Sparkle-LICENSE.txt',
        'Contents/XPCServices/kclip-paste.xpc/Contents/Info.plist',
        'Contents/XPCServices/kclip-paste.xpc/Contents/MacOS/kclip-paste',
    }
    prefix = 'Contents/Frameworks/Sparkle.framework'
    expected.add(prefix)
    expected.update(prefix + '/' + str(p.relative_to(framework)) for p in framework.rglob('*'))
    for name in list(expected):
        expected.update(str(p) for p in Path(name).parents if str(p) != '.')
    actual = {str(p.relative_to(app)) for p in app.rglob('*')}
    if actual != expected:
        raise ValueError(f'Unexpected bundle inventory: extra={sorted(actual-expected)}, missing={sorted(expected-actual)}')
    for path in app.rglob('*'):
        if path.is_symlink():
            if path.readlink().is_absolute() or not path.resolve(strict=True).is_relative_to(root):
                raise ValueError('Bundle symlink escapes staging: ' + str(path.relative_to(app)))
        elif not (path.is_file() or path.is_dir()):
            raise ValueError('Unsupported bundle object: ' + str(path.relative_to(app)))


def publish(app, destination):
    app, destination = Path(app), Path(destination)
    if app.is_symlink() or not app.is_dir():
        raise ValueError('App staging must be a real directory')
    if destination.is_symlink() or (destination.exists() and not destination.is_dir()):
        raise ValueError('Refusing to replace an unsafe build output')
    backup = app.parent / 'previous-build.app'
    if backup.exists() or backup.is_symlink():
        raise ValueError('Unexpected staging backup')
    had_previous = destination.exists()
    if had_previous:
        os.rename(destination, backup)
    try:
        os.rename(app, destination)
    except BaseException:
        if had_previous:
            os.rename(backup, destination)
        raise
    if had_previous:
        shutil.rmtree(backup)


if __name__ == '__main__':
    try:
        if sys.argv[1] == 'validate': validate(*sys.argv[2:])
        elif sys.argv[1] == 'publish': publish(*sys.argv[2:])
        else: raise ValueError('Unknown staging action')
    except (ValueError, OSError) as error:
        sys.exit(str(error))
