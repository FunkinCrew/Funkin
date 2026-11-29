package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.commands.AssetEditorCommand;

/**
 * Handles commands in the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorCommandHandler
{
  /**
   * The most commands kept in the undo history.
   */
  static final MAX_UNDO_HISTORY:Int = 250;

  /**
   * Perform (or redo) a command, then add it to the undo stack.
   * @param purgeRedoStack Whether to clear the redo stack. `false` when redoing.
   */
  public static function performCommand(state:AssetEditorState, command:AssetEditorCommand, purgeRedoStack:Bool = true):Void
  {
    trace(' ASSET EDITOR '.bold().bg_bright_yellow() + 'Performing command: ' + command.toString());
    command.execute(state);
    if (command.shouldAddToHistory(state))
    {
      // Redoing never merges.
      var last:Null<AssetEditorCommand> = state.undoHistory[state.undoHistory.length - 1];
      if (!purgeRedoStack || last == null || !last.mergeWith(command))
      {
        state.undoHistory.push(command);
        if (state.undoHistory.length > MAX_UNDO_HISTORY) state.undoHistory.splice(0, state.undoHistory.length - MAX_UNDO_HISTORY);
      }
      state.commandHistoryDirty = true;
      AssetEditorAutoSaveHandler.markDirty(state);
      if (purgeRedoStack) state.redoHistory = [];
      AssetEditorFeedbackHandler.playCommandSound(state, command, false);
    }
  }

  /**
   * Undo a command, then add it to the redo stack.
   */
  public static function undoCommand(state:AssetEditorState, command:AssetEditorCommand):Void
  {
    trace(' ASSET EDITOR '.bold().bg_bright_yellow() + 'Undoing command: ' + command.toString());
    command.undo(state);
    // No need to check `shouldAddToHistory()`.
    state.redoHistory.push(command);
    state.commandHistoryDirty = true;
    AssetEditorAutoSaveHandler.markDirty(state);
    AssetEditorFeedbackHandler.playCommandSound(state, command, true);
  }

  public static function undoLastCommand(state:AssetEditorState):Void
  {
    var command:Null<AssetEditorCommand> = state.undoHistory.pop();
    if (command == null)
    {
      trace(' ASSET EDITOR '.bold().bg_bright_yellow() + 'No actions to undo.');
      return;
    }
    undoCommand(state, command);
  }

  public static function redoLastCommand(state:AssetEditorState):Void
  {
    var command:Null<AssetEditorCommand> = state.redoHistory.pop();
    if (command == null)
    {
      trace(' ASSET EDITOR '.bold().bg_bright_yellow() + 'No actions to redo.');
      return;
    }
    performCommand(state, command, false);
  }

  /**
   * Forget every command.
   */
  public static function clearHistory(state:AssetEditorState):Void
  {
    state.undoHistory = [];
    state.redoHistory = [];
    state.commandHistoryDirty = true;
  }

  /**
   * Show the next command to undo and redo in the Edit menu.
   */
  public static function updateUndoRedoMenuItems(state:AssetEditorState):Void
  {
    if (!state.commandHistoryDirty) return;
    state.commandHistoryDirty = false;

    var undoCommand:Null<AssetEditorCommand> = state.undoHistory[state.undoHistory.length - 1];
    state.menubarItemUndo.disabled = undoCommand == null;
    state.menubarItemUndo.text = undoCommand != null ? 'Undo ${undoCommand.toString()}' : 'Undo';

    var redoCommand:Null<AssetEditorCommand> = state.redoHistory[state.redoHistory.length - 1];
    state.menubarItemRedo.disabled = redoCommand == null;
    state.menubarItemRedo.text = redoCommand != null ? 'Redo ${redoCommand.toString()}' : 'Redo';
  }
}
#end
