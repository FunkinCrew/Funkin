package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.AssetEditorObject;

/**
 * Moves a placed object in the editor.
 */
class MoveObjectCommand implements AssetEditorCommand
{
  var object:AssetEditorObject;
  var from:Array<Float>;
  var to:Array<Float>;

  public function new(object:AssetEditorObject, from:Array<Float>, to:Array<Float>)
  {
    this.object = object;
    this.from = from;
    this.to = to;
  }

  public function execute(state:AssetEditorState):Void
  {
    moveTo(to);
  }

  public function undo(state:AssetEditorState):Void
  {
    moveTo(from);
  }

  function moveTo(position:Array<Float>):Void
  {
    object.moveTo(position[0], position[1]);
    object.character?.originalPosition.set(position[0], position[1]);
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return from[0] != to[0] || from[1] != to[1];
  }

  public function mergeWith(next:AssetEditorCommand):Bool
  {
    return false;
  }

  public function toString():String
  {
    return 'Move "${object.id}"';
  }
}
#end
