package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;

/**
 * Locks or unlocks a prop.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class SetPropLockedCommand implements AssetEditorCommand
{
  var sprite:StageProp;
  var locked:Bool;

  public function new(sprite:StageProp, locked:Bool)
  {
    this.sprite = sprite;
    this.locked = locked;
  }

  public function execute(state:AssetEditorState):Void
  {
    setLocked(state, locked);
  }

  public function undo(state:AssetEditorState):Void
  {
    setLocked(state, !locked);
  }

  function setLocked(state:AssetEditorState, value:Bool):Void
  {
    state.lockedProps.remove(sprite);
    if (value) state.lockedProps.push(sprite);
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.onPropLockChanged(sprite);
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
    return '${locked ? 'Lock' : 'Unlock'} Prop';
  }
}
#end
