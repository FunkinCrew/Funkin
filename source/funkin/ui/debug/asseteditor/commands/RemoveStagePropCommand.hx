package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;

/**
 * Takes a prop off a stage.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class RemoveStagePropCommand implements AssetEditorCommand
{
  var stageObject:AssetEditorObject;
  var index:Int;

  /**
   * What was taken off, kept for undo.
   */
  var prop:Null<StageDataProp> = null;

  var sprite:Null<StageProp> = null;

  /**
   * @param index The prop's index in the stage data.
   */
  public function new(stageObject:AssetEditorObject, index:Int)
  {
    this.stageObject = stageObject;
    this.index = index;
  }

  public function execute(state:AssetEditorState):Void
  {
    var removed = AssetEditorStageHandler.removeStageProp(state, stageObject, index);
    if (removed == null) return;
    prop = removed.prop;
    sprite = removed.sprite;
  }

  public function undo(state:AssetEditorState):Void
  {
    if (prop != null) AssetEditorStageHandler.insertStageProp(state, stageObject, index, prop, sprite);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return prop != null;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    var name:Null<String> = prop?.name;
    return name != null && name.length > 0 ? 'Remove Prop "$name"' : 'Remove Prop';
  }
}
#end
