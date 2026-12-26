package funkin.util.file;

import flixel.FlxG;
import funkin.util.protocol.FileAssociationRegistrar;

/**
 * Handles the game's own files being opened by the operating system, like when the game is launched with one.
 */
@:nullSafety
class FileAssociationHandler
{
  static var initialized:Bool = false;

  /**
   * Files waiting to be opened, oldest first.
   */
  static var queue:Array<String> = [];

  /**
   * Registers the game as a handler for its own file types, so they can be opened from the OS.
   */
  public static function initialize():Void
  {
    #if (FEATURE_FILE_ASSOCIATIONS && sys && !mobile)
    if (initialized) return;
    initialized = true;

    if (!FileAssociationRegistrar.isRegistered()) FileAssociationRegistrar.register();

    FlxG.stage.addEventListener(openfl.events.Event.ENTER_FRAME, onEnterFrame);

    #if (macos && cpp)
    funkin.external.apple.FileTypeExtern.setCallback(cpp.Callable.fromStaticFunction(AppleFileCallbacks.onAppleFile));
    #end
    #end
  }

  /**
   * Pulls the first of the game's own files out of a command line.
   *
   * @param args The raw arguments, usually `Sys.args()`.
   * @return The file's path, or null if there isn't one.
   */
  public static function extractFilePath(args:Null<Array<String>>):Null<String>
  {
    if (args == null) return null;

    for (arg in args)
    {
      if (arg == null) continue;

      final trimmed:String = StringTools.trim(arg);
      if (FunkinFileType.fromPath(trimmed) != null) return trimmed;
    }

    return null;
  }

  /**
   * Whether a request handed over by another launch is a file, rather than a `funkin:` link.
   */
  public static function isFileRequest(request:String):Bool
  {
    return FunkinFileType.fromPath(request) != null;
  }

  /**
   * Puts a file on the queue, to be opened as soon as it won't throw away what the player is doing.
   * @param path The absolute path to the file.
   */
  public static function handleFile(path:String):Void
  {
    #if (FEATURE_FILE_ASSOCIATIONS && sys && !mobile)
    focusWindow();
    queue.push(path);
    pumpQueue();
    #end
  }

  #if (FEATURE_FILE_ASSOCIATIONS && sys && !mobile)
  static function onEnterFrame(_:openfl.events.Event):Void
  {
    pumpQueue();
  }

  static function pumpQueue():Void
  {
    if (queue.length == 0) return;

    final path:String = queue[0];

    final type:Null<FunkinFileType> = FunkinFileType.fromPath(path);

    #if FEATURE_CHART_EDITOR
    final chartEditor:Null<funkin.ui.debug.charting.ChartEditorState> = Std.downcast(FlxG.state, funkin.ui.debug.charting.ChartEditorState);
    if (chartEditor != null && type == FunkinFileType.CHART)
    {
      if (chartEditor.subState != null) return;
      queue.shift();
      try
      {
        funkin.ui.debug.charting.handlers.chart.ChartEditorImportExportHandler.loadSongFromFNFCPath(chartEditor, path);
      }
      catch (e)
      {
        funkin.util.WindowUtil.showWarning('Couldn\'t Open Chart', 'Failed to load "${haxe.io.Path.withoutDirectory(path)}":\n$e');
      }
      return;
    }
    #end

    #if FEATURE_ASSET_EDITOR
    final assetEditor:Null<funkin.ui.debug.asseteditor.AssetEditorState> = Std.downcast(FlxG.state, funkin.ui.debug.asseteditor.AssetEditorState);
    if (assetEditor != null && (type == FunkinFileType.STAGE || type == FunkinFileType.CHARACTER || type == FunkinFileType.NOTESTYLE))
    {
      queue.shift();
      funkin.ui.debug.asseteditor.handlers.AssetEditorSaveHandler.openFile(assetEditor, path);
      return;
    }
    #end

    if (!canInterrupt()) return;

    queue.shift();
    if (!FunkinFileOpener.open(path))
    {
      funkin.util.WindowUtil.showWarning('Couldn\'t Open File', 'This version of the game can\'t open "${haxe.io.Path.withoutDirectory(path)}".');
    }
  }

  /**
   * Whether it's reasonable to pull the player away from what they're doing right now.
   */
  static function canInterrupt():Bool
  {
    if (FlxG.state == null) return false;
    if (FlxG.state.subState != null) return false;

    if (Std.isOfType(FlxG.state, funkin.ui.title.TitleState) || Std.isOfType(FlxG.state, funkin.ui.mainmenu.MainMenuState)) return true;
    #if FEATURE_CHART_EDITOR
    if (Std.isOfType(FlxG.state, funkin.ui.debug.charting.ChartEditorState)) return true;
    #end
    #if FEATURE_CAMERA_EDITOR
    if (Std.isOfType(FlxG.state, funkin.ui.debug.cameraeditor.CameraEditorState)) return true;
    #end
    #if FEATURE_ASSET_EDITOR
    if (Std.isOfType(FlxG.state, funkin.ui.debug.asseteditor.AssetEditorState)) return true;
    #end
    return false;
  }

  static function focusWindow():Void
  {
    try
    {
      FlxG.stage.window.focus();
    }
    catch (e:Dynamic)
    {
      trace('Failed to focus the window for an opened file: ${e}');
    }
  }
  #end
}

#if (FEATURE_FILE_ASSOCIATIONS && macos && cpp)
@:nullSafety
@:allow(funkin.util.file.FileAssociationHandler)
private class AppleFileCallbacks
{
  static function onAppleFile(path:cpp.ConstCharStar):Void
  {
    final file:Null<String> = path == null ? null : Std.string(path);
    if (file == null || file == '') return;

    FileAssociationHandler.handleFile(file);
  }
}
#end
