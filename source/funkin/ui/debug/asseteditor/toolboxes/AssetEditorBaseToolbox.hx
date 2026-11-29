package funkin.ui.debug.asseteditor.toolboxes;

#if FEATURE_ASSET_EDITOR
import haxe.ui.components.Button;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.core.Screen;

enum AssetEditorToolboxSide
{
  LEFT;
  RIGHT;
}

/**
 * A toolbox in the Asset Editor, pinned to one side.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorBaseToolbox extends Dialog
{
  static final PULL_TAB_WIDTH:Float = 20;
  static final PULL_TAB_HEIGHT:Float = 48;

  /**
   * How far below the menubar the pull tab sits.
   */
  static final PULL_TAB_OFFSET:Float = 8;

  var assetEditorState:AssetEditorState;

  public var side(default, set):AssetEditorToolboxSide = LEFT;

  function set_side(value:AssetEditorToolboxSide):AssetEditorToolboxSide
  {
    side = value;
    // The arrows point the way the toolbox moves.
    collapseButton.text = value == LEFT ? '<' : '>';
    pullTab.text = value == LEFT ? '>' : '<';
    return value;
  }

  /**
   * Whether the toolbox is collapsed, with only its pull tab showing.
   */
  public var collapsed(default, null):Bool = false;

  var collapseButton:Button;

  /**
   * The tab shown while the toolbox is collapsed. Clicking it opens the toolbox.
   */
  var pullTab:Button;

  function new(assetEditorState:AssetEditorState)
  {
    super();

    this.assetEditorState = assetEditorState;
    draggable = false;
    closable = false;
    centerDialog = false;
    autoCenterDialog = false;

    collapseButton = new Button();
    collapseButton.tooltip = 'Collapse';
    collapseButton.verticalAlign = 'center';
    collapseButton.onClick = _ -> setCollapsed(true);
    dialogTitleLabel.percentWidth = 100;
    dialogTitle.addComponent(collapseButton);

    pullTab = new Button();
    pullTab.width = PULL_TAB_WIDTH;
    pullTab.height = PULL_TAB_HEIGHT;
    pullTab.tooltip = 'Expand $title';
    pullTab.onClick = _ -> setCollapsed(false);

    side = LEFT;
  }

  public function setCollapsed(value:Bool):Void
  {
    if (collapsed == value) return;
    collapsed = value;
    hidden = value;
    assetEditorState.playSound(value ? AssetEditorFeedbackHandler.SOUND_WINDOW_EXIT : AssetEditorFeedbackHandler.SOUND_WINDOW_OPEN);

    if (value)
    {
      pullTab.tooltip = 'Expand $title';
      Screen.instance.addComponent(pullTab);
    }
    else
    {
      removePullTab();
      refresh();
    }
  }

  /**
   * Take the pull tab off the screen.
   */
  public function disposePullTab():Void
  {
    removePullTab();
    pullTab.disposeComponent();
  }

  function removePullTab():Void
  {
    if (Screen.instance.rootComponents.contains(pullTab)) Screen.instance.removeComponent(pullTab, false);
  }

  public override function refresh()
  {
  }

  /**
   * Put the toolbox against its side of the editor, below the menubar.
   * @param top Where the menubar ends.
   * @param maxWidth The widest it can be.
   */
  public function pin(top:Float, screenWidth:Float, screenHeight:Float, maxWidth:Float):Void
  {
    maxResizeWidth = maxWidth;
    var targetWidth:Float = Math.max(minResizeWidth ?? 0, Math.min(width, maxWidth));
    var targetHeight:Float = Math.max(0, screenHeight - top);
    var targetLeft:Float = side == LEFT ? 0 : screenWidth - targetWidth;

    if (width != targetWidth) width = targetWidth;
    if (height != targetHeight) height = targetHeight;
    if (this.top != top) this.top = top;
    if (left != targetLeft) left = targetLeft;

    var tabLeft:Float = side == LEFT ? 0 : screenWidth - PULL_TAB_WIDTH;
    var tabTop:Float = top + PULL_TAB_OFFSET;
    if (pullTab.left != tabLeft) pullTab.left = tabLeft;
    if (pullTab.top != tabTop) pullTab.top = tabTop;
  }

  // Only the inner edge resizes it, and only sideways.
  override function canResizeVertically():Bool
  {
    return false;
  }

  override function setResizeEdges(n:Bool, e:Bool, s:Bool, w:Bool)
  {
    super.setResizeEdges(false, side == LEFT && e, false, side == RIGHT && w);
  }
}
#end
