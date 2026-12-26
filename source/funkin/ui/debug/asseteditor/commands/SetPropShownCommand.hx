package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;

/**
 * Shows or hides a prop.
 */
class SetPropShownCommand implements AssetEditorCommand
{
  var sprite:StageProp;
  var shown:Bool;

  public function new(sprite:StageProp, shown:Bool)
  {
    this.sprite = sprite;
    this.shown = shown;
  }

  public function execute(state:AssetEditorState):Void
  {
    setShown(state, shown);
  }

  public function undo(state:AssetEditorState):Void
  {
    setShown(state, !shown);
  }

  function setShown(state:AssetEditorState, value:Bool):Void
  {
    sprite.visible = value;
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return true;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    return '${shown ? 'Show' : 'Hide'} Prop';
  }
}
#end
