package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.commands.AddStagePropCommand;
import funkin.ui.debug.asseteditor.commands.AssetEditorCommand;
import funkin.ui.debug.asseteditor.commands.CreateCharacterCommand;
import funkin.ui.debug.asseteditor.commands.CreateVariationCommand;
import funkin.ui.debug.asseteditor.commands.MoveObjectCommand;
import funkin.ui.debug.asseteditor.commands.PlaceObjectCommand;
import funkin.ui.debug.asseteditor.commands.PlaceStageCharactersCommand;
import funkin.ui.debug.asseteditor.commands.RemoveObjectsCommand;
import funkin.ui.debug.asseteditor.commands.RemoveStagePropCommand;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import haxe.ui.core.Screen;

/**
 * The sounds and mouse cursors of the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:access(funkin.ui.debug.asseteditor.handlers.AssetEditorSelectionHandler)
class AssetEditorFeedbackHandler
{
  static final SOUND_FOLDER:String = 'ui/editors/chart-editor/charting-sounds/';

  public static final SOUND_CLICK_DOWN:String = 'click-down';
  public static final SOUND_CLICK_UP:String = 'click-up';
  public static final SOUND_PLACE:String = 'note-place';
  public static final SOUND_ERASE:String = 'note-erase';
  public static final SOUND_UNDO:String = 'undo';
  public static final SOUND_SNAP:String = 'stretch-snap';
  public static final SOUND_WINDOW_OPEN:String = 'window-open';
  public static final SOUND_WINDOW_EXIT:String = 'window-exit';

  static final CURSOR_GRABBING:String = 'grabbing';
  static final CURSOR_POINTER:String = 'pointer';
  static final CURSOR_CROSSHAIR:String = 'crosshair';

  /**
   * Play one of the editor sounds. Each plays at most once a frame.
   */
  public static function playSound(state:AssetEditorState, name:String):Void
  {
    if (state.soundsPlayedThisFrame.contains(name)) return;
    state.soundsPlayedThisFrame.push(name);
    FunkinSound.playSoundOnce(Paths.sound(SOUND_FOLDER + name));
  }

  /**
   * Play click sounds. Called every frame.
   */
  public static function updateClickSounds(state:AssetEditorState):Void
  {
    if (FlxG.mouse.justPressed || FlxG.mouse.justPressedRight) playSound(state, SOUND_CLICK_DOWN);
    if (FlxG.mouse.justReleased || FlxG.mouse.justReleasedRight) playSound(state, SOUND_CLICK_UP);
  }

  /**
   * Let the sounds play again next frame. Called at the end of every frame.
   */
  public static function endFrame(state:AssetEditorState):Void
  {
    state.soundsPlayedThisFrame.resize(0);
  }

  /**
   * Play the sound for a command being performed or undone.
   */
  public static function playCommandSound(state:AssetEditorState, command:AssetEditorCommand, undo:Bool):Void
  {
    var sound:Null<String> = undo ? SOUND_UNDO : getCommandSound(command);
    if (sound != null) playSound(state, sound);
  }

  /**
   * The sound for a command. Adding and moving use one, removing another, and other edits are quiet.
   */
  static function getCommandSound(command:AssetEditorCommand):Null<String>
  {
    if (Std.isOfType(command, RemoveObjectsCommand) || Std.isOfType(command, RemoveStagePropCommand)) return SOUND_ERASE;
    if (Std.isOfType(command, PlaceObjectCommand)
      || Std.isOfType(command, AddStagePropCommand)
      || Std.isOfType(command, CreateCharacterCommand)
      || Std.isOfType(command, CreateVariationCommand)
      || Std.isOfType(command, PlaceStageCharactersCommand)
      || Std.isOfType(command, MoveObjectCommand)) return SOUND_PLACE;

    // Drags of stage characters, props and offsets are edits named after what they did.
    var description:String = command.toString();
    if (description.startsWith('Move ') || description.startsWith('Drag ')) return SOUND_PLACE;
    return null;
  }

  /**
   * Update the mouse cursor in the viewport. Called every frame.
   */
  @:nullSafety(Off)
  public static function updateViewportCursor(state:AssetEditorState):Void
  {
    var view = state.mainView;
    if (view == null || state.viewportPanning) return;

    var cursor:Null<String> = getViewportCursor(state);
    if (!state.viewportCursorDirty && cursor == state.viewportCursor) return;
    state.viewportCursorDirty = false;
    state.viewportCursor = cursor;
    view.customStyle.cursor = cursor;
    view.invalidateComponentStyle();
    if (!state.isCursorOverHaxeUI && state.isCursorInViewport()) Screen.instance.setCursor(cursor ?? 'default');
  }

  static function getViewportCursor(state:AssetEditorState):Null<String>
  {
    if (state.gameCameraDragOffset != null
      || state.moveDragObject != null
      || state.isDraggingOffset
      || state.buildDragType != null
      || state.buildDragPropIndex >= 0) return CURSOR_GRABBING;
    if (state.placingCharacterId != null) return CURSOR_CROSSHAIR;

    // Only look again when something could have changed.
    var changed:Bool = FlxG.mouse.justMoved
      || FlxG.mouse.justPressed
      || FlxG.mouse.justReleased
      || FlxG.keys.justPressed.ANY
      || FlxG.keys.justReleased.ANY;
    if (changed) state.viewportHoverCursor = getHoverCursor(state);
    return state.viewportHoverCursor;
  }

  static function getHoverCursor(state:AssetEditorState):Null<String>
  {
    if (state.isCursorOverHaxeUI || !state.isCursorInViewport() || state.isModalDialogOpen) return null;

    if (state.gameCameraShown && !FlxG.keys.pressed.SHIFT)
    {
      var mouse = FlxG.mouse.getWorldPosition(state.camView);
      var over:Bool = state.isOverGameCamera(mouse.x, mouse.y);
      mouse.put();
      return over ? CURSOR_POINTER : null;
    }

    if (FlxG.keys.pressed.SHIFT) return CURSOR_CROSSHAIR;

    var x:Float = FlxG.mouse.gameX;
    var y:Float = FlxG.mouse.gameY;
    var toolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    if (toolbox != null && toolbox.isBuildTabActive()) return isOverBuildItem(state, x, y) ? CURSOR_POINTER : null;

    // With nothing selected a click selects. Otherwise only the selection can be grabbed.
    var hovered:Null<AssetEditorObject> = state.selectedObjects.length == 0 ? AssetEditorSelectionHandler.getObjectAtPoint(state, x, y,
      false) : AssetEditorSelectionHandler.getSelectedObjectAtPoint(state, x, y);
    return hovered != null ? CURSOR_POINTER : null;
  }

  /**
   * Whether a prop or character of the stage in the Build tab is under a point on the screen.
   */
  static function isOverBuildItem(state:AssetEditorState, x:Float, y:Float):Bool
  {
    var stageObject:Null<AssetEditorObject> = AssetEditorSelectionHandler.getSelectedObject(state);
    if (stageObject == null || stageObject.category != STAGE) return false;
    var stage:Stage = cast stageObject.sprite;

    for (object in state.placedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character == null || object.parentStage != stage || !object.alive || !character.visible) continue;
      if (AssetEditorSelectionHandler.hitsSprite(state, character, x, y)) return true;
    }
    return AssetEditorSelectionHandler.getPropsAtPoint(state, stage, x, y, false).length > 0;
  }
}
#end
