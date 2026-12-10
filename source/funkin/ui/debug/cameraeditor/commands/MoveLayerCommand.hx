package funkin.ui.debug.cameraeditor.commands;

#if FEATURE_CAMERA_EDITOR
import funkin.ui.haxeui.components.editors.timeline.TimelineEventBlock;
import funkin.ui.haxeui.components.editors.timeline.TimelineLayerData;

/**
 * Represents a reversible action to move a layer to a different spot in the timeline.
 */
@:access(funkin.ui.debug.cameraeditor.CameraEditorState)
class MoveLayerCommand implements CameraEditorCommand
{
  var layer:TimelineLayerData;
  var fromIndex:Int;
  var toIndex:Int;

  public function new(layer:TimelineLayerData, fromIndex:Int, toIndex:Int)
  {
    this.layer = layer;
    this.fromIndex = fromIndex;
    this.toIndex = toIndex;
  }

  /**
   * Perform the action, moving the layer to its new spot.
   *
   * @param state The CameraEditorState to perform the command on.
   */
  public function execute(state:CameraEditorState):Void
  {
    move(state, toIndex);
    state.playEditSound('ui/editors/chart-editor/charting-sounds/note-place');
  }

  /**
   * Reverse the action, putting the layer back where it was.
   *
   * @param state The CameraEditorState to perform the command on.
   */
  public function undo(state:CameraEditorState):Void
  {
    move(state, fromIndex);
    state.playEditSound('ui/editors/chart-editor/charting-sounds/undo');
  }

  function move(state:CameraEditorState, target:Int):Void
  {
    var viewport = state.timeline.viewport;
    var layers:Array<TimelineLayerData> = viewport.layers;
    var current:Int = layers.indexOf(layer);
    if (current < 0) return;
    if (target < 0) target = 0;
    if (target > layers.length - 1) target = layers.length - 1;
    if (current == target) return;

    var selected:Null<TimelineLayerData> = layers[viewport.selectedLayerIndex];
    var movedBlocks:Array<TimelineEventBlock> = viewport.eventBlocks.filter(b -> b.layerIndex == current);

    layers.remove(layer);
    viewport.remapForRemove(current);
    layers.insert(target, layer);
    viewport.remapForInsert(target);
    for (block in movedBlocks) block.layerIndex = target;

    if (selected != null) viewport.selectedLayerIndex = layers.indexOf(selected);

    state.timeline.layerPanel.moveLayerRow(layer, target);
    viewport.refreshBlockVisuals();
    viewport.easeLayerVisible(target);

    state.saved = false;
  }

  /**
   * Whether the command should display in the undo/redo menu.
   *
   * @param state The CameraEditorState to perform the command on.
   * @return Whether the command should be added to the history.
   */
  public function shouldAddToHistory(state:CameraEditorState):Bool
  {
    return fromIndex != toIndex;
  }

  public function toString():String
  {
    return 'Move Layer "${layer.name}"';
  }
}
#end
