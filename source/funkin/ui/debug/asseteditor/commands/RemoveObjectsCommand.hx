package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;

/**
 * Removes objects from the editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class RemoveObjectsCommand implements AssetEditorCommand
{
  var objects:Array<AssetEditorObject>;

  /**
   * The layer of each object.
   */
  var zIndices:Array<Int>;

  var selectionBefore:Array<AssetEditorObject> = [];

  public function new(objects:Array<AssetEditorObject>)
  {
    this.objects = objects.copy();
    this.zIndices = [for (object in objects) object.zIndex];
  }

  public function execute(state:AssetEditorState):Void
  {
    selectionBefore = state.selectedObjects.copy();
    for (object in objects) state.removeObject(object);
    state.setSelection(state.selectedObjects.filter(selected -> !objects.contains(selected)));
    refreshObjectsToolbox(state);
  }

  public function undo(state:AssetEditorState):Void
  {
    for (i in 0...objects.length) state.addObject(objects[i], zIndices[i]);
    state.setSelection(selectionBefore.copy());
    refreshObjectsToolbox(state);
  }

  /**
   * Update the Objects toolbox, which shows the loaded stage.
   */
  function refreshObjectsToolbox(state:AssetEditorState):Void
  {
    if (objects.exists(object -> object.category == STAGE)) AssetEditorToolboxHandler.getObjectsToolbox(state)?.refresh();
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return objects.length > 0;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    return objects.length == 1 ? 'Delete "${objects[0].id}"' : 'Delete ${objects.length} Objects';
  }
}
#end
