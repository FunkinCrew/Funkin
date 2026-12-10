package funkin.ui.debug.charting.commands.song;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.commands.ChartEditorCommand;

/**
 * Represents a reversible action to set the Freeplay preview start and end times.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class SetFreeplayPreviewCommand implements ChartEditorCommand
{
  var previousStartTime:Float = 0;
  var previousEndTime:Float = 0;
  var newStartTime:Null<Float> = null;
  var newEndTime:Null<Float> = null;

  public function new(newStartTime:Null<Float>, newEndTime:Null<Float>)
  {
    this.newStartTime = newStartTime;
    this.newEndTime = newEndTime;
  }

  /**
   * Perform the action, modifying the Freeplay preview start and end times.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    this.previousStartTime = state.currentSongFreeplayPreviewStart;
    this.previousEndTime = state.currentSongFreeplayPreviewEnd;

    if (newStartTime != null) state.currentSongFreeplayPreviewStart = newStartTime;
    if (newEndTime != null) state.currentSongFreeplayPreviewEnd = newEndTime;

    state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
  }

  /**
   * Reverse the action, reverting the Freeplay preview start and end times to the previous value.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    state.currentSongFreeplayPreviewStart = previousStartTime;
    state.currentSongFreeplayPreviewEnd = previousEndTime;

    state.refreshToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT);
  }

  /**
   * Whether the command should display in the undo/redo menu.
   * This should be `false` if no real actions were actually performed.
   *
   * @param state The ChartEditorState to perform the command on.
   * @return Whether the command should be added to the history.
   */
  public function shouldAddToHistory(state:ChartEditorState):Bool
  {
    return (newStartTime != null && newStartTime != previousStartTime) || (newEndTime != null && newEndTime != previousEndTime);
  }

  /**
   * Determines if this command changes the data of the chart.
   * @return Whether the save data of the chart changes from this command and should be accounted for.
   */
  public function markSaveDirty():Bool
  {
    return (newStartTime != null && newStartTime != previousStartTime) || (newEndTime != null && newEndTime != previousEndTime);
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    var setStart = newStartTime != null && newStartTime != previousStartTime;
    var setEnd = newEndTime != null && newEndTime != previousEndTime;

    if (setStart && !setEnd)
    {
      return 'Set Freeplay Preview Start Time';
    }
    else if (setEnd && !setStart)
    {
      return 'Set Freeplay Preview End Time';
    }
    else
    {
      return 'Set Freeplay Preview Start and End Times';
    }
  }
}
#end
