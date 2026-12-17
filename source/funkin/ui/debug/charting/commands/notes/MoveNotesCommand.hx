package funkin.ui.debug.charting.commands.notes;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongDataUtils;
import funkin.data.song.SongNoteDataUtils;
import funkin.ui.debug.charting.commands.ChartEditorCommand;

/**
 * Represents a reversible action to move a set of notes by a given time offset,
 * and shift them by a given number of columns.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class MoveNotesCommand implements ChartEditorCommand
{
  var notes:Array<SongNoteData>;
  var movedNotes:Array<SongNoteData>;
  var offset:Float;
  var columns:Int;
  var setPos:Bool;

  public function new(notes:Array<SongNoteData>, offset:Float, columns:Int, setPos:Bool = false, offsetInSteps:Bool = false)
  {
    this.notes = notes.copy();
    if (offsetInSteps)
    {
      this.offset = Conductor.instance.getStepTimeInMs(offset);
    }
    else
    {
      this.offset = offset;
    }
    this.columns = columns;
    this.setPos = setPos;
    this.movedNotes = [];
  }

  /**
   * Perform the action, moving the notes.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    state.currentSongChartNoteData = SongNoteDataUtils.removeExactNotes(state.currentSongChartNoteData, notes);

    movedNotes = [];

    for (note in notes)
    {
      // Clone the notes to prevent editing from affecting the history.
      var resultNote = note.clone();
      // If setting position, use the offset as the resulting time
      if (setPos)
      {
        resultNote.time = offset.clamp(0, Conductor.instance.getStepTimeInMs(state.lastSnappedGridStep));
      }
      else
      {
        resultNote.time = (resultNote.time + offset).clamp(0, Conductor.instance.getStepTimeInMs(state.lastSnappedGridStep));
      }
      resultNote.data = ChartEditorNoteUtil.gridColumnToNoteData(
        (ChartEditorNoteUtil.noteDataToGridColumn(resultNote.data) + columns).clamp(0, ChartEditorState.STRUMLINE_SIZE * 2 - 1)
      );

      movedNotes.pushUnique(resultNote);
    }

    state.currentSongChartNoteData = state.currentSongChartNoteData.concat(movedNotes);
    for (note in movedNotes) state.pendingMovedNotes.push(note);
    state.currentNoteSelection = movedNotes;

    state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/note-place'));

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;

    state.sortChartData();
  }

  /**
   * Reverse the action, moving the notes back to their original positions.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    state.currentSongChartNoteData = SongNoteDataUtils.removeExactNotes(state.currentSongChartNoteData, movedNotes);
    state.currentSongChartNoteData = state.currentSongChartNoteData.concat(notes);

    state.currentNoteSelection = notes;

    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;

    state.sortChartData();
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
    return (notes.length > 0);
  }

  /**
   * Determines if this command changes the data of the chart.
   * @return Whether the save data of the chart changes from this command and should be accounted for.
   */
  public function markSaveDirty():Bool
  {
    return (notes.length > 0);
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    var len:Int = notes.length;
    return 'Move $len Notes';
  }
}
#end
