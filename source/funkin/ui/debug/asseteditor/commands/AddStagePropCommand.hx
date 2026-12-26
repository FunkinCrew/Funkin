package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;

/**
 * Adds a prop to a stage.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AddStagePropCommand implements AssetEditorCommand
{
  var stageObject:AssetEditorObject;
  var prop:StageDataProp;

  /**
   * The prop's sprite, kept for undo and redo.
   */
  var sprite:Null<StageProp>;

  var index:Int = -1;

  /**
   * @param sprite The prop's sprite, if it was already made.
   */
  public function new(stageObject:AssetEditorObject, prop:StageDataProp, ?sprite:StageProp)
  {
    this.stageObject = stageObject;
    this.prop = prop;
    this.sprite = sprite;
  }

  public function execute(state:AssetEditorState):Void
  {
    index = AssetEditorStageHandler.getStagePropCount(stageObject);
    sprite = AssetEditorStageHandler.insertStageProp(state, stageObject, index, prop, sprite);
  }

  public function undo(state:AssetEditorState):Void
  {
    if (index >= 0) AssetEditorStageHandler.removeStageProp(state, stageObject, index);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return sprite != null;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    return 'Add Prop';
  }
}
#end
