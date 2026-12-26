package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorBaseToolbox;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorObjectsToolbox;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.menus.Menu;
import haxe.ui.core.Screen;
import haxe.ui.focus.FocusManager;

/**
 * Handles the opening and closing of toolboxes in the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorToolboxHandler
{
  /**
   * The widest a toolbox can be, as a part of the editor's width.
   */
  static final MAX_TOOLBOX_WIDTH_RATIO:Float = 0.4;

  /**
   * The Objects toolbox, if it was opened before.
   */
  public static function getObjectsToolbox(state:AssetEditorState):Null<AssetEditorObjectsToolbox>
  {
    return cast state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_OBJECTS);
  }

  /**
   * The Properties toolbox, if it was opened before.
   */
  public static function getPropertiesToolbox(state:AssetEditorState):Null<AssetEditorPropertiesToolbox>
  {
    return cast state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES);
  }

  /**
   * Show or hide a toolbox.
   */
  public static function setToolboxState(state:AssetEditorState, id:String, shown:Bool):Void
  {
    var existing:Null<Dialog> = state.activeToolboxes.get(id);
    if (shown && (Std.downcast(existing, AssetEditorBaseToolbox)?.collapsed ?? false)) return;
    var isShown:Bool = existing != null && !existing.hidden && Screen.instance.rootComponents.contains(existing);
    if (shown == isShown) return;

    if (shown) showToolbox(state, id);
    else
      hideToolbox(state, id);
  }

  public static function showToolbox(state:AssetEditorState, id:String):Void
  {
    var toolbox:Null<Dialog> = state.activeToolboxes.get(id) ?? initToolbox(state, id);
    if (toolbox == null)
    {
      trace('AssetEditorToolboxHandler.showToolbox() - Could not retrieve toolbox: $id');
      return;
    }

    pinToolboxes(state);
    toolbox.showDialog(false);
    clearHaxeUIFocus();
    AssetEditorFeedbackHandler.playSound(state, AssetEditorFeedbackHandler.SOUND_WINDOW_OPEN);

    // Keep open menus above the toolbox.
    for (component in Screen.instance.rootComponents)
    {
      if (Std.isOfType(component, Menu)) Screen.instance.moveComponentToFront(component);
    }

    cast(toolbox, AssetEditorBaseToolbox).refresh();
  }

  public static function hideToolbox(state:AssetEditorState, id:String):Void
  {
    var toolbox:Null<Dialog> = state.activeToolboxes.get(id);
    if (toolbox == null) return;

    clearHaxeUIFocus();
    toolbox.hideDialog(DialogButton.CANCEL);
    AssetEditorFeedbackHandler.playSound(state, AssetEditorFeedbackHandler.SOUND_WINDOW_EXIT);
  }

  public static function initToolbox(state:AssetEditorState, id:String):Null<Dialog>
  {
    var toolbox:Null<AssetEditorBaseToolbox> = switch (id)
    {
      case AssetEditorState.ASSET_EDITOR_TOOLBOX_OBJECTS:
        setupToolbox(AssetEditorObjectsToolbox.build(state), LEFT, 240);
      case AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES:
        setupToolbox(AssetEditorPropertiesToolbox.build(state), RIGHT, 320);
      default:
        trace('AssetEditorToolboxHandler.initToolbox() - Unknown toolbox ID: $id');
        null;
    }

    if (toolbox != null) state.activeToolboxes.set(id, toolbox);
    return toolbox;
  }

  static function setupToolbox(toolbox:AssetEditorBaseToolbox, side:AssetEditorToolboxSide, minWidth:Float):AssetEditorBaseToolbox
  {
    toolbox.side = side;
    toolbox.minResizeWidth = minWidth;
    toolbox.destroyOnClose = false;
    toolbox.renderCache = new funkin.ui.haxeui.ComponentRenderCache();
    toolbox.resizable = true;
    return toolbox;
  }

  /**
   * Put every toolbox against its side of the editor, below the menubar.
   */
  public static function pinToolboxes(state:AssetEditorState):Void
  {
    var top:Float = state.menubar.height ?? 0;
    var screenWidth:Float = Screen.instance.width;
    var screenHeight:Float = Screen.instance.height;
    for (toolbox in state.activeToolboxes)
    {
      var pinned:Null<AssetEditorBaseToolbox> = Std.downcast(toolbox, AssetEditorBaseToolbox);
      if (pinned != null) pinned.pin(top, screenWidth, screenHeight, screenWidth * MAX_TOOLBOX_WIDTH_RATIO);
    }
  }

  /**
   * Dispose every toolbox.
   */
  public static function destroyAllToolboxes(state:AssetEditorState):Void
  {
    for (toolbox in state.activeToolboxes)
    {
      Std.downcast(toolbox, AssetEditorBaseToolbox)?.disposePullTab();
      toolbox.disposeComponent();
    }
    state.activeToolboxes.clear();
  }

  static function clearHaxeUIFocus():Void
  {
    @:nullSafety(Off) {
      final f = FocusManager.instance.focus;
      if (f != null) f.focus = false;
    }
  }
}
#end
