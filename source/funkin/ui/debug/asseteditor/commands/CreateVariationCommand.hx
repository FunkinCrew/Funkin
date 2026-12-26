package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.character.CharacterData;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorObjectsToolbox;

/**
 * Adds a variation of a character.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class CreateVariationCommand implements AssetEditorCommand
{
  var parentId:String;
  var variationId:String;
  var data:CharacterData;

  public function new(parentId:String, variationId:String, data:CharacterData)
  {
    this.parentId = parentId;
    this.variationId = variationId;
    this.data = data;
  }

  public function execute(state:AssetEditorState):Void
  {
    AssetEditorCharacterDataHandler.createVariation(state, parentId, variationId, data);

    var objectsToolbox:Null<AssetEditorObjectsToolbox> = AssetEditorToolboxHandler.getObjectsToolbox(state);
    if (objectsToolbox != null)
    {
      objectsToolbox.reloadEntries();
      objectsToolbox.selectEntry(CHARACTER, variationId);
    }
  }

  public function undo(state:AssetEditorState):Void
  {
    if (state.placingCharacterId == variationId) state.cancelPlacement();
    AssetEditorCharacterDataHandler.removeCreatedCharacter(state, variationId);
    AssetEditorToolboxHandler.getObjectsToolbox(state)?.reloadEntries();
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
    return 'Create Variation "$variationId"';
  }
}
#end
