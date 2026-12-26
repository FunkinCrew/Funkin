package funkin.ui.debug.charting.commands.comments;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongNoteData;
import funkin.ui.debug.charting.commands.ChartEditorCommand;
import funkin.ui.debug.charting.components.comments.ChartEditorPatternPreview.ChartEditorPlacedPattern;

/**
 * Replaces all notes in the area of a comment pattern with the notes from that pattern.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class ApplyCommentPatternCommand implements ChartEditorCommand
{
  static final EDGE_TOLERANCE:Float = 3;

  var placed:ChartEditorPlacedPattern;
  var removedNotes:Array<SongNoteData> = [];

  /**
   * Off when the command runs as part of a batch, which plays one sound for all of them.
   */
  var playSounds:Bool;

  public function new(placed:ChartEditorPlacedPattern, playSounds:Bool = true)
  {
    this.placed = placed;
    this.playSounds = playSounds;
  }

  /**
   * Perform the action, swapping the old notes for the pattern.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    var startMs:Float = placed.startMs - EDGE_TOLERANCE;
    var endMs:Float = placed.lastMs + EDGE_TOLERANCE;
    var player:Bool = placed.pattern.hasPlayer;
    var opponent:Bool = placed.pattern.hasOpponent;

    removedNotes = [];
    var keptNotes:Array<SongNoteData> = [];
    for (note in state.currentSongChartNoteData)
    {
      var isPlayer:Bool = note.data < ChartEditorState.STRUMLINE_SIZE;
      var isOpponent:Bool = !isPlayer && note.data < ChartEditorState.STRUMLINE_SIZE * 2;
      var replaced:Bool = note.time >= startMs && note.time <= endMs &&((player && isPlayer) || (opponent && isOpponent));
      if (replaced)
      {
        removedNotes.push(note);
      }
      else
      {
        keptNotes.push(note);
      }
    }

    state.currentSongChartNoteData = keptNotes.concat(placed.notes);
    state.currentNoteSelection = [];
    state.currentEventSelection = [];

    state.currentSongChartCommentData.remove(placed.comment);
    state.commentItems.deselect(placed.comment);
    state.commentDisplayDirty = true;

    if (playSounds) state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/note-place'));

    state.saveDataDirty = true;
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.noteTooltipsDirty = true;

    state.sortChartData();
  }

  /**
   * Reverse the action, taking the pattern out and putting the old notes back.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    var added:Array<SongNoteData> = placed.notes;
    state.currentSongChartNoteData = state.currentSongChartNoteData.filter(note -> !added.contains(note)).concat(removedNotes);
    state.currentNoteSelection = [];
    state.currentEventSelection = [];

    if (!state.currentSongChartCommentData.contains(placed.comment)) state.currentSongChartCommentData.push(placed.comment);
    state.commentDisplayDirty = true;

    if (playSounds) state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/undo'));

    state.saveDataDirty = true;
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.noteTooltipsDirty = true;

    state.sortChartData();
  }

  /**
   * Determine whether the command should be added to the history.
   *
   * @param state The ChartEditorState to perform the command on.
   * @return Whether the command should be added to the history.
   */
  public function shouldAddToHistory(state:ChartEditorState):Bool
  {
    return placed.notes.length > 0 || removedNotes.length > 0;
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    return 'Apply Comment Pattern';
  }
}
#end
