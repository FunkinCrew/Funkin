package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.data.notestyle.NoteStyleData;
import funkin.ui.debug.asseteditor.AssetEditorState;
import funkin.ui.debug.asseteditor.commands.CreateNoteStyleCommand;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.dialogs.Dialog;

/**
 * Dialog for creating a new Note Style.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:build(haxe.ui.macros.ComponentMacros.build('assets/exclude/ui/editors/asset-editor/dialogs/new-notestyle.xml'))
class AssetEditorNewNoteStyleDialog extends Dialog
{
  static final VALID_ID:EReg = ~/^[a-z0-9_-]+$/;

  var noteStyleId:TextField;
  var noteStyleName:TextField;
  var noteStyleAuthor:TextField;
  var noteStyleFallback:TextField;

  var noteStyleError:Label;
  var noteStyleCreate:Button;
  var noteStyleCancel:Button;

  var assetEditorState:AssetEditorState;
  
  var isIdTaken:String->Bool;

  var makeData:(String, String, Null<String>)->NoteStyleData;

  public function new(assetEditorState:AssetEditorState, isIdTaken:String->Bool, makeData:(String, String, Null<String>)->NoteStyleData)
  {
    super();

    this.assetEditorState = assetEditorState;
    this.isIdTaken = isIdTaken;
    this.makeData = makeData;

    noteStyleId.onChange = _ -> validate();
    noteStyleName.onChange = _ -> validate();
    noteStyleFallback.onChange = _ -> validate();

    noteStyleCreate.onClick = _ -> createNoteStyle();
    noteStyleCancel.onClick = _ -> hideDialog(DialogButton.CANCEL);

    validate();
  }

  function validate():Bool
  {
    var id:String = trimmed(noteStyleId);
    var name:String = trimmed(noteStyleName);
    var fallback:String = trimmed(noteStyleFallback);

    var error:Null<String> = null;

    if (id.length == 0) error = 'Enter a Note Style ID.';
    else if (!VALID_ID.match(id)) error = 'IDs can only use lowercase letters, numbers, - and _.';
    else if (isIdTaken(id)) error = 'A Note Style with this ID already exists.';
    else if (name.length == 0) error = 'Enter a name.';
    else if (fallback.length > 0 && !VALID_ID.match(fallback)) error = 'Invalid fallback ID.';
    else if (fallback == id) error = 'A Note Style cannot be its own fallback.';

    noteStyleError.text = error ?? '';
    noteStyleCreate.disabled = error != null;

    return error == null;
  }

  function createNoteStyle():Void
  {
    if (!validate()) return;

    var id:String = trimmed(noteStyleId);
    var name:String = trimmed(noteStyleName);
    var author:String = trimmed(noteStyleAuthor);
    var fallback:String = trimmed(noteStyleFallback);

    var data:NoteStyleData = makeData(
      name,
      author,
      fallback.length > 0 ? fallback : null
    );

    assetEditorState.performCommand(
      new CreateNoteStyleCommand(id, data)
    );

    hideDialog(DialogButton.APPLY);
  }

  static function trimmed(field:TextField):String
  {
    return (field.text ?? '').trim();
  }
}
#end
