package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.data.notestyle.NoteStyleData;
import funkin.ui.debug.asseteditor.handlers.AssetEditorNoteStyleDataHandler;

/**
 * Edits a Note Style's data.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class EditNoteStyleDataCommand implements AssetEditorCommand
{
  static final MERGE_TIME:Float = 1.0;

  var noteStyleId:String;

  var beforeJson:String;
  var afterJson:String;

  var description:String;
  var mergeKey:Null<String>;
  var lastEditTime:Float;

  public function new(noteStyleId:String, before:NoteStyleData, after:NoteStyleData, description:String, ?mergeKey:String)
  {
    this.noteStyleId = noteStyleId;
    
    this.beforeJson = haxe.Json.stringify(before);
    this.afterJson = haxe.Json.stringify(after);

    this.description = description;
    this.mergeKey = mergeKey;
    this.lastEditTime = haxe.Timer.stamp();
  }

  public function execute(state:AssetEditorState):Void
  {
    AssetEditorNoteStyleDataHandler.applyNoteStyleSnapshot(state, noteStyleId, afterJson);
  }

  public function undo(state:AssetEditorState):Void
  {
    AssetEditorNoteStyleDataHandler.applyNoteStyleSnapshot(state, noteStyleId, beforeJson);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return beforeJson != afterJson;
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    var nextEdit:Null<EditNoteStyleDataCommand> = Std.downcast(next, EditNoteStyleDataCommand);

    if (nextEdit == null || mergeKey == null)
      return false;

    if (nextEdit.mergeKey != mergeKey)
      return false;

    if (nextEdit.noteStyleId != noteStyleId)
      return false;

    if (nextEdit.beforeJson != afterJson)
      return false;

    if (nextEdit.lastEditTime - lastEditTime > MERGE_TIME)
      return false;

    afterJson = nextEdit.afterJson;
    lastEditTime = nextEdit.lastEditTime;

    return true;
  }

  public function toString():String
  {
    return description;
  }
}
#end
