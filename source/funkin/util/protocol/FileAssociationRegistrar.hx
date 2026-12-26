package funkin.util.protocol;

import funkin.util.FileUtil.FileWriteMode;
import funkin.util.file.FunkinFileType;
import haxe.io.Path;

/**
 * Helpers for registering the game as a handler for its own file types, so they can be opened from the OS.
 */
@:nullSafety
class FileAssociationRegistrar
{
  /**
   * The file name of the desktop entry we write on Linux.
   */
  static inline final LINUX_DESKTOP_FILE:String = 'funkin-file-handler.desktop';

  /**
   * The file name of the MIME package we write on Linux, which maps the extensions to MIME types.
   */
  static inline final LINUX_MIME_PACKAGE_FILE:String = 'funkin-files.xml';

  /**
   * Whether this platform can register file types at all.
   */
  public static function isSupported():Bool
  {
    #if (FEATURE_FILE_ASSOCIATIONS && (windows || linux || macos) && !mobile)
    return true;
    #else
    return false;
    #end
  }

  /**
   * Whether every file type is currently pointed at this executable.
   */
  public static function isRegistered():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_FILE_ASSOCIATIONS
    try
    {
      #if (windows && cpp)
      final exePath:String = ProtocolRegistrar.getExecutablePath();
      for (type in FunkinFileType.ALL)
      {
        if (!funkin.external.windows.WinAPI.isFileTypeRegistered(type.extension, type.programId, exePath)) return false;
      }
      return true;
      #elseif (macos && cpp)
      for (type in FunkinFileType.ALL)
      {
        if (!funkin.external.apple.FileTypeExtern.isRegistered(type.extension)) return false;
      }
      return true;
      #elseif linux
      final desktopPath:Null<String> = getLinuxDesktopEntryPath();
      final mimePath:Null<String> = getLinuxMimePackagePath();
      if (desktopPath == null || mimePath == null) return false;
      if (!FileUtil.fileExists(desktopPath) || !FileUtil.fileExists(mimePath)) return false;
      if (FileUtil.readStringFromPath(desktopPath).indexOf(ProtocolRegistrar.getExecutablePath()) == -1) return false;
      return hasLinuxMimeAssociations();
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to check file association registration: ${e}');
    }
    #end

    return false;
  }

  /**
   * Claims every file type for this executable.
   *
   * @return Whether every file type belongs to us once the call returns.
   */
  public static function register():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_FILE_ASSOCIATIONS
    try
    {
      #if (windows && cpp)
      final exePath:String = ProtocolRegistrar.getExecutablePath();
      var registered:Bool = true;
      for (type in FunkinFileType.ALL)
      {
        if (!funkin.external.windows.WinAPI.registerFileType(type.extension, type.programId, type.description, exePath)) registered = false;
      }
      return registered;
      #elseif (macos && cpp)
      var registered:Bool = true;
      for (type in FunkinFileType.ALL)
      {
        if (!funkin.external.apple.FileTypeExtern.register(type.extension)) registered = false;
      }
      return registered;
      #elseif linux
      return registerLinux();
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to register file associations: ${e}');
    }
    #end

    return false;
  }

  /**
   * Releases every file type.
   *
   * @return Whether the file types are no longer ours once the call returns.
   */
  public static function unregister():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_FILE_ASSOCIATIONS
    try
    {
      #if (windows && cpp)
      var unregistered:Bool = true;
      for (type in FunkinFileType.ALL)
      {
        if (!funkin.external.windows.WinAPI.unregisterFileType(type.extension, type.programId)) unregistered = false;
      }
      return unregistered;
      #elseif linux
      for (path in [getLinuxDesktopEntryPath(), getLinuxMimePackagePath()])
      {
        if (path != null && FileUtil.fileExists(path)) FileUtil.deleteFile(path);
      }
      updateLinuxMimeApps(true);
      refreshLinuxDatabases();
      return true;
      #elseif macos
      return false;
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to unregister file associations: ${e}');
    }
    #end

    return false;
  }

  #if linux
  static function getLinuxDesktopEntryPath():Null<String>
  {
    final dataHome:Null<String> = ProtocolRegistrar.getLinuxDataHome();
    if (dataHome == null) return null;

    return Path.join([dataHome, 'applications', LINUX_DESKTOP_FILE]);
  }

  static function getLinuxMimePackagePath():Null<String>
  {
    final dataHome:Null<String> = ProtocolRegistrar.getLinuxDataHome();
    if (dataHome == null) return null;

    return Path.join([dataHome, 'mime', 'packages', LINUX_MIME_PACKAGE_FILE]);
  }

  static function registerLinux():Bool
  {
    final desktopPath:Null<String> = getLinuxDesktopEntryPath();
    final mimePath:Null<String> = getLinuxMimePackagePath();
    if (desktopPath == null || mimePath == null)
    {
      trace('Could not resolve a data directory to write the file associations to.');
      return false;
    }

    final mimeLines:Array<String> = [
      '<?xml version="1.0" encoding="UTF-8"?>',
      '<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">'
    ];
    for (type in FunkinFileType.ALL)
    {
      mimeLines.push('  <mime-type type="${type.mimeType}">');
      mimeLines.push('    <comment>${StringTools.htmlEscape(type.description)}</comment>');
      mimeLines.push('    <sub-class-of type="application/zip"/>');
      mimeLines.push('    <glob pattern="${type.pattern}"/>');
      mimeLines.push('  </mime-type>');
    }
    mimeLines.push('</mime-info>');
    mimeLines.push('');

    FileUtil.createDirIfNotExists(Path.directory(mimePath));
    FileUtil.writeStringToPath(mimePath, mimeLines.join('\n'), Force);

    final executablePath:String = ProtocolRegistrar.getExecutablePath();
    final entry:String = [
      '[Desktop Entry]',
      'Type=Application',
      'Name=Friday Night Funkin\'',
      'Exec="${executablePath}" %f',
      'Path="${Path.directory(executablePath)}"',
      'Terminal=false',
      'NoDisplay=true',
      'MimeType=${[for (type in FunkinFileType.ALL) type.mimeType].join(';')};',
      ''
    ].join('\n');

    FileUtil.createDirIfNotExists(Path.directory(desktopPath));
    FileUtil.writeStringToPath(desktopPath, entry, Force);

    refreshLinuxDatabases();

    // xdg-mime is part of xdg-utils, which is installed by default on most distros.
    Sys.command('xdg-mime', ['default', LINUX_DESKTOP_FILE].concat([for (type in FunkinFileType.ALL) type.mimeType]));

    updateLinuxMimeApps(false);

    return isRegistered();
  }

  static function refreshLinuxDatabases():Void
  {
    ProtocolRegistrar.refreshLinuxDesktopDatabase();

    final dataHome:Null<String> = ProtocolRegistrar.getLinuxDataHome();
    if (dataHome == null) return;

    // Not every distro ships shared-mime-info's tools, so a failure here is not fatal.
    Sys.command('update-mime-database', [Path.join([dataHome, 'mime'])]);
  }

  static function getLinuxMimeEntry(type:FunkinFileType):String
  {
    return '${type.mimeType}=${LINUX_DESKTOP_FILE}';
  }

  static function hasLinuxMimeAssociations():Bool
  {
    final path:Null<String> = ProtocolRegistrar.getLinuxMimeAppsPath();
    if (path == null || !FileUtil.fileExists(path)) return false;

    final content:String = FileUtil.readStringFromPath(path);
    for (type in FunkinFileType.ALL)
    {
      if (content.indexOf(getLinuxMimeEntry(type)) == -1) return false;
    }
    return true;
  }

  /**
   * Adds or removes our file type associations in mimeapps.list.
   */
  static function updateLinuxMimeApps(remove:Bool):Void
  {
    final path:Null<String> = ProtocolRegistrar.getLinuxMimeAppsPath();
    if (path == null) return;

    final keys:Array<String> = [for (type in FunkinFileType.ALL) '${type.mimeType}='];
    final lines:Array<String> = FileUtil.fileExists(path) ? FileUtil.readStringFromPath(path).split('\n') : [];

    final kept:Array<String> = [];
    for (line in lines)
    {
      final trimmed:String = StringTools.ltrim(line);
      if (keys.exists(key -> StringTools.startsWith(trimmed, key))) continue;

      kept.push(line);
    }

    if (!remove)
    {
      for (type in FunkinFileType.ALL)
      {
        ProtocolRegistrar.insertUnderSection(kept, '[Default Applications]', getLinuxMimeEntry(type));
        ProtocolRegistrar.insertUnderSection(kept, '[Added Associations]', '${getLinuxMimeEntry(type)};');
      }
    }

    FileUtil.createDirIfNotExists(Path.directory(path));
    FileUtil.writeStringToPath(path, kept.join('\n'), Force);
  }
  #end
}
