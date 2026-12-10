package funkin.ui.debug.asseteditor.commands;

#if FEATURE_ASSET_EDITOR
interface AssetEditorCommand
{
  /**
   * Perform the action.
   */
  public function execute(state:AssetEditorState):Void;

  /**
   * Undo the action. Assume it was the last action performed.
   */
  public function undo(state:AssetEditorState):Void;

  /**
   * Whether to add the command to the undo history. Called after `execute()`.
   * Should be `false` if the command ended up doing nothing.
   */
  public function shouldAddToHistory(state:AssetEditorState):Bool;

  /**
   * Merge the command performed right after this one into it, to undo both as one step.
   * @return Whether `next` was merged.
   */
  public function mergeWith(next:AssetEditorCommand):Bool;

  /**
   * A short description for the Edit menu.
   * `Place "bf"` displays as `Undo Place "bf"`.
   */
  public function toString():String;
}
#end
