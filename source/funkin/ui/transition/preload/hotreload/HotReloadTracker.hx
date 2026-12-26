package funkin.ui.transition.preload.hotreload;

import funkin.modding.PolymodHandler;
import funkin.util.tasks.TaskHandler;
import lime.app.Future;

/**
 * Keeps track of which asset files changed on disk, so a hot reload only has to redo the work for those.
 */
typedef HotReloadChangeSet =
{
  /**
   * Assets whose file still exists but has different contents.
   */
  var modified:Array<String>;

  /**
   * Assets whose file is new.
   */
  var added:Array<String>;

  /**
   * Assets whose file is gone.
   */
  var removed:Array<String>;

  /**
   * Whether the list of enabled mods changed, or the order they load in.
   */
  var modsChanged:Bool;

  /**
   * If set, the changes can't be applied one by one and everything has to be reloaded. Holds the reason why.
   */
  var ?fullReason:String;
}

typedef HotReloadFileStamp =
{
  var mtime:Float;
  var size:Int;

  /**
   * The asset ID this file provides.
   */
  var id:String;

  /**
   * Whether a change to this file needs a full reload.
   */
  var critical:Bool;

  /**
   * Whether the file belongs to a mod rather than the base game.
   */
  var mod:Bool;
}

typedef HotReloadSnapshot =
{
  var roots:Array<String>;
  var files:Map<String, HotReloadFileStamp>;

  /**
   * If set, the snapshot is incomplete. Holds the reason why.
   */
  var ?broken:String;
}

/**
 * Keeps track of which asset files changed on disk, so a hot reload only has to redo the work for those.
 */
@:nullSafety
class HotReloadTracker
{
  /**
   * Scripts are compiled into classes that registry entries hold on to, so changing one means reloading every script.
   */
  static final SCRIPT_EXTENSIONS:Array<String> = ['hxc', 'hx', 'hxs', 'cppia'];

  static final FONT_EXTENSIONS:Array<String> = ['ttf', 'otf'];

  /**
   * The state of the files as of the last reload.
   */
  static var baseline:Null<HotReloadSnapshot> = null;

  /**
   * The state of the files as of the last call to `detectChanges()`. Becomes the baseline on `commit()`.
   */
  static var pending:Null<HotReloadSnapshot> = null;

  static var captureId:Int = 0;

  /**
   * Record the current state of the asset files, in the background.
   */
  public static function captureBaseline():Void
  {
    #if sys
    baseline = null;
    pending = null;

    var id:Int = ++captureId;
    var roots:Array<String> = listRoots();

    TaskHandler.performSimpleTask(() -> scan(roots)).onComplete((snapshot:HotReloadSnapshot) ->
    {
      // A newer capture was started while this one was running.
      if (id != captureId) return;
      baseline = snapshot;
    }).onError((error) ->
      {
        trace('Failed to capture the hot reload baseline: $error');
      });
    #end
  }

  /**
   * Compare the asset files against the baseline, in the background.
   * @return The changes found.
   */
  public static function detectChanges():Future<HotReloadChangeSet>
  {
    #if sys
    var previous:Null<HotReloadSnapshot> = baseline;
    if (previous == null) return Future.withValue(full('no baseline snapshot yet'));
    if (previous.broken != null) return Future.withValue(full(previous.broken));

    // When a mod got enabled or disabled, its files show up as added or removed.
    var roots:Array<String> = listRoots();
    final previousSnapshot:HotReloadSnapshot = previous;
    return TaskHandler.performSimpleTask(() ->
    {
      var current:HotReloadSnapshot = scan(roots);
      return {
        snapshot: current,
        changes: compare(previousSnapshot, current)
      };
    }).then((result) ->
      {
        pending = result.snapshot;
        return Future.withValue(result.changes);
      });
    #else
    return Future.withValue(full('this platform has no file system access'));
    #end
  }

  /**
   * Call once a reload has applied every change on disk.
   */
  public static function commit():Void
  {
    #if sys
    var next:Null<HotReloadSnapshot> = pending;
    pending = null;

    if (next != null && next.broken == null && next.roots.join('|') == listRoots().join('|'))
    {
      captureId++;
      baseline = next;
    }
    else
    {
      captureBaseline();
    }
    #end
  }

  /**
   * @param id An asset ID.
   * @return Whether the asset is a script.
   */
  public static function isScript(id:String):Bool
  {
    return SCRIPT_EXTENSIONS.contains(haxe.io.Path.extension(id).toLowerCase());
  }

  static function full(reason:String):HotReloadChangeSet
  {
    return {
      modified: [],
      added: [],
      removed: [],
      modsChanged: false,
      fullReason: reason
    };
  }

  #if sys
  /**
   * List the roots to scan for asset files, in order of priority.
   */
  static function listRoots():Array<String>
  {
    var roots:Array<String> = [PolymodHandler.CORE_FOLDER ?? 'assets'];

    var modDirs:Array<String> = [];
    try
    {
      modDirs = [for (mod in PolymodHandler.getEnabledMods()) mod.dirName];
    }
    catch (e)
    {
      modDirs = PolymodHandler.loadedModDirs.copy();
    }

    for (modDir in modDirs)
    {
      roots.push('${PolymodHandler.MOD_FOLDER}/$modDir');
    }
    return roots;
  }

  static function scan(roots:Array<String>):HotReloadSnapshot
  {
    var files:Map<String, HotReloadFileStamp> = [];

    for (i in 0...roots.length)
    {
      var root:String = roots[i];

      if (!sys.FileSystem.exists(root))
      {
        return {
          roots: roots,
          files: files,
          broken: 'could not find the asset folder "$root"'
        };
      }

      if (sys.FileSystem.isDirectory(root))
      {
        walk(files, root, '', i > 0);
      }
      else
      {
        // Always treat a single file as critical, since it could be anything.
        stamp(files, root, root, true, true);
      }
    }

    return {
      roots: roots,
      files: files
    };
  }

  static function walk(files:Map<String, HotReloadFileStamp>, root:String, relativeDir:String, isMod:Bool):Void
  {
    var dir:String = relativeDir == '' ? root : '$root/$relativeDir';

    var names:Array<String> = [];
    try
    {
      names = sys.FileSystem.readDirectory(dir);
    }
    catch (e)
    {
      return;
    }

    for (name in names)
    {
      var relativePath:String = relativeDir == '' ? name : '$relativeDir/$name';
      var path:String = '$root/$relativePath';

      try
      {
        if (sys.FileSystem.isDirectory(path))
        {
          walk(files, root, relativePath, isMod);
          continue;
        }
      }
      catch (e)
      {
        continue;
      }

      var critical:Bool = false;
      var id:String = relativePath;

      if (isMod)
      {
        if (relativePath == polymod.PolymodConfig.modMetadataFile) critical = true;

        // A patch changes the asset it applies to.
        for (folder in [polymod.PolymodConfig.mergeFolder, polymod.PolymodConfig.appendFolder])
        {
          if (id.startsWith('$folder/'))
          {
            id = id.substr(folder.length + 1);
            break;
          }
        }
      }

      if (FONT_EXTENSIONS.contains(haxe.io.Path.extension(name).toLowerCase())) critical = true;

      stamp(files, path, 'assets/$id', critical, isMod);
    }
  }

  static function stamp(files:Map<String, HotReloadFileStamp>, path:String, id:String, critical:Bool, isMod:Bool):Void
  {
    try
    {
      var stat:sys.FileStat = sys.FileSystem.stat(path);
      files.set(path, {
        mtime: stat.mtime.getTime(),
        size: stat.size,
        id: id,
        critical: critical,
        mod: isMod
      });
    }
    catch (e)
    {
      // The file was deleted while we were scanning. Ignore it.
    }
  }

  static function compare(previous:HotReloadSnapshot, current:HotReloadSnapshot):HotReloadChangeSet
  {
    if (current.broken != null) return full(current.broken);

    var modified:Map<String, Bool> = [];
    var added:Map<String, Bool> = [];
    var removed:Map<String, Bool> = [];
    var fullReason:Null<String> = null;

    for (path => stamp in current.files)
    {
      var old:Null<HotReloadFileStamp> = previous.files.get(path);

      if (old == null)
      {
        added.set(stamp.id, true);
      }
      else if (old.mtime != stamp.mtime || old.size != stamp.size)
      {
        modified.set(stamp.id, true);
      }
      else
      {
        continue;
      }

      if (stamp.critical) fullReason = '"$path" changed';
    }

    for (path => stamp in previous.files)
    {
      if (current.files.exists(path)) continue;

      removed.set(stamp.id, true);
      if (stamp.critical) fullReason = '"$path" was removed';
    }

    var modsChanged:Bool = previous.roots.join('|') != current.roots.join('|');
    if (modsChanged)
    {
      // The load order may be different, which changes who wins when several mods provide the same asset.
      var providers:Map<String, Int> = [];
      for (stamp in current.files)
      {
        if (stamp.mod) providers.set(stamp.id, (providers.get(stamp.id) ?? 0) + 1);
      }
      for (id => count in providers)
      {
        if (count > 1) modified.set(id, true);
      }
    }

    var result:HotReloadChangeSet = {
      modified: [for (id in modified.keys()) id],
      added: [for (id in added.keys()) id],
      removed: [for (id in removed.keys()) id],
      modsChanged: modsChanged
    };
    if (fullReason != null) result.fullReason = fullReason;
    return result;
  }
  #end
}
