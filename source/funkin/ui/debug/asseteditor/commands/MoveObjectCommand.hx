package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;

/**
 * Moves a placed object in the editor.
 */
class MoveObjectCommand implements AssetEditorCommand
{
  var object:AssetEditorObject;
  var from:Array<Float>;
  var to:Array<Float>;
  var time:Float = haxe.Timer.stamp();

  public function new(object:AssetEditorObject, from:Array<Float>, to:Array<Float>)
  {
    this.object = object;
    this.from = from;
    this.to = to;
  }

  public function execute(state:AssetEditorState):Void
  {
    moveTo(state, to);
  }

  public function undo(state:AssetEditorState):Void
  {
    moveTo(state, from);
  }

  function moveTo(state:AssetEditorState, position:Array<Float>):Void
  {
    object.moveTo(position[0], position[1]);
    object.character?.originalPosition.set(position[0], position[1]);
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refreshWorkspacePosition();
  }

  public function shouldAddToHistory(state:AssetEditorState):Bool
  {
    return from[0] != to[0] || from[1] != to[1];
  }

  /**
   * Merges this command with the next command if they are compatible.
   */
  public function mergeWith(next:AssetEditorCommand):Bool
  {
    var nextMove:Null<MoveObjectCommand> = Std.downcast(next, MoveObjectCommand);
    if (nextMove == null || nextMove.object != object || nextMove.from[0] != to[0] || nextMove.from[1] != to[1]) return false;
    if (nextMove.time - time > 1.0) return false;
    to = nextMove.to;
    time = nextMove.time;
    return true;
  }

  public function toString():String
  {
    return 'Move "${object.id}"';
  }
}
#end
