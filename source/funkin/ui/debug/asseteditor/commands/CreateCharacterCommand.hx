package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.character.CharacterData;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorObjectsToolbox;

/**
 * Adds a character made with New Character.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class CreateCharacterCommand implements AssetEditorCommand
{
  var charId:String;
  var data:CharacterData;
  var texture:AssetEditorCharacterTexture;
  var extraTextures:Array<AssetEditorCharacterTexture>;

  public function new(charId:String, data:CharacterData, texture:AssetEditorCharacterTexture, ?extraTextures:Array<AssetEditorCharacterTexture>)
  {
    this.charId = charId;
    this.data = data;
    this.texture = texture;
    this.extraTextures = extraTextures ?? [];
  }

  public function execute(state:AssetEditorState):Void
  {
    // The same data is put back on redo.
    state.createCharacter(charId, data, texture, extraTextures);

    var objectsToolbox:Null<AssetEditorObjectsToolbox> = AssetEditorToolboxHandler.getObjectsToolbox(state);
    if (objectsToolbox != null)
    {
      objectsToolbox.reloadEntries();
      objectsToolbox.selectEntry(CHARACTER, charId);
    }
  }

  public function undo(state:AssetEditorState):Void
  {
    if (state.placingCharacterId == charId) state.cancelPlacement();
    state.removeCreatedCharacter(charId);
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
    return 'Create Character "$charId"';
  }
}
#end
