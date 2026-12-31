package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.util.FlxTimer;
import funkin.data.stage.StageRegistry;
import funkin.input.Cursor;
import funkin.play.stage.Stage;
import funkin.util.FileUtil;
import haxe.ui.containers.Box;
import haxe.ui.components.Label;
import haxe.ui.components.Link;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.Toolkit;
import haxe.ui.core.Screen;
import haxe.ui.events.UIEvent;
import haxe.ui.containers.dialogs.Dialog.DialogEvent;

/**
 * The dialog shown when the Asset Editor opens.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.macros.ComponentMacros.build('assets/exclude/ui/editors/asset-editor/dialogs/welcome.xml'))
class AssetEditorWelcomeDialog extends Dialog
{
  static final DIM_STYLE:String = 'color: #888888;';

  /**
   * How much of the screen the dialog covers.
   */
  static final SCREEN_WIDTH_RATIO:Float = 0.75;
  static final SCREEN_HEIGHT_RATIO:Float = 0.8;

  static final MIN_WIDTH:Float = 640;
  static final MIN_HEIGHT:Float = 420;

  var welcomeNewCharacter:Link;
  var welcomeNewStage:Link;
  var welcomeNewNoteStyle:Link;
  var welcomeStartEmpty:Link;
  var welcomeOpenCharacter:Link;
  var welcomeOpenStage:Link;
  var welcomeOpenNoteStyle:Link;
  var welcomeRestoreBackup:Link;
  var welcomeStageSearch:TextField;
  var welcomeStageList:VBox;
  var welcomeDropBox:Box;
  var assetEditorState:AssetEditorState;

  /**
   * Every stage in the registry, sorted by name.
   */
  var stages:Array<{id:String, name:String}> = [];

  public function new(assetEditorState:AssetEditorState)
  {
    super();

    this.assetEditorState = assetEditorState;
    this.draggable = false;
    this.closable = true;

    welcomeNewCharacter.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.onNewCharacter(null);
    };
    welcomeNewStage.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.onNewStage(null);
    };
    welcomeNewNoteStyle.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.onNewNoteStyle(null);
    };
    welcomeOpenCharacter.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.openCharacterFile();
    };
    welcomeOpenStage.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.openStageFile();
    };
    welcomeOpenNoteStyle.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      assetEditorState.openNoteStyleFile(null);
    };
    welcomeStartEmpty.onClick = _ -> hideDialog(DialogButton.CANCEL);

    var backupFolder:Null<String> = funkin.ui.debug.asseteditor.handlers.AssetEditorSaveHandler.getLatestBackupFolder();
    if (backupFolder != null)
    {
      welcomeRestoreBackup.text = 'Restore Backup (${haxe.io.Path.withoutDirectory(backupFolder)})';
      welcomeRestoreBackup.hidden = false;
    }
    welcomeRestoreBackup.onClick = function(_)
    {
      hideDialog(DialogButton.CANCEL);
      funkin.ui.debug.asseteditor.handlers.AssetEditorSaveHandler.restoreLatestBackup(assetEditorState);
    };
    welcomeDropBox.onMouseOver = function(_)
    {
      welcomeDropBox.swapClass('upload-bg', 'upload-bg-hover');
      Cursor.cursorMode = Pointer;
    };
    welcomeDropBox.onMouseOut = function(_)
    {
      welcomeDropBox.swapClass('upload-bg-hover', 'upload-bg');
      Cursor.cursorMode = Default;
    };
    welcomeDropBox.onClick = function(_)
    {
      FileUtil.browseForFile('Open Character or Stage', [FileUtil.FILE_FILTER_FNFCHAR, FileUtil.FILE_FILTER_FNFS], function(file)
      {
        var path:Null<String> = file.fullPath;
        if (path != null) openFile(path);
      });
    };
    #if (desktop || (js && html5))
    FlxG.stage.window.onDropFile.add(onDropFile);
    registerEvent(DialogEvent.DIALOG_CLOSED, function(_)
    {
      FlxG.stage.window.onDropFile.remove(onDropFile);
      Cursor.cursorMode = Default;
    });
    #end
    welcomeStageSearch.onChange = (_:UIEvent) -> rebuildStageList();

    for (stageId in StageRegistry.instance.listEntryIds())
    {
      var stage:Null<Stage> = StageRegistry.instance.fetchEntry(stageId);
      stages.push({id: stageId, name: stage?.stageName ?? stageId});
    }
    stages.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));

    fitToScreen();
    rebuildStageList();
  }

  function onDropFile(file:lime.utils.DroppedFile, state:String, x:Float, y:Float):Void
  {
    new FlxTimer().start(0.01, function(_)
    {
      if (welcomeDropBox.hitTest(FlxG.mouse.viewX, FlxG.mouse.viewY)) openFile(file.path);
    });
  }

  function openFile(path:String):Void
  {
    if (assetEditorState.canOpenFile(path)) hideDialog(DialogButton.APPLY);
    assetEditorState.openFile(path);
  }

  /**
   * Size the dialog to the screen.
   */
  public function fitToScreen():Void
  {
    var newWidth:Float = Math.max(MIN_WIDTH, Screen.instance.width * SCREEN_WIDTH_RATIO);
    var newHeight:Float = Math.max(MIN_HEIGHT, Screen.instance.height * SCREEN_HEIGHT_RATIO);
    if (width == newWidth && height == newHeight) return;
    width = newWidth;
    height = newHeight;
    if (welcomeStageList.numComponents > 0) Toolkit.callLater(rebuildStageList);
  }

  /**
   * Fill the stage list, filtered by the search bar.
   */
  function rebuildStageList():Void
  {
    welcomeStageList.removeAllComponents();

    var query:String = (welcomeStageSearch.text ?? '').trim().toLowerCase();
    var anyShown:Bool = false;
    for (stage in stages)
    {
      if (!stage.name.toLowerCase().contains(query) && !stage.id.toLowerCase().contains(query)) continue;
      anyShown = true;
      welcomeStageList.addComponent(buildStageRow(stage.id, stage.name));
    }

    if (!anyShown)
    {
      var empty:Label = new Label();
      empty.text = query.length > 0 ? 'No stages match "${welcomeStageSearch.text.trim()}".' : 'No stages found.';
      empty.styleString = DIM_STYLE;
      welcomeStageList.addComponent(empty);
    }
  }

  function buildStageRow(stageId:String, stageName:String):HBox
  {
    var row:HBox = new HBox();
    row.percentWidth = 100;

    var link:Link = new Link();
    link.text = stageName;
    link.percentWidth = 100;
    link.onClick = function(_)
    {
      // Closed first, since loading can open a dialog of its own.
      hideDialog(DialogButton.APPLY);
      assetEditorState.loadStage(stageId);
    };
    row.addComponent(link);

    var id:Label = new Label();
    id.text = stageId;
    id.styleString = DIM_STYLE;
    row.addComponent(id);

    return row;
  }
}
#end
