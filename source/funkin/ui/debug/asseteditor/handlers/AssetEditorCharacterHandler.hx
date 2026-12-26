package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.math.FlxPoint;
import funkin.data.character.CharacterRegistry;
import funkin.play.character.BaseCharacter;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.commands.PlaceObjectCommand;
import funkin.util.InputUtil;
import haxe.ui.core.Screen;

/**
 * Handles the placement of characters in the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorCharacterHandler
{
  /**
   * The asset types a character can depend on.
   */
  static final CHARACTER_ASSET_TYPES:Array<AssetType> = [IMAGE, XML, JSON, TEXT];

  /**
   * How opaque the preview of the character being placed is.
   */
  static final GHOST_ALPHA:Float = 0.5;

  /**
   * Start placing a character, once its assets are loaded.
   */
  public static function beginCharacterPlacement(state:AssetEditorState, charId:String):Void
  {
    if (state.placingCharacterId == charId) return;

    cancelPlacement(state, false);
    state.placingCharacterId = charId;
    var request:Int = state.placementRequest;

    if (AssetEditorCharacterDataHandler.isCreatedCharacter(state, charId))
    {
      spawnGhost(state);
      return;
    }

    var assetPaths:Array<AssetPath> = [];
    for (type in CHARACTER_ASSET_TYPES) assetPaths.append(CharacterRegistry.instance.queryAssets(type, charId));

    AssetEditorLoadingHandler.loadAssets(state, assetPaths, function()
    {
      if (request == state.placementRequest) spawnGhost(state);
    });
  }

  /**
   * Stop placing a character, and remove its preview.
   * @param clearSelection Whether to deselect the character in the Objects toolbox too.
   */
  public static function cancelPlacement(state:AssetEditorState, clearSelection:Bool = true):Void
  {
    state.placementRequest++;
    state.placingCharacterId = null;

    var ghost:Null<BaseCharacter> = state.placementGhost;
    if (ghost != null)
    {
      state.remove(ghost, true);
      ghost.destroy();
      state.placementGhost = null;
    }

    if (clearSelection) AssetEditorToolboxHandler.getObjectsToolbox(state)?.clearSelection();
  }

  /**
   * Move the placement preview to the cursor, and place it on click.
   */
  public static function updateCharacterPlacement(state:AssetEditorState):Void
  {
    if (state.placingCharacterId == null) return;

    if (FlxG.mouse.justPressedRight && !state.isCursorOverHaxeUI)
    {
      cancelPlacement(state);
      return;
    }

    var ghost:Null<BaseCharacter> = state.placementGhost;
    if (ghost == null) return; // Still loading.

    var inViewport:Bool = !state.isCursorOverHaxeUI && isCursorInViewport(state);
    ghost.visible = inViewport;
    if (!inViewport) return;

    moveToCursor(state, ghost);

    if (FlxG.mouse.justPressed) placeGhost(state);
  }

  /**
   * Build the placement preview.
   */
  static function spawnGhost(state:AssetEditorState):Void
  {
    var charId:Null<String> = state.placingCharacterId;
    if (charId == null) return;

    var ghost:Null<BaseCharacter> = buildCharacter(state, charId);
    if (ghost == null)
    {
      trace('AssetEditorCharacterHandler - Could not build character: $charId');
      cancelPlacement(state);
      return;
    }

    ghost.alpha = GHOST_ALPHA;
    ghost.cameras = [state.camGame];
    ghost.zIndex = AssetEditorState.PLACEMENT_GHOST_Z_INDEX;
    ghost.visible = false; // Shown once it's moved to the cursor.
    state.placementGhost = ghost;
    state.add(ghost);
  }

  /**
   * Turn the preview into a placed character.
   */
  static function placeGhost(state:AssetEditorState):Void
  {
    var ghost:Null<BaseCharacter> = state.placementGhost;
    if (ghost == null) return;

    state.remove(ghost, true);
    ghost.alpha = 1.0;
    var object:AssetEditorObject = new AssetEditorObject(CHARACTER, ghost.characterId, ghost);
    AssetEditorStageHandler.addLooseCompanions(state, object);
    AssetEditorCommandHandler.performCommand(state, new PlaceObjectCommand(object));
    state.placementGhost = null;

    // Placing ends placement, unless Ctrl (Cmd) is held.
    if (!InputUtil.pressedControlOrCommand())
    {
      cancelPlacement(state);
      return;
    }

    // The assets are already cached.
    spawnGhost(state);
    var newGhost:Null<BaseCharacter> = state.placementGhost;
    if (newGhost != null)
    {
      moveToCursor(state, newGhost);
      newGhost.visible = true;
    }
  }

  /**
   * Create a character to show outside of a stage.
   */
  static function buildCharacter(state:AssetEditorState, charId:String):Null<BaseCharacter>
  {
    var character:Null<BaseCharacter> = AssetEditorCharacterDataHandler.instantiateCharacter(state, charId);
    if (character == null) return null;

    // Set up without the per-stage data.
    character.flipX = character.getDataFlipX();
    character.resetCharacter(true);
    character.setScale(character.getBaseScale());
    character.scrollFactor.set(1, 1);

    return character;
  }

  /**
   * Replace every placed character with an ID with a new one.
   */
  public static function rebuildCharacters(state:AssetEditorState, charId:String):Void
  {
    cancelPlacement(state);
    state.setSelection([]);

    var stageObject:Null<AssetEditorObject> = AssetEditorStageHandler.getLoadedStage(state);
    for (old in state.placedObjects.copy())
    {
      var character:Null<BaseCharacter> = old.character;
      if (character == null || old.id != charId) continue;

      var made:Null<AssetEditorObject> = null;
      if (old.parentStage != null)
      {
        if (stageObject != null && stageObject.sprite == old.parentStage) made = AssetEditorStageHandler.buildStageCharacter(state, stageObject, charId,
          character.characterType);
      }
      else
      {
        var built:Null<BaseCharacter> = buildCharacter(state, charId);
        if (built != null)
        {
          built.cameras = [state.camGame];
          built.setPosition(character.x, character.y);
          var rebuilt:AssetEditorObject = new AssetEditorObject(CHARACTER, charId, built);
          AssetEditorStageHandler.addLooseCompanions(state, rebuilt);
          made = rebuilt;
        }
      }

      var zIndex:Int = old.zIndex;
      var onStage:Bool = old.parentStage != null;
      state.removeObject(old);
      if (made != null) state.addObject(made, onStage ? null : zIndex);
    }
    AssetEditorStageHandler.freeRemovedObjects(state);
  }

  /**
   * Center the character on the cursor.
   */
  static function moveToCursor(state:AssetEditorState, character:BaseCharacter):Void
  {
    var mousePos:FlxPoint = FlxG.mouse.getWorldPosition(state.camView);
    character.x = mousePos.x - character.width / 2;
    character.y = mousePos.y - character.height / 2;
    mousePos.put();
  }

  public static function isCursorInViewport(state:AssetEditorState):Bool
  {
    var mainView = state.mainView;
    return mainView != null && mainView.hitTest(Screen.instance.currentMouseX, Screen.instance.currentMouseY);
  }
}
#end
