package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.util.FlxTimer;
import funkin.util.WindowUtil;
import funkin.util.logging.CrashHandler;
import haxe.io.Path;
import haxe.ui.notifications.NotificationType;

/**
 * Backs up unsaved characters and stages a while after they're edited, and when the game closes or crashes.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorAutoSaveHandler
{
  static var windowCloseListener:Null<Int->Void> = null;
  static var windowCrashListener:Null<String->Void> = null;

  /**
   * Listen for the window closing and the game crashing.
   */
  public static function setupAutoSave(state:AssetEditorState):Void
  {
    cleanupAutoSave(state);
    var closeListener:Int->Void = _ -> backUpIfDirty(state);
    var crashListener:String->Void = _ -> backUpIfDirty(state);
    windowCloseListener = closeListener;
    windowCrashListener = crashListener;
    WindowUtil.windowExit.add(closeListener);
    CrashHandler.errorSignal.add(crashListener);
    CrashHandler.criticalErrorSignal.add(crashListener);

    state.autoSaveDirty = false;
  }

  /**
   * Back up anything unsaved, stop listening, and cancel the queued auto-save.
   */
  public static function cleanupAutoSave(state:AssetEditorState):Void
  {
    backUpIfDirty(state);
    var closeListener:Null<Int->Void> = windowCloseListener;
    var crashListener:Null<String->Void> = windowCrashListener;
    if (closeListener != null) WindowUtil.windowExit.remove(closeListener);
    if (crashListener != null)
    {
      CrashHandler.errorSignal.remove(crashListener);
      CrashHandler.criticalErrorSignal.remove(crashListener);
    }
    windowCloseListener = null;
    windowCrashListener = null;
    dequeueAutoSave(state);
  }

  /**
   * Note that something changed, and queue an auto-save if one isn't queued already.
   */
  public static function markDirty(state:AssetEditorState):Void
  {
    state.autoSaveDirty = true;
    if (state.autoSaveTimer == null) state.autoSaveTimer = new FlxTimer().start(Constants.AUTOSAVE_TIMER_DELAY_SEC, _ -> autoSave(state));
  }

  /**
   * Back up every object with unsaved changes, and say where.
   */
  public static function autoSave(state:AssetEditorState):Void
  {
    dequeueAutoSave(state);
    if (!state.autoSaveDirty || state.criticalFailure) return;
    state.autoSaveDirty = false;

    var written:Array<String> = AssetEditorSaveHandler.writeBackups(state);
    if (written.length == 0) return;

    var folder:String = Path.directory(written[0]);
    #if sys
    folder = Path.join([Sys.getCwd(), folder]);
    #end
    AssetEditorSaveHandler.notify(state, 'Auto-Save', 'Backed up ${written.length} object${written.length == 1 ? '' : 's'} to $folder.', NotificationType.Info, [
      {
        text: 'Open In Folder',
        callback: function(_):Bool
        {
          AssetEditorSaveHandler.openBackupsFolder(state);
          return true;
        }
      }
    ]);
  }

  static function backUpIfDirty(state:AssetEditorState):Void
  {
    if (!state.autoSaveDirty) return;
    state.autoSaveDirty = false;
    try
    {
      AssetEditorSaveHandler.writeBackups(state);
    }
    catch (e:Dynamic)
    {
      trace('Failed to back up the Asset Editor: $e');
    }
  }

  static function dequeueAutoSave(state:AssetEditorState):Void
  {
    var timer:Null<FlxTimer> = state.autoSaveTimer;
    if (timer == null) return;
    timer.cancel();
    timer.destroy();
    state.autoSaveTimer = null;
  }
}
#end
