package funkin.util;

import haxe.zip.Entry;
import lime.utils.Bytes;
import lime.ui.FileDialog;
import openfl.Lib;
import openfl.net.FileFilter;
import haxe.io.Path;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import funkin.util.file.FunkinFileType;

using StringTools;

/**
 * Utilities for reading and writing files on various platforms.
 */
@:nullSafety
@:noPatch
class FileUtil
{
  /**
   * File filter for Friday Night Funkin' chart files.
   */
  public static final FILE_FILTER_FNFC:FileFilter = makeFileFilter(FunkinFileType.CHART);

  /**
   * File filter for Friday Night Funkin' stage files.
   */
  public static final FILE_FILTER_FNFS:FileFilter = makeFileFilter(FunkinFileType.STAGE);

  /**
   * File filter for Friday Night Funkin' character files.
   */
  public static final FILE_FILTER_FNFCHAR:FileFilter = makeFileFilter(FunkinFileType.CHARACTER);

  /**
   * File filter for Friday Night Funkin' mod archives.
   */
  public static final FILE_FILTER_FNFMOD:FileFilter = makeFileFilter(FunkinFileType.MOD);

  /**
   * A file filter for one of the game's own file types.
   */
  public static function makeFileFilter(type:FunkinFileType):FileFilter
  {
    return new FileFilter(type.description, type.pattern);
  }

  /**
   * File filter for JSON data files.
   */
  public static final FILE_FILTER_JSON:FileFilter = new FileFilter('JSON Data File', '*.json');

  /**
   * File filter for plain text files.
   */
  public static final FILE_FILTER_TXT:FileFilter = new FileFilter('Text File', '*.txt');

  /**
   * File filter for XML data files.
   */
  public static final FILE_FILTER_XML:FileFilter = new FileFilter('XML Data File', '*.xml');

  /**
   * File filter for ZIP archive files.
   */
  public static final FILE_FILTER_ZIP:FileFilter = new FileFilter('ZIP Archive', '*.zip');

  /**
   * File filter for OGG audio files.
   */
  public static final FILE_FILTER_OGG:FileFilter = new FileFilter('OGG Audio File', '*.ogg');

  /**
   * File filter for PNG image files.
   */
  public static final FILE_FILTER_PNG:FileFilter = new FileFilter('PNG Image File', '*.png');

  /**
   * File filter for StepMania chart files.
   */
  public static final FILE_FILTER_SM:FileFilter = new FileFilter('StepMania File', '*.sm');

  /**
   * File filter for OSU! beatmap files.
   */
  public static final FILE_FILTER_OSU:FileFilter = new FileFilter('OSU! Beatmap File', '*.osu');

  /**
   * Paths which should not be deleted or modified by scripts.
   */
  public static var PROTECTED_PATHS(get, never):Array<String>;

  static function get_PROTECTED_PATHS():Array<String>
  {
    final PROTECTED:Array<String> = [
      '',
      '.',
      'assets',
      'assets/*',
      'backups',
      'backups/*',
      'manifest',
      'manifest/*',
      'plugins',
      'plugins/*',
      'Funkin.exe',
      'Funkin',
      'icon.ico',
      'libvlc.dll',
      'libvlccore.dll',
      'lime.ndll',
      'discord_partner_sdk.dll',
      'libdiscord_partner_sdk.so',
      'libdiscord_partner_sdk.dylib',
      'scores.json'
    ];

    #if sys
    for (i in 0...PROTECTED.length)
    {
      // On Linux 'fullPath' just makes most of these null which actually just makes the paths unprotected
      PROTECTED[i] = #if !linux sys.FileSystem.fullPath #end (Path.join([gameDirectory, PROTECTED[i]]));
    }
    #end

    return PROTECTED;
  }

  #if sys
  private static var _gameDirectory:Null<String> = null;

  /**
   * Get the full file path to the game executable's directory.
   */
  public static var gameDirectory(get, never):String;

  static function get_gameDirectory():String
  {
    if (_gameDirectory != null)
    {
      return _gameDirectory;
    }

    #if mac
    _gameDirectory = sys.FileSystem.fullPath(Path.join([
      Path.directory(Sys.programPath()),
      '../Resources'
    ]));
    #else
    _gameDirectory = sys.FileSystem.fullPath(Path.directory(Sys.programPath()));
    #end

    return _gameDirectory;
  }
  #end

  /**
   * Browses for a directory, and executes the callback when it is selected.
   * NOTE: Immediately cancelled on HTML5, since it is not supported.
   *
   * @param dialogTitle The title of the dialog.
   * @param onSelect The callback to execute when a directory is selected.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   */
  public static function browseForDirectory(dialogTitle:String, onSelect:(String) -> Void, ?onCancel:() -> Void, ?defaultPath:String):Void
  {
    #if html5
    trace('WARNING: browseForDirectory not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #else
    FileDialog.openDirectory(Lib.current.stage.window, dialogTitle, (filepaths:Array<String>) ->
    {
      if (filepaths.length > 0)
      {
        if (onSelect != null)
        {
          onSelect(filepaths[0]);
        }
      }
      else
      {
        if (onCancel != null)
        {
          onCancel();
        }
      }
    }, defaultPath, false);
    #end
  }

  /**
   * Browses for a file.
   * NOTE: Immediately cancelled on HTML5, since it is not supported.
   *
   * @param dialogTitle The title of the dialog.
   * @param typeFilter The file type filter to use.
   * @param onSelect The callback to execute when a file is selected.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   */
  public static function browseForFile(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(SelectedFileData) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    #if html5
    trace('WARNING: browseForFile not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #else
    FileDialog.openFile(Lib.current.stage.window, dialogTitle, (filepaths:Array<String>, filter) ->
    {
      if (filepaths.length > 0)
      {
        if (onSelect != null)
        {
          onSelect(SelectedFileData.fromPath(filepaths[0]));
        }
      }
      else
      {
        if (onCancel != null)
        {
          onCancel();
        }
      }
    }, @:privateAccess openfl.filesystem.File.__getFilterTypes(typeFilter ?? []), defaultPath, false);
    #end
  }

  /**
   * Browses for a multiple files.
   * NOTE: Immediately cancelled on HTML5, since it is not supported.
   *
   * @param dialogTitle The title of the dialog.
   * @param typeFilter The file type filter to use.
   * @param onSelect The callback to execute when a file is selected.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   */
  public static function browseForMultipleFiles(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    #if html5
    trace('WARNING: browseForMultipleFiles not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #else
    FileDialog.openFile(Lib.current.stage.window, dialogTitle, (filepaths:Array<String>, filter) ->
    {
      if (filepaths.length > 0)
      {
        if (onSelect != null)
        {
          onSelect(filepaths);
        }
      }
      else
      {
        if (onCancel != null)
        {
          onCancel();
        }
      }
    }, @:privateAccess openfl.filesystem.File.__getFilterTypes(typeFilter ?? []), defaultPath, true);
    #end
  }

  /**
   * Browses for a file location to save to.
   * NOTE: Immediately cancelled on HTML5, since it is not supported.
   *
   * @param dialogTitle The title of the dialog.
   * @param typeFilter The file type filter to use.
   * @param onSelect The callback to execute when a file is selected.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   */
  public static function browseForSaveFile(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(String) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    #if html5
    trace('WARNING: browseForSaveFile not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #else
    FileDialog.saveFile(Lib.current.stage.window, dialogTitle, (filepath:String, filter) ->
    {
      if (filepath != null)
      {
        if (onSelect != null)
        {
          onSelect(filepath);
        }
      }
      else
      {
        if (onCancel != null)
        {
          onCancel();
        }
      }
    }, @:privateAccess openfl.filesystem.File.__getFilterTypes(typeFilter ?? []), defaultPath);
    #end
  }

  /**
   * Browses for a single file location, then writes the provided `haxe.io.Bytes` data and calls `onSave(path)` when done.
   * NOTE: Immediately cancelled on HTML5, since it is not supported.
   *
   * @param dialogTitle The title of the dialog.
   * @param data The data to write to the file.
   * @param typeFilter The file type filter to use.
   * @param onSave The callback to execute when the file is saved.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   */
  public static function saveFile(dialogTitle:String,
    data:Bytes,
    ?typeFilter:Array<FileFilter>,
    ?onSave:(String) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    #if html5
    trace('WARNING: saveFile not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #else
    FileDialog.saveFile(Lib.current.stage.window, dialogTitle, (filepath:String, filter) ->
    {
      if (filepath != null)
      {
        if (data != null)
        {
          Bytes.toFile(filepath, data);
        }

        if (onSave != null)
        {
          onSave(filepath);
        }
      }
      else
      {
        if (onCancel != null)
        {
          onCancel();
        }
      }
    }, @:privateAccess openfl.filesystem.File.__getFilterTypes(typeFilter ?? []), defaultPath);
    #end
  }

  /**
   * Prompts the user to save multiple files.
   * On desktop, this will prompt the user for a directory, then write all of the files to there.
   * NOTE: On HTML5, this will immediately cancel, since it is not supported.
   *
   * @param resources The files to save.
   * @param onSaveAll The callback to execute when all files are saved.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   * @param force If true, will force the user to save the files at the path rather than prompting.
   */
  public static function saveMultipleFiles(resources:Array<Entry>,
    ?onSaveAll:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    #if html5
    trace('WARNING: saveMultipleFiles not implemented for this platform');

    if (onCancel != null)
    {
      onCancel();
    }
    #elseif desktop
    trace('Browsing for directory to save individual files to...');

    browseForDirectory('Choose directory to save all files to...', function(targetPath:String):Void
    {
      var paths:Array<String> = new Array<String>();

      for (resource in resources)
      {
        if (resource.data == null)
        {
          trace('WARNING: File ${resource.fileName} has no data or content. Skipping.');
          continue;
        }

        var filePath:String = Path.join([targetPath, resource.fileName]);

        Bytes.toFile(filePath, resource.data);

        paths.push(filePath);
      }

      if (onSaveAll != null)
      {
        onSaveAll(paths);
      }
    }, onCancel, defaultPath);
    #else
    saveFilesAsZIP(resources, onSaveAll, onCancel, defaultPath, force);
    #end
  }

  /**
   * Takes an array of file entries and prompts the user to save them as a ZIP file.
   *
   * @param resources The files to save.
   * @param onSave The callback to execute when the ZIP is saved.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   * @param force If true, will force the user to save the files at the path rather than prompting.
   */
  public static function saveFilesAsZIP(resources:Array<Entry>,
    ?onSave:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    saveFile('Save files as ZIP...', createZIPFromEntries(resources), [FILE_FILTER_ZIP], (path:String) ->
    {
      trace('Saved ${resources.length} files to ZIP at "$path"');

      if (onSave != null)
      {
        onSave([path]);
      }
    }, onCancel, defaultPath);
  }

  /**
   * Takes an array of file entries and prompts the user to save them as a FNFC file.
   *
   * @param resources The files to save.
   * @param onSave The callback to execute when the FNFC is saved.
   * @param onCancel The callback to execute when the dialog is cancelled.
   * @param defaultPath The default path to open the dialog at.
   * @param force If true, will force the user to save the files at the path rather than prompting.
   */
  public static function saveChartAsFNFC(resources:Array<Entry>,
    ?onSave:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    saveFile('Save chart as FNFC...', createZIPFromEntries(resources), [FILE_FILTER_FNFC], (path:String) ->
    {
      trace('Saved FNFC file to "$path"');

      if (onSave != null)
      {
        onSave([path]);
      }
    }, onCancel, defaultPath);
  }

  /**
   * Takes an array of file entries and forcibly writes a ZIP to the given path.
   * NOTE: Does nothing on HTML5.
   *
   * @param resources The files to save.
   * @param path The path to save the ZIP to.
   * @param mode The file write mode to use.
   */
  public static function saveFilesAsZIPToPath(resources:Array<Entry>, path:String, mode:FileWriteMode = Skip):Void
  {
    #if sys
    writeBytesToPath(path, createZIPFromEntries(resources), mode);
    #end
  }

  /**
   * Read string file contents directly from a given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @return The file contents.
   */
  public static function readStringFromPath(path:String):String
  {
    #if sys
    return Bytes.fromFile(path)?.toString() ?? '';
    #else
    throw 'Direct file reading by path is not supported on this platform.';
    #end
  }

  /**
   * Read bytes file contents directly from a given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @return The file contents.
   */
  public static function readBytesFromPath(path:String):Bytes
  {
    #if sys
    return Bytes.fromFile(path);
    #else
    throw 'Direct file reading by path is not supported on this platform.';
    #end
  }

  /**
   * Browse for a file to read and execute a callback once we have a file reference.
   * Works great on HTML5 or desktop.
   *
   * @param callback The callback to execute once we have a file reference.
   */
  public static function browseFileReference(callback:(FileReference) -> Void, ?typeFilter:Array<FileFilter>):Void
  {
    var file = new FileReference();
    file.addEventListener(Event.SELECT, (e) ->
    {
      var selectedFileRef:FileReference = e.target;
      trace('Selected file: ' + selectedFileRef.name);

      selectedFileRef.addEventListener(Event.COMPLETE, (e) ->
      {
        var loadedFileRef:FileReference = e.target;
        trace('Loaded file: ' + loadedFileRef.name);

        callback(loadedFileRef);
      });

      selectedFileRef.load();
    });

    file.browse(typeFilter);
  }

  /**
   * Prompts the user to save a file to their computer.
   *
   * @param path The default file name.
   * @param data The data to save.
   * @param callback The callback to execute once we have a file reference.
   */
  public static function writeFileReference(path:String, data:String, callback:String->Void):Void
  {
    var file = new FileReference();

    file.addEventListener(Event.COMPLETE, (e:Event) ->
    {
      trace('Successfully wrote file: "$path"');
      callback('success');
    });

    file.addEventListener(Event.CANCEL, (e:Event) ->
    {
      trace('Cancelled writing file: "$path"');
      callback('info');
    });

    file.addEventListener(IOErrorEvent.IO_ERROR, (e:IOErrorEvent) ->
    {
      trace('IO error writing file: "$path"');
      callback('error');
    });

    file.save(data, path);
  }

  /**
   * Read JSON file contents directly from a given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @return The JSON data.
   */
  public static function readJSONFromPath(path:String):Dynamic
  {
    #if sys
    return SerializerUtil.fromJSON(readStringFromPath(path));
    #else
    throw 'Direct file reading by path is not supported on this platform.';
    #end
  }

  /**
   * Write string file contents directly to a given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @param data The string to write.
   * @param mode Whether to Force, Skip, or Ask to overwrite an existing file.
   */
  public static function writeStringToPath(path:String, data:String, mode:FileWriteMode = Skip):Void
  {
    #if sys
    if (directoryExists(path))
    {
      throw 'Target path is a directory, not a file: "$path"';
    }

    createDirIfNotExists(Path.directory(path));

    switch (mode)
    {
      case Force:
        sys.io.File.saveContent(path, data);
      case Skip:
        if (!pathExists(path))
        {
          sys.io.File.saveContent(path, data);
        }
      case Ask:
        if (pathExists(path))
        {
          // TODO: We don't have the technology to use native popups yet.
          throw 'Entry at path already exists: $path';
        }
        else
        {
          sys.io.File.saveContent(path, data);
        }
    }
    #else
    throw 'Direct file writing by path is not supported on this platform.';
    #end
  }

  /**
   * Write byte file contents directly to a given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @param data The bytes to write.
   * @param mode Whether to Force, Skip, or Ask to overwrite an existing file.
   */
  public static function writeBytesToPath(path:String, data:Bytes, mode:FileWriteMode = Skip):Void
  {
    #if sys
    if (directoryExists(path))
    {
      throw 'Target path is a directory, not a file: "$path"';
    }

    var shouldWrite:Bool = true;
    switch (mode)
    {
      case Force:
        shouldWrite = true;
      case Skip:
        if (!pathExists(path))
        {
          shouldWrite = true;
        }
      case Ask:
        if (pathExists(path))
        {
          // TODO: We don't have the technology to use native popups yet.
          throw 'Entry at path already exists: "$path"';
        }
        else
        {
          shouldWrite = true;
        }
    }

    if (shouldWrite)
    {
      createDirIfNotExists(Path.directory(path));
      Bytes.toFile(path, data);
    }
    #else
    throw 'Direct file writing by path is not supported on this platform.';
    #end
  }

  /**
   * Write string file contents directly to the end of a file at the given path.
   * Only works on native.
   *
   * @param path The path to the file.
   * @param data The string to append.
   */
  public static function appendStringToPath(path:String, data:String):Void
  {
    #if sys
    if (!pathExists(path))
    {
      writeStringToPath(path, data, Force);
      return;
    }
    else if (directoryExists(path))
    {
      throw 'Target path is a directory, not a file: "$path"';
    }

    var output:Null<sys.io.FileOutput> = null;
    try
    {
      output = sys.io.File.append(path, false);
      output.writeString(data);
      output.close();
    }
    catch (e:Dynamic)
    {
      if (output != null)
      {
        output.close();
      }

      throw 'Failed to append to file: "$path"';
    }
    #else
    throw 'Direct file writing by path is not supported on this platform.';
    #end
  }

  /**
   * Moves a file from one location to another.
   * Only works on native.
   *
   * @param path The path to the file.
   * @param destination The path to move the file to.
   */
  public static function moveFile(path:String, destination:String):Void
  {
    #if sys
    if (Path.extension(destination) != '')
    {
      destination = Path.directory(destination);
    }

    sys.FileSystem.rename(path, Path.join([destination, Path.withoutDirectory(path)]));
    #else
    throw 'File moving is not supported on this platform.';
    #end
  }

  /**
   * Delete a file at the given path.
   * Only works on native.
   *
   * @param path The path to the file.
   */
  public static function deleteFile(path:String):Void
  {
    #if sys
    sys.FileSystem.deleteFile(path);
    #else
    throw 'File deletion is not supported on this platform.';
    #end
  }

  /**
   * Get a file's size in bytes. Max representable size is ~2.147 GB.
   * Only works on native.
   *
   * @param path The path to the file.
   * @return The size of the file in bytes.
   */
  public static function getFileSize(path:String):Int
  {
    #if sys
    return getFileStat(path).size;
    #else
    throw 'File size calculation is not supported on this platform.';
    #end
  }

  /**
   * Get a file's stat info.
   * Only works on native.
   *
   * @param path The path to the file.
   * @return The FileStat object.
   */
  public static function getFileStat(path:String):sys.FileStat
  {
    #if sys
    return sys.FileSystem.stat(path);
    #else
    throw 'File stat retrieval is not supported on this platform.';
    #end
  }

  /**
   * Check if a path exists on the filesystem.
   * Only works on native.
   *
   * @param path The path to the potential file or directory.
   * @return Whether the path exists.
   */
  public static function pathExists(path:String):Bool
  {
    #if sys
    return sys.FileSystem.exists(path);
    #else
    return false;
    #end
  }

  /**
   * Check if a path is a file on the filesystem.
   * Only works on native.
   *
   * @param path The path to the potential file.
   * @return Whether the path exists and is a file.
   */
  public static function fileExists(path:String):Bool
  {
    #if sys
    return pathExists(path) && !directoryExists(path);
    #else
    throw 'Filesystem check is not supported on this platform.';
    #end
  }

  /**
   * Check if a path is a directory on the filesystem.
   * Only works on native.
   *
   * @param path The path to the potential directory.
   * @return Whether the path exists and is a directory.
   */
  public static function directoryExists(path:String):Bool
  {
    #if sys
    try
    {
      return sys.FileSystem.isDirectory(path);
    }
    catch (e:Dynamic)
    {
      return false;
    }
    #else
    throw 'Filesystem check is not supported on this platform.';
    #end
  }

  /**
   * Create a directory if it doesn't already exist.
   * Only works on native.
   *
   * @param dir The path to the directory.
   */
  public static function createDirIfNotExists(dir:String):Void
  {
    #if sys
    if (!directoryExists(dir))
    {
      sys.FileSystem.createDirectory(dir);
    }
    #else
    throw 'Directory creation is not supported on this platform.';
    #end
  }

  /**
   * List all entries in a directory.
   * Only works on native.
   *
   * @param path The path to the directory.
   * @return An array of entries in the directory.
   */
  public static function readDir(path:String):Array<String>
  {
    #if sys
    if (directoryExists(path))
    {
      return sys.FileSystem.readDirectory(path);
    }
    else
    {
      throw 'Target directory does not exist: "$path"';
    }
    #else
    throw 'Directory reading is not supported on this platform.';
    #end
  }

  /**
   * Move a directory from one location to another, optionally ignoring some paths.
   * Only works on native.
   *
   * @param path The path to the directory.
   * @param destination The path to move the directory to.
   * @param ignore A list of paths to ignore.
   * @param strict Fails if the destination directory is not empty.
   */
  public static function moveDir(path:String, destination:String, ?ignore:Array<String>, strict:Bool = true):Void
  {
    #if sys
    if (!directoryExists(path))
    {
      throw 'Path is not a directory: "$path"';
    }

    createDirIfNotExists(destination);
    if (strict)
    {
      // Ensure the destination is empty if strict mode is enabled.
      var entries:Array<String> = readDir(destination);
      if (entries.length > 0)
      {
        throw 'Destination directory "$destination" is not empty.';
      }
    }

    var stack:Array<String> = [path];
    while (stack.length > 0)
    {
      var currentPath:Null<String> = stack.pop();
      if (currentPath == null) continue;

      var entries:Array<String> = readDir(currentPath);
      for (entry in entries)
      {
        var entryPath:String = Path.join([currentPath, entry]);
        if (ignore != null && ignore.contains(entryPath)) continue;
        if (directoryExists(entryPath))
        {
          stack.push(entryPath);
        }
        else
        {
          moveFile(entryPath, Path.join([destination, entry]));
        }
      }
    }

    if (readDir(path)?.length == 0)
    {
      deleteDir(path);
    }
    #else
    throw 'Directory moving is not supported on this platform.';
    #end
  }

  /**
   * Copies a directory and its contents from the source to the destination path.
   * Creates the destination directory if it does not exist.
   *
   * @param src The path to the source directory.
   * @param dest The path to the destination directory.
   */
  public static function copyDirectory(src:String, dest:String):Void
  {
    #if sys
    if (!directoryExists(src))
    {
      throw 'Path is not a directory: "$src"';
    }

    createDirIfNotExists(dest);

    for (file in readDir(src))
    {
      final srcPath:String = Path.join([src, file]);
      final destPath:String = Path.join([dest, file]);

      if (directoryExists(srcPath))
      {
        copyDirectory(srcPath, destPath);
      }
      else
      {
        sys.io.File.copy(srcPath, destPath);
      }
    }
    #end
  }

  /**
   * Delete a directory, optionally including its contents, and optionally ignoring some paths.
   * Only works on native.
   *
   * @param path The path to the directory.
   * @param recursive Whether to delete all contents of the directory.
   * @param ignore A list of paths to ignore.
   */
  public static function deleteDir(path:String, recursive:Bool = false, ?ignore:Array<String>):Void
  {
    #if sys
    if (!directoryExists(path))
    {
      throw 'Path is not a valid directory: "$path"';
    }

    if (recursive)
    {
      var stack:Array<String> = [path];
      while (stack.length > 0)
      {
        var currentPath:Null<String> = stack.pop();
        if (currentPath == null) continue;

        var entries:Array<String> = readDir(currentPath);
        for (entry in entries)
        {
          var entryPath:String = Path.join([currentPath, entry]);
          if (ignore != null && ignore.contains(entryPath)) continue;
          if (directoryExists(entryPath))
          {
            stack.push(entryPath);
          }
          else
          {
            deleteFile(entryPath);
          }
        }
      }
    }
    else
    {
      sys.FileSystem.deleteDirectory(path);
    }
    #else
    throw 'Directory deletion is not supported on this platform.';
    #end
  }

  /**
   * Get a directory's total size in bytes. Max representable size is ~2.147 GB.
   * Only works on native.
   *
   * @param path The path to the directory.
   * @return The total size of the directory in bytes.
   */
  public static function getDirSize(path:String):Int
  {
    #if sys
    if (!directoryExists(path))
    {
      throw 'Path is not a valid directory path: $path';
    }

    var stack:Array<String> = [path];
    var total:Int = 0;
    while (stack.length > 0)
    {
      var currentPath:Null<String> = stack.pop();
      if (currentPath == null) continue;

      for (entry in readDir(currentPath))
      {
        var entryPath:String = Path.join([currentPath, entry]);
        if (directoryExists(entryPath))
        {
          stack.push(entryPath);
        }
        else
        {
          total += getFileSize(entryPath);
        }
      }
    }

    return total;
    #else
    throw 'Directory size calculation not supported on this platform.';
    #end
  }

  static var tempDir:Null<String> = null;
  static final TEMP_ENV_VARS:Array<String> = ['TEMP', 'TMPDIR', 'TEMPDIR', 'TMP'];

  /**
   * Get the path to a temporary directory we can use for writing files.
   * Only works on native.
   *
   * @return The path to the temporary directory.
   */
  public static function getTempDir():Null<String>
  {
    if (tempDir != null) return tempDir;
    #if sys
    #if windows
    var path:Null<String> = null;
    for (envName in TEMP_ENV_VARS)
    {
      path = Sys.getEnv(envName);
      if (path == '') path = null;
      if (path != null) break;
    }
    tempDir = Path.join([path ?? '', 'funkin/']);
    return tempDir;
    #elseif android
    tempDir = Path.addTrailingSlash(extension.androidtools.content.Context.getCacheDir());
    return tempDir;
    #elseif ios
    tempDir = Path.addTrailingSlash(funkin.external.apple.PathsUtil.getCacheDirectory());
    return tempDir;
    #else
    tempDir = '/tmp/funkin/';
    return tempDir;
    #end
    #else
    return null;
    #end
  }

  /**
   * Rename a file or directory.
   * Only works on native.
   *
   * @param path The path to the file or directory.
   * @param newName The new name of the file or directory.
   * @param keepExtension Whether to keep the extension the same, if applicable.
   */
  public static function rename(path:String, newName:String, keepExtension:Bool = true):Void
  {
    #if sys
    if (!pathExists(path))
    {
      throw 'Path does not exist: "$path"';
    }

    final isDirectory:Bool = directoryExists(path);
    newName = Path.withoutDirectory(newName);
    if (isDirectory)
    {
      newName = Path.withoutExtension(newName);
    }
    else if (keepExtension)
    {
      newName = Path.withExtension(newName, Path.extension(path));
    }

    newName = Path.join([Path.directory(path), newName]);
    if (newName == path)
    {
      return;
    }

    if (pathExists(newName))
    {
      // Prevent overwriting something.
      throw 'Destination path already exists: "$newName"';
    }

    sys.FileSystem.rename(path, newName);
    #else
    throw 'File renaming by path is not supported on this platform.';
    #end
  }

  /**
   * Create a Bytes object containing a ZIP file, containing the provided entries.
   *
   * @param entries The entries to add to the ZIP file.
   * @return The ZIP file as a Bytes object.
   */
  public static function createZIPFromEntries(entries:Array<Entry>):Bytes
  {
    var o:haxe.io.BytesOutput = new haxe.io.BytesOutput();
    var zipWriter:haxe.zip.Writer = new haxe.zip.Writer(o);
    zipWriter.write(entries.list());
    return o.getBytes();
  }

  /**
   * Parse a ZIP file from a Bytes object, returning a list of file Entries.
   *
   * @param input The Bytes object containing the ZIP data to parse.
   * @return The parsed entries for each individual file.
   */
  public static function readZIPFromBytes(input:Bytes):Array<Entry>
  {
    var bytesInput = new haxe.io.BytesInput(input);
    var zippedEntries = haxe.zip.Reader.readZip(bytesInput);
    var results:Array<Entry> = [];
    for (entry in zippedEntries)
    {
      if (entry.compressed)
      {
        entry.data = haxe.zip.Reader.unzip(entry);
      }

      results.push(entry);
    }

    return results;
  }

  /**
   * Unzips a ZIP file from a Bytes object directly to a target folder.
   *
   * @param zipData The Bytes object containing the ZIP data to unzip.
   * @param targetFolder The path to the folder to unzip to. Will be created if it doesn't exist.
  **/
  public static function unzipToFolder(zipData:Bytes, targetFolder:String):Void
  {
    var entries = readZIPFromBytes(zipData);
    for (entry in entries)
    {
      if (entry == null || entry.data == null)
      {
        trace('WARNING: Skipping ZIP entry with null data');
        continue;
      }
      var outputPath = Path.join([targetFolder, entry.fileName]);
      createDirIfNotExists(Path.directory(outputPath));
      writeBytesToPath(outputPath, entry.data, Force);
    }
  }

  /**
   * Parse a ZIP file from a path, returning a list of file Entries.
   *
   * @param input The path to the ZIP file.
   * @return The parsed entries for each individual file.
   */
  public static function readZIPFromPath(input:String):Array<Entry>
  {
    var bytes:Bytes = readBytesFromPath(input);
    return readZIPFromBytes(bytes);
  }

  /**
   * Given a list of ZIP file entries, create a Map to access entries by filename.
   *
   * @param input The unsorted list of entries.
   * @return A sorted map of entries by filename.
   */
  public static function mapZIPEntriesByName(input:Array<Entry>):Map<String, Entry>
  {
    var results:Map<String, Entry> = [];
    for (entry in input)
    {
      results.set(entry.fileName, entry);
    }

    return results;
  }

  /**
   * Create a ZIP file entry from a file name and its string contents.
   *
   * @param name The name of the file. You can use slashes to create subdirectories.
   * @param content The string contents of the file.
   * @return The resulting entry.
   */
  public static function makeZIPEntry(name:String, content:String):Entry
  {
    var data:Bytes = haxe.io.Bytes.ofString(content, UTF8);
    return makeZIPEntryFromBytes(name, data);
  }

  /**
   * Create a ZIP file entry from a file name and its byte data.
   *
   * @param name The name of the file. You can use slashes to create subdirectories.
   * @param data The byte data of the file.
   * @return The resulting entry.
   */
  public static function makeZIPEntryFromBytes(name:String, data:haxe.io.Bytes):Entry
  {
    return {
      fileName: name,
      fileSize: data.length,
      data: data,
      dataSize: data.length,
      compressed: false,
      fileTime: Date.now(),
      crc32: null,
      extraFields: null,
    };
  }

  /**
   * Runs platform-specific code to open a path in the file explorer.
   *
   * @param pathFolder The path of the folder to open.
   * @param createIfNotExists If `true`, creates the folder if missing; otherwise, throws an error.
   */
  public static function openFolder(pathFolder:String, createIfNotExists:Bool = true):Void
  {
    #if sys
    pathFolder = pathFolder.trim();
    if (createIfNotExists)
    {
      createDirIfNotExists(pathFolder);
    }
    else if (!directoryExists(pathFolder))
    {
      throw 'Path is not a directory: "$pathFolder"';
    }

    #if windows
    Sys.command('explorer', [pathFolder.replace('/', '\\')]);
    #elseif mac
    // mac could be fuckie with where the log folder is relative to the game file...
    // if this comment is still here... it means it has NOT been verified on mac yet!
    //
    // FileUtil.hx note: this was originally used to open the logs specifically!
    // thats why the above comment is there!
    Sys.command('open', [pathFolder]);
    #elseif linux
    var exitCode = Sys.command('xdg-open', [pathFolder]);
    if (exitCode == 0) return;
    var fileManagers:Array<String> = [
      'dolphin',
      'nautilus',
      'nemo',
      'thunar',
      'caja',
      'konqueror',
      'spacefm',
      'pcmanfm'
    ];

    for (fm in fileManagers)
    {
      if (Sys.command('which', [fm]) == 0)
      {
        exitCode = Sys.command(fm, [pathFolder]);
        if (exitCode == 0) return;
      }
    }

    trace('No compatible file manager found for Linux.');
    #end
    #else
    throw 'External folder open is not supported on this platform.';
    #end
  }

  /**
   * Runs platform-specific code to open a file explorer and select a specific file.
   *
   * @param path The path of the file to select.
   */
  public static function openSelectFile(path:String):Void
  {
    #if sys
    path = path.trim();
    if (!pathExists(path))
    {
      throw 'Path does not exist: "$path"';
    }

    #if windows
    Sys.command('explorer', ['/select,', path.replace('/', '\\')]);
    #elseif mac
    Sys.command('open', ['-R', path]);
    #elseif linux
    trace('File selection not reliably supported on Linux, opening parent folder instead.');
    path = Path.directory(path);
    openFolder(path);
    #end
    #else
    throw 'External file selection is not supported on this platform.';
    #end
  }
}

/**
 * Utilities for reading and writing files on various platforms.
 * Wrapper for `FileUtil` that sanitizes paths for script safety.
 */ @:nullSafety
@:noPatch
class FileUtilSandboxed
{
  /**
   * Prevent paths from exiting the root.
   *
   * @param path The path to sanitize.
   * @return The sanitized path.
   */
  public static function sanitizePath(path:String):String
  {
    path = (path ?? '').trim();
    if (path == '')
    {
      #if sys
      return FileUtil.gameDirectory;
      #else
      return '';
      #end
    }

    if (path.contains(':'))
    {
      path = path.substring(path.lastIndexOf(':') + 1);
    }

    path = path.replace('\\', '/');
    while (path.contains('//'))
    {
      path = path.replace('//', '/');
    }

    final INVALID_CHARS:EReg = ~/[:*?"<>|\n\r\t]/g;
    var parts:Array<String> = INVALID_CHARS.replace(path, '').split('/');
    var sanitized:Array<String> = [];
    for (part in parts)
    {
      switch (part)
      {
        case '.' | '':
          continue;
        case '..':
          sanitized.pop();
        default:
          sanitized.push(part.trim());
      }
    }

    if (sanitized.length == 0)
    {
      #if sys
      return FileUtil.gameDirectory;
      #else
      return '';
      #end
    }

    #if sys
    // TODO: figure out how to get "real" path of symlinked paths
    #if linux
    // The implementation on Linux fails if the path doesn't exist
    var realPath:Null<String> = null;
    var unresolvedSegments:Array<String> = [];
    while (realPath == null && sanitized.length > 0)
    {
      realPath = sys.FileSystem.fullPath(Path.join([FileUtil.gameDirectory].concat(sanitized)));
      if (realPath == null) unresolvedSegments.unshift(sanitized.pop() ?? continue);
    }

    if (unresolvedSegments.length > 0)
    {
      if (realPath != null) unresolvedSegments.unshift(realPath);
      realPath = Path.join(unresolvedSegments);
    }
    #else
    final realPath:Null<String> = sys.FileSystem.fullPath(Path.join([FileUtil.gameDirectory].concat(sanitized)));
    #end

    if (realPath == null || !realPath.startsWith(FileUtil.gameDirectory))
    {
      return FileUtil.gameDirectory;
    }

    return realPath;
    #else
    return sanitized.join('/');
    #end
  }

  /**
   * Check against protected paths.
   *
   * @param path The path to check.
   * @param sanitizeFirst Whether to sanitize the path first.
   * @return Whether the path is protected.
   */
  public static function isProtected(path:String, sanitizeFirst:Bool = true, checkRoot:Bool = true):Bool
  {
    if (sanitizeFirst) path = sanitizePath(path);
    #if (windows || mac)
    path = path.toLowerCase();
    #end
    @:privateAccess for (entry in FileUtil.PROTECTED_PATHS)
    {
      var protected:String = #if (windows || mac) entry.toLowerCase() #else entry #end;
      if (path == protected || (protected.contains('*') && path.startsWith(protected.substring(0, protected.indexOf('*')))))
      {
        return true;
      }
    }

    #if sys
    if (!checkRoot) return false;

    // Block files directly in the game root to stop DLL hijacking (e.g. version.dll)
    var root:String = Path.removeTrailingSlashes(Path.normalize(FileUtil.gameDirectory));
    var parent:String = Path.removeTrailingSlashes(Path.normalize(Path.directory(path)));
    #if (windows || mac)
    root = root.toLowerCase();
    parent = parent.toLowerCase();
    #end
    if (parent == root && !FileUtil.directoryExists(path)) return true;
    #end

    return false;
  }

  /**
   * File filter for Friday Night Funkin' chart files.
   */
  public static final FILE_FILTER_FNFC:FileFilter = FileUtil.FILE_FILTER_FNFC;

  /**
   * File filter for Friday Night Funkin' stage files.
   */
  public static final FILE_FILTER_FNFS:FileFilter = FileUtil.FILE_FILTER_FNFS;

  /**
   * File filter for Friday Night Funkin' character files.
   */
  public static final FILE_FILTER_FNFCHAR:FileFilter = FileUtil.FILE_FILTER_FNFCHAR;

  /**
   * File filter for Friday Night Funkin' mod archives.
   */
  public static final FILE_FILTER_FNFMOD:FileFilter = FileUtil.FILE_FILTER_FNFMOD;

  /**
   * File filter for JSON data files.
   */
  public static final FILE_FILTER_JSON:FileFilter = FileUtil.FILE_FILTER_JSON;

  /**
   * File filter for plain text files.
   */
  public static final FILE_FILTER_TXT:FileFilter = FileUtil.FILE_FILTER_TXT;

  /**
   * File filter for XML data files.
   */
  public static final FILE_FILTER_XML:FileFilter = FileUtil.FILE_FILTER_XML;

  /**
   * File filter for ZIP archive files.
   */
  public static final FILE_FILTER_ZIP:FileFilter = FileUtil.FILE_FILTER_ZIP;

  /**
   * File filter for OGG audio files.
   */
  public static final FILE_FILTER_OGG:FileFilter = FileUtil.FILE_FILTER_OGG;

  /**
   * File filter for PNG image files.
   */
  public static final FILE_FILTER_PNG:FileFilter = FileUtil.FILE_FILTER_PNG;

  /**
   * File filter for StepMania chart files.
   */
  public static final FILE_FILTER_SM:FileFilter = FileUtil.FILE_FILTER_SM;

  /**
   * File filter for OSU! beatmap files.
   */
  public static final FILE_FILTER_OSU:FileFilter = FileUtil.FILE_FILTER_OSU;

  public static function browseForDirectory(dialogTitle:String, onSelect:(String) -> Void, ?onCancel:() -> Void, ?defaultPath:String):Void
  {
    FileUtil.browseForDirectory(dialogTitle, onSelect, onCancel, defaultPath);
  }

  public static function browseForFile(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(SelectedFileData) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    FileUtil.browseForFile(dialogTitle, typeFilter, onSelect, onCancel, defaultPath);
  }

  public static function browseForMultipleFiles(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    FileUtil.browseForMultipleFiles(dialogTitle, typeFilter, onSelect, onCancel, defaultPath);
  }

  public static function browseForSaveFile(dialogTitle:String,
    ?typeFilter:Array<FileFilter>,
    onSelect:(String) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    FileUtil.browseForSaveFile(dialogTitle, typeFilter, onSelect, onCancel, defaultPath);
  }

  public static function saveFile(dialogTitle:String,
    data:Bytes,
    ?typeFilter:Array<FileFilter>,
    ?onSave:(String) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String):Void
  {
    FileUtil.saveFile(dialogTitle, data, typeFilter, onSave, onCancel, defaultPath);
  }

  public static function saveMultipleFiles(resources:Array<Entry>,
    ?onSaveAll:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    FileUtil.saveMultipleFiles(resources, onSaveAll, onCancel, defaultPath, force);
  }

  public static function saveFilesAsZIP(resources:Array<Entry>,
    ?onSave:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    FileUtil.saveFilesAsZIP(resources, onSave, onCancel, defaultPath, force);
  }

  public static function saveChartAsFNFC(resources:Array<Entry>,
    ?onSave:(Array<String>) -> Void,
    ?onCancel:() -> Void,
    ?defaultPath:String,
    force:Bool = false):Void
  {
    FileUtil.saveChartAsFNFC(resources, onSave, onCancel, defaultPath, force);
  }

  public static function saveFilesAsZIPToPath(resources:Array<Entry>, path:String, mode:FileWriteMode = Skip):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot write to protected path: $path';
    FileUtil.saveFilesAsZIPToPath(resources, path, mode);
  }

  public static function readStringFromPath(path:String):String
  {
    return FileUtil.readStringFromPath(sanitizePath(path));
  }

  public static function readBytesFromPath(path:String):Bytes
  {
    return FileUtil.readBytesFromPath(sanitizePath(path));
  }

  public static function browseFileReference(callback:(FileReference) -> Void, ?typeFilter:Array<FileFilter>):Void
  {
    FileUtil.browseFileReference(callback, typeFilter);
  }

  public static function writeFileReference(path:String, data:String, callback:String->Void):Void
  {
    FileUtil.writeFileReference(path, data, callback);
  }

  public static function readJSONFromPath(path:String):Dynamic
  {
    return FileUtil.readJSONFromPath(sanitizePath(path));
  }

  public static function writeStringToPath(path:String, data:String, mode:FileWriteMode = Skip):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot write to protected path: $path';
    FileUtil.writeStringToPath(path, data, mode);
  }

  public static function writeBytesToPath(path:String, data:Bytes, mode:FileWriteMode = Skip):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot write to protected path: $path';
    FileUtil.writeBytesToPath(path, data, mode);
  }

  public static function appendStringToPath(path:String, data:String):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot write to protected path: $path';
    FileUtil.appendStringToPath(path, data);
  }

  public static function moveFile(path:String, destination:String):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot move protected path: $path';
    if (isProtected(destination = sanitizePath(destination), false)) throw 'Cannot move to protected path: $destination';
    FileUtil.moveFile(path, destination);
  }

  public static function deleteFile(path:String):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot delete protected path: $path';
    FileUtil.deleteFile(path);
  }

  public static function getFileSize(path:String):Int
  {
    return FileUtil.getFileSize(sanitizePath(path));
  }

  public static function getFileStat(path:String):sys.FileStat
  {
    return FileUtil.getFileStat(sanitizePath(path));
  }

  public static function pathExists(path:String):Bool
  {
    return FileUtil.pathExists(sanitizePath(path));
  }

  public static function fileExists(path:String):Bool
  {
    return FileUtil.fileExists(sanitizePath(path));
  }

  public static function directoryExists(path:String):Bool
  {
    return FileUtil.directoryExists(sanitizePath(path));
  }

  public static function createDirIfNotExists(dir:String):Void
  {
    dir = sanitizePath(dir);
    if (FileUtil.directoryExists(dir)) return;
    if (isProtected(dir, false, false)) throw 'Cannot create protected path: "$dir"';
    FileUtil.createDirIfNotExists(dir);
  }

  public static function readDir(path:String):Array<String>
  {
    return FileUtil.readDir(sanitizePath(path));
  }

  public static function moveDir(path:String, destination:String, ?ignore:Array<String>, strict:Bool = true):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot move protected path: "$path"';
    destination = sanitizePath(destination);
    if (isProtected(destination, false)) throw 'Cannot move to protected path: "$destination"';
    FileUtil.moveDir(path, destination, ignore, strict);
  }

  public static function deleteDir(path:String, recursive:Bool = false, ?ignore:Array<String>):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot delete protected path: "$path"';
    FileUtil.deleteDir(path, recursive, ignore);
  }

  public static function getDirSize(path:String):Int
  {
    return FileUtil.getDirSize(sanitizePath(path));
  }

  public static function getTempDir():Null<String>
  {
    return FileUtil.getTempDir();
  }

  public static function rename(path:String, newName:String, keepExtension:Bool = true):Void
  {
    path = sanitizePath(path);
    if (isProtected(path, false)) throw 'Cannot rename protected path: "$path"';
    newName = sanitizePath(newName);
    FileUtil.rename(path, newName, keepExtension);
  }

  public static function createZIPFromEntries(entries:Array<Entry>):Bytes
  {
    return FileUtil.createZIPFromEntries(entries);
  }

  public static function readZIPFromBytes(input:Bytes):Array<Entry>
  {
    return FileUtil.readZIPFromBytes(input);
  }

  public static function mapZIPEntriesByName(input:Array<Entry>):Map<String, Entry>
  {
    return FileUtil.mapZIPEntriesByName(input);
  }

  public static function makeZIPEntry(name:String, content:String):Entry
  {
    return FileUtil.makeZIPEntry(name, content);
  }

  public static function makeZIPEntryFromBytes(name:String, data:haxe.io.Bytes):Entry
  {
    return FileUtil.makeZIPEntryFromBytes(name, data);
  }

  public static function openFolder(pathFolder:String, createIfNotExists:Bool = true):Void
  {
    FileUtil.openFolder(sanitizePath(pathFolder), createIfNotExists);
  }

  public static function openSelectFile(path:String):Void
  {
    FileUtil.openSelectFile(sanitizePath(path));
  }
}

/**
 * Determines how a file should be written if it already exists.
 */
enum FileWriteMode
{
  /**
   * Forcibly overwrite the file if it already exists.
   */
  Force;

  /**
   * Ask the user if they want to overwrite the file if it already exists.
   */
  Ask;

  /**
   * Skip the file if it already exists.
   */
  Skip;
}

/**
 * Data for a file that was selected via a dialog.
 */
@:structInit
class SelectedFileData
{
  /**
   * Build SelectedFileData from a known file path.
   * @param path The file path to build from.
   * @return The resulting SelectedFileData.
   */
  public static function fromPath(path:String):SelectedFileData
  {
    return {
      name: new Path(path).file,
      bytes: Bytes.fromFile(path),
      fullPath: path
    };
  }

  /**
   * The name of the file.
   */
  public var name:String;

  /**
   * The byte data contents of the file.
   */
  public var bytes:Bytes;

  /**
   * The absolute path of the file.
   */
  public var fullPath:String;
}
