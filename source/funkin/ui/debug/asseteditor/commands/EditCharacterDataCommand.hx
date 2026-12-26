package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.character.CharacterData;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;

/**
 * Edits a character's data.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class EditCharacterDataCommand implements AssetEditorCommand
{
  /**
   * How close together edits with the same merge key undo as one step, in seconds.
   */
  static final MERGE_TIME:Float = 1.0;

  var charId:String;
  var beforeJson:String;
  var afterJson:String;
  var description:String;
  var mergeKey:Null<String>;
  var lastEditTime:Float;

  /**
   * The animation to show in the Properties toolbox after undoing, and after redoing.
   */
  var animBefore:Null<String>;

  var animAfter:Null<String>;

  /**
   * Whether this has been performed before.
   */
  var performed:Bool = false;

  /**
   * @param mergeKey Edits with the same key in quick succession undo together.
   * @param animAfter The animation being edited after the change, if it's different.
   */
  public function new(charId:String, before:CharacterData, after:CharacterData, description:String, ?mergeKey:String, ?animBefore:String, ?animAfter:String)
  {
    this.charId = charId;
    this.beforeJson = before.serialize(false);
    this.afterJson = after.serialize(false);
    this.description = description;
    this.mergeKey = mergeKey;
    this.animBefore = animBefore;
    this.animAfter = animAfter ?? animBefore;
    this.lastEditTime = haxe.Timer.stamp();
  }

  public function execute(state:AssetEditorState):Void
  {
    AssetEditorCharacterDataHandler.applyCharacterSnapshot(state, charId, afterJson, performed, animAfter);
    performed = true;
  }

  public function undo(state:AssetEditorState):Void
  {
    AssetEditorCharacterDataHandler.applyCharacterSnapshot(state, charId, beforeJson, true, animBefore);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return beforeJson != afterJson;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    var nextEdit:Null<EditCharacterDataCommand> = Std.downcast(next, EditCharacterDataCommand);
    if (nextEdit == null || mergeKey == null) return false;
    if (nextEdit.mergeKey != mergeKey || nextEdit.charId != charId) return false;
    // Only merge an edit which carries on from this one.
    if (nextEdit.beforeJson != afterJson || nextEdit.lastEditTime - lastEditTime > MERGE_TIME) return false;

    afterJson = nextEdit.afterJson;
    animAfter = nextEdit.animAfter;
    lastEditTime = nextEdit.lastEditTime;
    return true;
  }

  public function toString():String
  {
    return description;
  }
}
#end
