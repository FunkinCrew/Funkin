package funkin.ui.debug.charting.commands.timing;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongTimeChange;
import funkin.ui.debug.charting.toolboxes.ChartEditorTimingToolbox;
import funkin.ui.debug.charting.commands.ChartEditorCommand;

/**
 * Represents a reversible action to modify a time change in a song.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class ModifyTimeChangeCommand implements ChartEditorCommand
{
  var timeChangeIndex:Int;
  var targetBPM:Float;
  var previousBPM:Float = 100;
  var targetTimeStamp:Float;
  var previousTimeStamp:Float = 0;
  var targetNumerator:Int;
  var previousNumerator:Int = 4;
  var targetDenominator:Int;
  var previousDenominator:Int = 4;

  public function new(timeChangeIndex:Int, targetTimeStamp:Float, targetBPM:Float, targetNumerator:Int, targetDenominator:Int)
  {
    this.timeChangeIndex = timeChangeIndex;
    this.targetTimeStamp = thx.Floats.ceilTo(targetTimeStamp, 4);
    this.targetBPM = thx.Floats.ceilTo(targetBPM, 3);
    this.targetNumerator = targetNumerator;
    this.targetDenominator = targetDenominator;
  }

  /**
   * Perform the action, modifying the time change.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    var timeChanges:Array<SongTimeChange> = state.currentSongMetadata.timeChanges;
    if (timeChanges == null || timeChanges.length == 0)
    {
      previousBPM = 100;
      previousTimeStamp = 0;
      timeChanges = [new SongTimeChange(previousTimeStamp, targetBPM)];
    }
    else
    {
      previousBPM = timeChanges[timeChangeIndex].bpm;
      previousTimeStamp = timeChanges[timeChangeIndex].timeStamp;
      previousNumerator = timeChanges[timeChangeIndex].timeSignatureNum;
      previousDenominator = timeChanges[timeChangeIndex].timeSignatureDen;
      timeChanges[timeChangeIndex].bpm = targetBPM;
      // Clamp the target timestamp to a valid value.
      var previous:Null<SongTimeChange> = timeChanges[timeChangeIndex - 1];
      targetTimeStamp = previous == null ? timeChanges[timeChangeIndex].timeStamp : targetTimeStamp.clamp(
        previous.timeStamp + 1,
        (timeChanges[timeChangeIndex + 1]?.timeStamp ?? state.songLengthInMs) - 1
      );
      timeChanges[timeChangeIndex].timeStamp = targetTimeStamp;
      timeChanges[timeChangeIndex].timeSignatureNum = targetNumerator;
      timeChanges[timeChangeIndex].timeSignatureDen = targetDenominator;
    }

    state.currentSongMetadata.timeChanges = timeChanges;

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.notePreviewViewportBoundsDirty = true;

    var timingToolbox:ChartEditorTimingToolbox = cast state.getToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_TIMING_LAYOUT);

    Conductor.instance.mapTimeChanges(state.currentSongMetadata.timeChanges);

    if (timingToolbox != null) timingToolbox.refreshTimeChangeInputs();

    state.updateSongTime();
    state.updateGridHeight();
    state.moveScrollPositionToSong();
    state.updateTimeSignature();
  }

  /**
   * Reverse the action, restoring the original time change.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    var timeChanges:Array<SongTimeChange> = state.currentSongMetadata.timeChanges;
    if (timeChanges == null || timeChanges.length == 0)
    {
      timeChanges = [new SongTimeChange(previousTimeStamp, targetBPM)];
    }
    else
    {
      timeChanges[timeChangeIndex].bpm = previousBPM;
      timeChanges[timeChangeIndex].timeStamp = previousTimeStamp;
      timeChanges[timeChangeIndex].timeSignatureNum = previousNumerator;
      timeChanges[timeChangeIndex].timeSignatureDen = previousDenominator;
      state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/undo'));
    }

    state.currentSongMetadata.timeChanges = timeChanges;

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.notePreviewViewportBoundsDirty = true;

    var timingToolbox:ChartEditorTimingToolbox = cast state.getToolbox(ChartEditorState.CHART_EDITOR_TOOLBOX_TIMING_LAYOUT);

    Conductor.instance.mapTimeChanges(state.currentSongMetadata.timeChanges);

    if (timingToolbox != null) timingToolbox.refreshTimeChangeInputs(true);

    state.updateSongTime();
    state.updateGridHeight();
    state.moveScrollPositionToSong();
    state.updateTimeSignature();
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
    // This command is undoable. Add to the history if we actually performed an action.
    return (
      targetBPM != previousBPM
      || targetTimeStamp != previousTimeStamp
      || previousNumerator != targetNumerator
      || previousDenominator != targetDenominator
    );
  }

  /**
   * Determines if this command changes the data of the chart.
   * @return Whether the save data of the chart changes from this command and should be accounted for.
   */
  public function markSaveDirty():Bool
  {
    return true;
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    return 'TimeChange ${timeChangeIndex}: ${targetTimeStamp} ms : BPM: ${targetBPM} in ${targetNumerator}/${targetDenominator}';
  }
}
#end
