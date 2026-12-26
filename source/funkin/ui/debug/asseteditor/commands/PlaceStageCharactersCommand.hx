package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorStageHandler;

/**
 * Puts a stage's characters on it, replacing every other character in the editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class PlaceStageCharactersCommand implements AssetEditorCommand
{
  /**
   * The character types, in the same order as the IDs.
   */
  static final TYPES:Array<CharacterType> = [DAD, GF, BF];

  var stageObject:AssetEditorObject;

  /**
   * The characters to place, as `[opponent, girlfriend, player]`. An empty ID is none.
   */
  var charIds:Array<String>;

  /**
   * The characters placed, kept for redo.
   */
  var placed:Null<Array<AssetEditorObject>> = null;

  /**
   * The characters which were in the editor before, and the layer each was on.
   */
  var replaced:Null<Array<AssetEditorObject>> = null;

  var replacedZIndices:Array<Int> = [];
  var selectionBefore:Array<AssetEditorObject> = [];

  public function new(stageObject:AssetEditorObject, charIds:Array<String>)
  {
    this.stageObject = stageObject;
    this.charIds = charIds.copy();
  }

  public function execute(state:AssetEditorState):Void
  {
    selectionBefore = state.selectedObjects.copy();

    var replaced:Array<AssetEditorObject> = this.replaced ?? state.placedObjects.filter(object -> object.category == CHARACTER);
    this.replaced = replaced;
    replacedZIndices = [for (object in replaced) object.zIndex];

    var placed:Array<AssetEditorObject> = this.placed ?? buildCharacters(state);
    this.placed = placed;

    for (object in replaced) state.removeObject(object);
    for (object in placed) state.addObject(object);
    state.setSelection(state.selectedObjects.filter(selected -> !replaced.contains(selected)));
  }

  function buildCharacters(state:AssetEditorState):Array<AssetEditorObject>
  {
    var built:Array<AssetEditorObject> = [];
    for (i in 0...TYPES.length)
    {
      var charId:String = charIds[i] ?? '';
      if (charId.length == 0) continue;
      var object:Null<AssetEditorObject> = AssetEditorStageHandler.buildStageCharacter(state, stageObject, charId, TYPES[i]);
      if (object != null) built.push(object);
    }
    return built;
  }

  public function undo(state:AssetEditorState):Void
  {
    for (object in placed ?? []) state.removeObject(object);
    var replaced:Array<AssetEditorObject> = this.replaced ?? [];
    for (i in 0...replaced.length) state.addObject(replaced[i], replacedZIndices[i]);
    state.setSelection(selectionBefore.copy());
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return (placed?.length ?? 0) > 0 || (replaced?.length ?? 0) > 0;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    return 'Place Stage Characters';
  }
}
#end
