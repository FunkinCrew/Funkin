package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;

/**
 * Edits a stage's data.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class EditStageDataCommand implements AssetEditorCommand
{
  /**
   * How close together edits with the same merge key undo as one step, in seconds.
   */
  static final MERGE_TIME:Float = 1.0;

  var stageObject:AssetEditorObject;
  var beforeJson:String;
  var afterJson:String;
  var description:String;
  var mergeKey:Null<String>;
  var lastEditTime:Float;

  /**
   * Whether this has been performed before.
   */
  var performed:Bool = false;

  /**
   * @param mergeKey Edits with the same key in quick succession undo together.
   */
  public function new(stageObject:AssetEditorObject, before:StageData, after:StageData, description:String, ?mergeKey:String)
  {
    this.stageObject = stageObject;
    this.beforeJson = before.serialize(false);
    this.afterJson = after.serialize(false);
    this.description = description;
    this.mergeKey = mergeKey;
    this.lastEditTime = haxe.Timer.stamp();
  }

  public function execute(state:AssetEditorState):Void
  {
    AssetEditorStageHandler.applyStageSnapshot(state, stageObject, afterJson, performed);
    performed = true;
  }

  public function undo(state:AssetEditorState):Void
  {
    AssetEditorStageHandler.applyStageSnapshot(state, stageObject, beforeJson, true);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return beforeJson != afterJson;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    var nextEdit:Null<EditStageDataCommand> = Std.downcast(next, EditStageDataCommand);
    if (nextEdit == null || mergeKey == null) return false;
    if (nextEdit.mergeKey != mergeKey || nextEdit.stageObject != stageObject) return false;
    // Only merge an edit which carries on from this one.
    if (nextEdit.beforeJson != afterJson || nextEdit.lastEditTime - lastEditTime > MERGE_TIME) return false;

    afterJson = nextEdit.afterJson;
    lastEditTime = nextEdit.lastEditTime;
    return true;
  }

  public function toString():String
  {
    return description;
  }
}
#end
