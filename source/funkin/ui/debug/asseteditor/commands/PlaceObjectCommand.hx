package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.AssetEditorObject;

/**
 * Places an object in the editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class PlaceObjectCommand implements AssetEditorCommand
{
  var object:AssetEditorObject;

  /**
   * The layer the object was placed on.
   */
  var zIndex:Null<Int> = null;

  public function new(object:AssetEditorObject)
  {
    this.object = object;
  }

  public function execute(state:AssetEditorState):Void
  {
    state.addObject(object, zIndex);
    zIndex = object.zIndex;
  }

  public function undo(state:AssetEditorState):Void
  {
    state.removeObject(object);
    state.setSelection(state.selectedObjects.filter(selected -> selected != object));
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
    return 'Place "${object.id}"';
  }
}
#end
