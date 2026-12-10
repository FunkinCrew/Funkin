package funkin.ui.debug.charting.commands.comments;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.commands.ChartEditorCommand;
import funkin.ui.debug.charting.components.comments.ChartEditorPatternPreview.ChartEditorPlacedPattern;

/**
 * Represents a reversible action to apply the pattern of every comment in the difficulty at once.
 */
@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class ApplyAllCommentPatternsCommand implements ChartEditorCommand
{
  var commands:Array<ApplyCommentPatternCommand> = [];

  public function new(state:ChartEditorState)
  {
    var preview = state.patternPreview;
    if (preview == null) return;

    var placed:Array<ChartEditorPlacedPattern> = [];
    for (comment in state.currentSongChartCommentData)
    {
      var entry:Null<ChartEditorPlacedPattern> = preview.placePattern(comment);
      if (entry != null) placed.push(entry);
    }
    placed.sort((a, b) -> a.startMs < b.startMs ? -1 : (a.startMs > b.startMs ? 1 : 0));
    commands = [for (entry in placed) new ApplyCommentPatternCommand(entry, false)];
  }

  /**
   * Perform the action, applying every pattern in order.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function execute(state:ChartEditorState):Void
  {
    if (commands.length == 0) return;
    for (command in commands)
    {
      command.execute(state);
    }
    state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/note-place'));
  }

  /**
   * Reverse the action, taking the patterns back out from last to first.
   *
   * @param state The ChartEditorState to perform the command on.
   */
  public function undo(state:ChartEditorState):Void
  {
    var index:Int = commands.length;
    while (index-- > 0)
    {
      commands[index].undo(state);
    }
    state.playSound(Paths.sound('ui/editors/chart-editor/charting-sounds/undo'));
  }

  /**
   * Whether the command should be added to the history.
   *
   * @param state The ChartEditorState to perform the command on.
   * @return Whether the command should be added to the history.
   */
  public function shouldAddToHistory(state:ChartEditorState):Bool
  {
    return commands.length > 0;
  }

  /**
   * Convert the action to a string. Used to display the action in the undo/redo history.
   * @return This command, as a readable string.
   */
  public function toString():String
  {
    return commands.length == 1 ? 'Accept 1 Comment' : 'Accept ${commands.length} Comments';
  }
}
#end
