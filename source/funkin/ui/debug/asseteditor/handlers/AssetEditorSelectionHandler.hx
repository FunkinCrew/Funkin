package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageData;
import funkin.graphics.FunkinSprite;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.stage.Stage;
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.commands.EditCharacterDataCommand;
import funkin.ui.debug.asseteditor.commands.EditStageDataCommand;
import funkin.ui.debug.asseteditor.commands.EditStagePropCommand;
import funkin.ui.debug.asseteditor.commands.MoveObjectCommand;
import funkin.ui.debug.asseteditor.commands.RemoveObjectsCommand;
import funkin.ui.debug.asseteditor.components.AssetEditorSelectionBox;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.util.InputUtil;
import haxe.ui.core.Screen;

/**
 * Handles the selection of objects in the Asset Editor.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorSelectionHandler
{
  /**
   * The longest time between the two clicks of a double click, in seconds.
   */
  static final DOUBLE_CLICK_TIME:Float = 0.35;

  /**
   * How far the mouse can move between the two clicks of a double click, in pixels.
   */
  static final DOUBLE_CLICK_DISTANCE:Float = 6;

  /**
   * Build the sprites used to show the selection.
   */
  public static function initSelection(state:AssetEditorState):Void
  {
    state.selectionSquares = new FlxTypedGroup<AssetEditorSelectionBox>();
    state.selectionSquares.cameras = [state.camHUD];

    @:privateAccess
    var rootIndex:Int = state.members.indexOf(cast state.root);
    if (rootIndex >= 0) state.insert(rootIndex, state.selectionSquares);
    else
      state.add(state.selectionSquares);

    var box:AssetEditorSelectionBox = buildSquare(state);
    box.visible = false;
    state.selectionBoxSprite = box;
    state.selectionSquares.add(box);
  }

  static function buildSquare(state:AssetEditorState):AssetEditorSelectionBox
  {
    var square:AssetEditorSelectionBox = new AssetEditorSelectionBox();
    square.cameras = [state.camHUD];
    return square;
  }

  public static function updateSelection(state:AssetEditorState):Void
  {
    var before:Int = state.selectedObjects.length;
    state.selectedObjects = state.selectedObjects.filter(object -> object.alive);
    if (state.selectedObjects.length != before) onSelectionChanged(state);

    updateBuildDrag(state);
    updateMoveDrag(state);
    if (state.placingCharacterId == null && !state.isDraggingOffset && state.buildDragType == null && state.buildDragPropIndex < 0
      && state.moveDragObject == null && (!state.gameCameraShown || isClickingThroughGameCamera(state))) handleSelectionInput(state);
    else
      clearSelectionBox(state);

    updateSelectionDisplay(state);
  }

  /**
   * Whether the user is clicking through the game camera, to move it instead of selecting objects.
   */
  public static function isClickingThroughGameCamera(state:AssetEditorState):Bool
  {
    return FlxG.keys.pressed.SHIFT || state.isDoubleClick || state.selectionBoxStartPos != null;
  }

  static function handleSelectionInput(state:AssetEditorState):Void
  {
    // Game pixels, to match where the selection is drawn on the HUD.
    var mouseX:Float = FlxG.mouse.gameX;
    var mouseY:Float = FlxG.mouse.gameY;
    var additive:Bool = InputUtil.pressedControlOrCommand();

    if (FlxG.mouse.justPressed && !state.isCursorOverHaxeUI && AssetEditorCharacterHandler.isCursorInViewport(state))
    {
      handleClick(state, mouseX, mouseY, additive);
    }
    else if (FlxG.mouse.justPressedRight && !state.isCursorOverHaxeUI && AssetEditorCharacterHandler.isCursorInViewport(state))
    {
      openPropContextMenuAt(state, mouseX, mouseY);
    }

    var start:Null<FlxPoint> = state.selectionBoxStartPos;
    if (start == null) return;

    var boxRect:FlxRect = FlxRect.get(Math.min(mouseX, start.x), Math.min(mouseY, start.y), Math.abs(mouseX - start.x), Math.abs(mouseY - start.y));
    if (FlxG.mouse.pressed)
    {
      var box:Null<AssetEditorSelectionBox> = state.selectionBoxSprite;
      if (box != null)
      {
        box.visible = true;
        box.setRect(boxRect.x, boxRect.y, boxRect.width, boxRect.height);
      }
      boxRect.put();
      return;
    }

    // The mouse was let go. Select what's in the box.
    var selection:Array<AssetEditorObject> = additive ? state.selectedObjects.copy() : [];
    var anyInBox:Bool = false;
    for (object in getObjectsByLayer(state))
    {
      if (object.category == STAGE) continue;
      var bounds:FlxRect = getScreenRect(state, object.sprite);
      if (bounds.overlaps(boxRect))
      {
        anyInBox = true;
        if (!selection.contains(object)) selection.push(object);
      }
      bounds.put();
    }
    boxRect.put();

    if (anyInBox) setSelection(state, selection);
    clearSelectionBox(state);
  }

  static function handleClick(state:AssetEditorState, mouseX:Float, mouseY:Float, additive:Bool):Void
  {
    var buildTab:Null<AssetEditorPropertiesToolbox> = getBuildTab(state);
    if (FlxG.keys.pressed.SHIFT)
    {
      // Start drawing a selection box.
      state.selectionBoxStartPos = FlxPoint.get(mouseX, mouseY);
    }
    else if (buildTab != null)
    {
      // In the Build tab, clicking picks the stage's characters, then its props.
      var loose:Null<AssetEditorObject> = state.isDoubleClick ? getLooseCharacterAtPoint(state, mouseX, mouseY) : null;
      if (loose != null)
      {
        setSelection(state, [loose]);
        return;
      }
      var picked:Bool = pickBuildCharacterAtPoint(state, buildTab, mouseX, mouseY) || pickPropAtPoint(state, buildTab, mouseX, mouseY);
      // Ctrl (Cmd) + click on nothing deselects everything.
      if (!picked && additive) setSelection(state, []);
    }
    else if (additive)
    {
      // Ctrl (Cmd) + click toggles an object's selection, or deselects everything on nothing.
      var clicked:Null<AssetEditorObject> = getObjectAtPoint(state, mouseX, mouseY, state.isDoubleClick);
      var selection:Array<AssetEditorObject> = [];
      if (clicked != null)
      {
        selection = state.selectedObjects.copy();
        if (!selection.remove(clicked)) selection.push(clicked);
      }
      setSelection(state, selection);
    }
    else if (state.selectedObjects.length == 0)
    {
      var clicked:Null<AssetEditorObject> = getObjectAtPoint(state, mouseX, mouseY, state.isDoubleClick);
      if (clicked != null) setSelection(state, [clicked]);
    }
    else if (state.isDoubleClick)
    {
      // Double clicking cycles through the objects under the cursor.
      var clicked:Null<AssetEditorObject> = getNextObjectAtPoint(state, mouseX, mouseY);
      if (clicked != null)
      {
        setSelection(state, [clicked]);
        openPropertiesToolbox(state);
      }
    }
    else
    {
      var clicked:Null<AssetEditorObject> = getSelectedObjectAtPoint(state, mouseX, mouseY);
      if (clicked != null)
      {
        openPropertiesToolbox(state);
        startMoveDrag(state, clicked);
      }
    }
  }

  /**
   * Start dragging a character.
   */
  static function startMoveDrag(state:AssetEditorState, object:AssetEditorObject):Void
  {
    var character:Null<BaseCharacter> = object.character;
    if (character == null) return;
    var toolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    if (toolbox != null && toolbox.isAnimationTabActive()) return;

    if (object.parentStage != null)
    {
      var data:Null<CharacterData> = AssetEditorCharacterDataHandler.editCharacterData(state, character.characterId);
      if (data == null) return;
      state.moveDragOffsetBefore = AssetEditorCharacterDataHandler.cloneCharacterData(data, character.characterId);
      if (state.moveDragOffsetBefore == null) return;
      beginDrag(state, 0, 0);
    }
    else
      beginDrag(state, object.sprite.x, object.sprite.y);

    state.moveDragObject = object;
    Screen.instance.setCursor('grabbing');
  }

  /**
   * Change the offset of the character being dragged on a stage.
   */
  static function updateOffsetMoveDrag(state:AssetEditorState, character:BaseCharacter, before:CharacterData):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(character.characterId);
    if (data == null) return;
    var start:Array<Float> = before.offsets ?? CharacterData.DEFAULT_OFFSETS;

    if (FlxG.mouse.pressed)
    {
      var delta:Array<Float> = getDragPosition(state);
      var scaleX:Float = character.scale.x != 0 ? character.scale.x : 1;
      var scaleY:Float = character.scale.y != 0 ? character.scale.y : 1;
      var target:Array<Float> = [Math.round(start[0] + delta[0] / scaleX), Math.round(start[1] + delta[1] / scaleY)];
      var offsets:Array<Float> = data.offsets ?? CharacterData.DEFAULT_OFFSETS;
      if (offsets[0] == target[0] && offsets[1] == target[1]) return;
      data.offsets = target;
      for (other in AssetEditorCharacterDataHandler.getCharactersWithId(state, character.characterId)) other.globalOffsets = target.copy();
      return;
    }

    endMoveDrag(state);
    var offsets:Array<Float> = data.offsets ?? CharacterData.DEFAULT_OFFSETS;
    if (offsets[0] == start[0] && offsets[1] == start[1]) return;
    AssetEditorCommandHandler.performCommand(state, new EditCharacterDataCommand(character.characterId, before, data, 'Drag "${data.name}" Offset'));
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  /**
   * Move the character being dragged, or finish the drag.
   */
  static function updateMoveDrag(state:AssetEditorState):Void
  {
    var object:Null<AssetEditorObject> = state.moveDragObject;
    if (object == null) return;
    if (!object.alive)
    {
      endMoveDrag(state);
      return;
    }

    var before:Null<CharacterData> = state.moveDragOffsetBefore;
    var character:Null<BaseCharacter> = object.character;
    if (before != null && character != null)
    {
      updateOffsetMoveDrag(state, character, before);
      return;
    }

    if (FlxG.mouse.pressed)
    {
      var target:Array<Float> = getDragPosition(state);
      object.moveTo(target[0], target[1]);
      return;
    }

    endMoveDrag(state);
    var from:Array<Float> = state.buildDragOrigin.copy();
    var to:Array<Float> = [object.sprite.x, object.sprite.y];
    if (from[0] == to[0] && from[1] == to[1]) return;
    AssetEditorCommandHandler.performCommand(state, new MoveObjectCommand(object, from, to));
  }

  static function endMoveDrag(state:AssetEditorState):Void
  {
    state.moveDragObject = null;
    state.moveDragOffsetBefore = null;
    Screen.instance.setCursor('default');
  }

  static function clearSelectionBox(state:AssetEditorState):Void
  {
    state.selectionBoxStartPos?.put();
    state.selectionBoxStartPos = null;

    var box:Null<AssetEditorSelectionBox> = state.selectionBoxSprite;
    if (box != null) box.visible = false;
  }

  /**
   * Show a square around every selected object.
   */
  static function updateSelectionDisplay(state:AssetEditorState):Void
  {
    var squares:Array<AssetEditorSelectionBox> = state.selectionSquares.members.filter(square -> square != null && square != state.selectionBoxSprite);
    var outlineOnly:Bool = AssetEditorToolboxHandler.getPropertiesToolbox(state)?.isAnimationTabActive() ?? false;

    while (squares.length < state.selectedObjects.length)
    {
      var square:AssetEditorSelectionBox = buildSquare(state);
      state.selectionSquares.add(square);
      squares.push(square);
    }

    for (i in 0...squares.length)
    {
      var square:AssetEditorSelectionBox = squares[i];
      var object:Null<AssetEditorObject> = state.selectedObjects[i];
      square.visible = object != null && object.category != STAGE;
      if (object == null || !square.visible) continue;
      square.outlineOnly = outlineOnly;

      var bounds:FlxRect = getScreenRect(state, object.sprite);
      square.setRect(bounds.x, bounds.y, bounds.width, bounds.height);
      bounds.put();
    }
  }

  public static function setSelection(state:AssetEditorState, selection:Array<AssetEditorObject>):Void
  {
    // Only one object can be selected at a time. The last one wins.
    if (selection.length > 1) selection = [selection[selection.length - 1]];

    var current:Array<AssetEditorObject> = state.selectedObjects;
    var same:Bool = current.length == selection.length;
    for (i in 0...selection.length) if (same && current[i] != selection[i]) same = false;
    if (same) return;

    state.selectedObjects = selection;
    onSelectionChanged(state);
  }

  public static function getSelectedObject(state:AssetEditorState):Null<AssetEditorObject>
  {
    var selection:Array<AssetEditorObject> = state.selectedObjects;
    return selection.length > 0 ? selection[selection.length - 1] : null;
  }

  public static function getSelectedCharacter(state:AssetEditorState):Null<BaseCharacter>
  {
    return getSelectedObject(state)?.character;
  }

  public static function deleteSelection(state:AssetEditorState):Void
  {
    var buildTab:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    if (buildTab != null && buildTab.isBuildTabActive())
    {
      buildTab.deleteSelectedProp();
      return;
    }

    if (state.selectedObjects.length == 0) return;

    var objects:Array<AssetEditorObject> = state.selectedObjects.copy();
    for (selected in state.selectedObjects)
    {
      if (selected.category != STAGE) continue;
      var stage:Stage = cast selected.sprite;
      for (placed in state.placedObjects)
      {
        if (placed.parentStage == stage && !objects.contains(placed)) objects.push(placed);
      }
    }
    AssetEditorCommandHandler.performCommand(state, new RemoveObjectsCommand(objects));
  }

  /**
   * Show the selection dither over what's picked in the Build tab.
   */
  public static function updateSelectionDither(state:AssetEditorState):Void
  {
    var ghost:FlxSprite = state.selectionGhost;
    var propertiesToolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    var prop:Null<FlxSprite> = propertiesToolbox != null && !propertiesToolbox.hidden ? propertiesToolbox.getSelectedBuildSprite() : null;
    if (prop == null || !prop.exists || !prop.visible || prop.frames == null)
    {
      clearSelectionDither(state);
      return;
    }

    // Texture atlases get the dots on themselves, since a copy wouldn't draw the same.
    var atlasProp:Null<FunkinSprite> = Std.downcast(prop, FunkinSprite);
    if (atlasProp != null && atlasProp.isAnimate)
    {
      ghost.visible = false;
      setDitheredAtlasProp(state, atlasProp);
      state.selectionAtlasShader.setScreenScale(state.camView.zoom * FlxG.scaleMode.scale.x / state.gameView.resolution);
      return;
    }
    setDitheredAtlasProp(state, null);

    if (prop.frame == null)
    {
      ghost.visible = false;
      return;
    }
    if (ghost.frames != prop.frames) ghost.frames = prop.frames;
    if (ghost.frame != prop.frame) ghost.frame = prop.frame;
    ghost.scale.copyFrom(prop.scale);
    ghost.origin.copyFrom(prop.origin);
    ghost.offset.copyFrom(prop.offset);
    ghost.angle = prop.angle;
    ghost.flipX = prop.flipX;
    ghost.flipY = prop.flipY;
    ghost.antialiasing = prop.antialiasing;
    ghost.alpha = Math.max(prop.alpha, 0.5);

    // Its own screen position is used, since props shift by their animation offsets and the stage's camera point.
    var drawPos:FlxPoint = prop.getScreenPosition(FlxPoint.get(), state.camGame);
    ghost.setPosition(drawPos.x + getGameViewOffsetX(state, prop), drawPos.y + getGameViewOffsetY(state, prop));
    drawPos.put();
    ghost.visible = true;
  }

  /**
   * Put the selection dots on a texture atlas prop, and take them off the one before.
   */
  @:nullSafety(Off) // FlxSprite.shader can be null, but isn't typed that way.
  static function setDitheredAtlasProp(state:AssetEditorState, prop:Null<FunkinSprite>):Void
  {
    var current:Null<FunkinSprite> = state.ditheredAtlasProp;
    if (current == prop) return;
    if (current != null && current.shader == state.selectionAtlasShader) current.shader = state.ditheredAtlasPreviousShader;
    state.ditheredAtlasProp = prop;
    state.ditheredAtlasPreviousShader = prop?.shader;
    if (prop != null) prop.shader = state.selectionAtlasShader;
  }

  /**
   * Hide the selection dots.
   */
  public static function clearSelectionDither(state:AssetEditorState):Void
  {
    state.selectionGhost.visible = false;
    setDitheredAtlasProp(state, null);
  }

  /**
   * The Properties toolbox, if it's showing a stage's Build tab.
   */
  static function getBuildTab(state:AssetEditorState):Null<AssetEditorPropertiesToolbox>
  {
    var toolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    return toolbox != null && toolbox.isBuildTabActive() ? toolbox : null;
  }

  static function getStageData(stageObject:AssetEditorObject):Null<StageData>
  {
    return (cast stageObject.sprite : Stage)._data;
  }

  /**
   * Pick the stage character under the mouse in the Build tab.
   */
  static function pickBuildCharacterAtPoint(state:AssetEditorState, buildTab:AssetEditorPropertiesToolbox, screenX:Float, screenY:Float):Bool
  {
    var stageObject:Null<AssetEditorObject> = getSelectedObject(state);
    if (stageObject == null || stageObject.category != STAGE) return false;
    var stage:Stage = cast stageObject.sprite;

    // The topmost one under the mouse.
    var picked:Null<BaseCharacter> = null;
    for (object in state.placedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character == null || object.parentStage != stage || !object.alive || !character.visible) continue;
      if (picked != null && character.zIndex < picked.zIndex) continue;
      if (hitsSprite(state, character, screenX, screenY)) picked = character;
    }
    if (picked == null) return false;

    buildTab.selectBuildCharacterType(picked.characterType, true);
    startBuildDrag(state, stageObject, picked.characterType);
    return true;
  }

  static function beginDrag(state:AssetEditorState, x:Float, y:Float):Void
  {
    state.buildDragOrigin = [x, y];
    FlxG.mouse.getWorldPosition(state.camView, state.buildDragStart);
    state.buildDragScreenStart.set(FlxG.mouse.gameX, FlxG.mouse.gameY);
    state.buildDragMoved = false;
  }

  /**
   * How far the mouse must move before a drag is considered to have started, in pixels.
   */
  static final DRAG_THRESHOLD:Float = 6;

  /**
   * Get the position of the object being dragged, or its original position if the drag hasn't moved far enough yet.
   */
  static function getDragPosition(state:AssetEditorState):Array<Float>
  {
    if (!state.buildDragMoved)
    {
      var dx:Float = FlxG.mouse.gameX - state.buildDragScreenStart.x;
      var dy:Float = FlxG.mouse.gameY - state.buildDragScreenStart.y;
      if (dx * dx + dy * dy < DRAG_THRESHOLD * DRAG_THRESHOLD) return state.buildDragOrigin.copy();
      state.buildDragMoved = true;
    }

    var mouse:FlxPoint = FlxG.mouse.getWorldPosition(state.camView);
    var x:Float = Math.round(state.buildDragOrigin[0] + mouse.x - state.buildDragStart.x);
    var y:Float = Math.round(state.buildDragOrigin[1] + mouse.y - state.buildDragStart.y);
    mouse.put();
    return [x, y];
  }

  /**
   * Start dragging a stage character.
   */
  static function startBuildDrag(state:AssetEditorState, stageObject:AssetEditorObject, type:CharacterType):Void
  {
    var data:Null<StageData> = getStageData(stageObject);
    if (data == null) return;
    var charData:Null<StageDataCharacter> = AssetEditorStageHandler.getStageCharacterData(data, type);
    if (charData == null) return;

    state.buildDragBefore = AssetEditorStageHandler.cloneStageData(data, stageObject.id);
    var position:Array<Float> = charData.position ?? [0, 0];
    beginDrag(state, position[0], position[1]);
    state.buildDragType = type;
  }

  /**
   * Move the prop or stage character being dragged, or finish the drag.
   */
  static function updateBuildDrag(state:AssetEditorState):Void
  {
    if (state.buildDragPropIndex >= 0) updatePropDrag(state);

    var type:Null<CharacterType> = state.buildDragType;
    if (type == null) return;

    var stageObject:Null<AssetEditorObject> = AssetEditorStageHandler.getLoadedStage(state);
    var data:Null<StageData> = stageObject != null ? getStageData(stageObject) : null;
    var charData:Null<StageDataCharacter> = data != null ? AssetEditorStageHandler.getStageCharacterData(data, type) : null;
    if (stageObject == null || data == null || charData == null)
    {
      endBuildDrag(state);
      return;
    }

    var position:Array<Float> = charData.position ?? [0, 0];
    if (FlxG.mouse.pressed)
    {
      var target:Array<Float> = getDragPosition(state);
      if (position[0] != target[0] || position[1] != target[1])
      {
        charData.position = target;
        AssetEditorStageHandler.applyStageCharacterData(state, stageObject);
      }
      return;
    }

    // A click without a drag changes nothing.
    if (position[0] == state.buildDragOrigin[0] && position[1] == state.buildDragOrigin[1])
    {
      endBuildDrag(state);
      return;
    }

    var before:Null<StageData> = state.buildDragBefore;
    var after:Null<StageData> = AssetEditorStageHandler.cloneStageData(data, stageObject.id);
    if (before != null && after != null)
    {
      var name:String = switch (type)
      {
        case DAD: 'Opponent';
        case GF: 'Girlfriend';
        default: 'Player';
      };
      AssetEditorCommandHandler.performCommand(state, new EditStageDataCommand(stageObject, before, after, 'Move $name'));
    }
    endBuildDrag(state);
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  static function endBuildDrag(state:AssetEditorState):Void
  {
    state.buildDragType = null;
    state.buildDragBefore = null;
  }

  static function startPropDrag(state:AssetEditorState, stageObject:AssetEditorObject, index:Int):Void
  {
    var prop:Null<StageDataProp> = getStageData(stageObject)?.props[index];
    if (prop == null) return;

    state.buildDragPropBefore = EditStagePropCommand.copyProp(prop);
    beginDrag(state, prop.position[0], prop.position[1]);
    state.buildDragPropIndex = index;
  }

  static function updatePropDrag(state:AssetEditorState):Void
  {
    var index:Int = state.buildDragPropIndex;
    var stageObject:Null<AssetEditorObject> = AssetEditorStageHandler.getLoadedStage(state);
    var prop:Null<StageDataProp> = stageObject != null ? getStageData(stageObject)?.props[index] : null;
    var before:Null<StageDataProp> = state.buildDragPropBefore;
    if (stageObject == null || prop == null || before == null)
    {
      endPropDrag(state);
      return;
    }

    if (FlxG.mouse.pressed)
    {
      var target:Array<Float> = getDragPosition(state);
      if (prop.position[0] != target[0] || prop.position[1] != target[1])
      {
        var moved:StageDataProp = EditStagePropCommand.copyProp(prop);
        moved.position = target;
        AssetEditorStageHandler.applyStageProp(state, stageObject, index, moved, false);
      }
      return;
    }

    endPropDrag(state);

    if (prop.position[0] == before.position[0] && prop.position[1] == before.position[1]) return;
    AssetEditorCommandHandler.performCommand(state, new EditStagePropCommand(stageObject, index, before, EditStagePropCommand.copyProp(prop), 'Move Prop'));
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  static function endPropDrag(state:AssetEditorState):Void
  {
    state.buildDragPropIndex = -1;
    state.buildDragPropBefore = null;
  }

  /**
   * Open the menu of the prop under the mouse in the Build tab.
   */
  static function openPropContextMenuAt(state:AssetEditorState, mouseX:Float, mouseY:Float):Void
  {
    var buildTab:Null<AssetEditorPropertiesToolbox> = getBuildTab(state);
    if (buildTab == null) return;
    var stageObject:Null<AssetEditorObject> = getSelectedObject(state);
    if (stageObject == null || stageObject.category != STAGE) return;

    var hits:Array<Int> = getPropsAtPoint(state, cast stageObject.sprite, mouseX, mouseY, false);
    if (hits.length == 0) return;
    // The menu is on the HUD, which scales with the UI.
    buildTab.openPropContextMenu(hits[0], Screen.instance.currentMouseX ?? mouseX, Screen.instance.currentMouseY ?? mouseY);
  }

  /**
   * The indices of the props under a point, topmost first.
   * @param includeHidden Whether to add the invisible ones, after the visible ones.
   */
  static function getPropsAtPoint(state:AssetEditorState, stage:Stage, screenX:Float, screenY:Float, includeHidden:Bool):Array<Int>
  {
    var hits:Array<Int> = [];
    var hiddenHits:Array<Int> = [];
    var i:Int = stage.members.length;
    while (i-- > 0)
    {
      var member:Null<FlxSprite> = stage.members[i];
      if (member == null || !member.exists) continue;
      var index:Int = stage.dataPropSprites.indexOf(cast member);
      if (index < 0 || state.lockedProps.contains(cast member)) continue;
      if (member.visible && member.alpha > 0)
      {
        if (hitsSprite(state, member, screenX, screenY)) hits.push(index);
      }
      else if (includeHidden && containsScreenPoint(state, member, screenX, screenY)) hiddenHits.push(index);
    }
    return hits.concat(hiddenHits);
  }

  /**
   * Select the prop at the point, or none.
   */
  static function pickPropAtPoint(state:AssetEditorState, buildTab:AssetEditorPropertiesToolbox, screenX:Float, screenY:Float):Bool
  {
    var stageObject:Null<AssetEditorObject> = getSelectedObject(state);
    if (stageObject == null || stageObject.category != STAGE) return false;
    var stage:Stage = cast stageObject.sprite;
    var cycling:Bool = FlxG.keys.pressed.ALT;

    var hits:Array<Int> = getPropsAtPoint(state, stage, screenX, screenY, cycling);

    var current:Int = hits.indexOf(buildTab.selectedPropIndex);
    var picked:Int = hits.length == 0 ? -1 : (cycling && current >= 0) ? hits[(current + 1) % hits.length] : hits[0];
    buildTab.selectProp(picked, true);
    if (picked >= 0) startPropDrag(state, stageObject, picked);
    return picked >= 0;
  }

  static function onSelectionChanged(state:AssetEditorState):Void
  {
    if (state.selectedObjects.length > 0) openPropertiesToolbox(state);
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  static function openPropertiesToolbox(state:AssetEditorState):Void
  {
    AssetEditorToolboxHandler.setToolboxState(state, AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES, true);
  }

  /**
   * Get every object in the editor, sorted by layer (zIndex).
   */
  static function getObjectsByLayer(state:AssetEditorState):Array<AssetEditorObject>
  {
    var objects:Array<AssetEditorObject> = state.placedObjects.filter(object -> object.alive);
    haxe.ds.ArraySort.sort(objects, (a, b) -> a.zIndex - b.zIndex);
    return objects;
  }

  /**
   * The topmost placed object under a point on the screen.
   */
  public static function getObjectAtPoint(state:AssetEditorState, screenX:Float, screenY:Float, includeStages:Bool = true):Null<AssetEditorObject>
  {
    return getObjectsAtPoint(state, screenX, screenY, includeStages)[0];
  }

  /**
   * Every placed object under a point on the screen, from the top layer to the bottom.
   */
  public static function getObjectsAtPoint(state:AssetEditorState, screenX:Float, screenY:Float, includeStages:Bool = true):Array<AssetEditorObject>
  {
    var objects:Array<AssetEditorObject> = getObjectsByLayer(state);
    objects.reverse();
    return objects.filter(object -> (includeStages || object.category != STAGE) && containsScreenPoint(state, object.sprite, screenX, screenY));
  }

  /**
   * The topmost character outside a stage under a point on the screen.
   */
  static function getLooseCharacterAtPoint(state:AssetEditorState, screenX:Float, screenY:Float):Null<AssetEditorObject>
  {
    for (object in getObjectsAtPoint(state, screenX, screenY, false))
    {
      if (object.character != null && object.parentStage == null) return object;
    }
    return null;
  }

  /**
   * The topmost selected object under a point on the screen, or `null` if none.
   */
  public static function getSelectedObjectAtPoint(state:AssetEditorState, screenX:Float, screenY:Float):Null<AssetEditorObject>
  {
    for (object in getObjectsAtPoint(state, screenX, screenY, false))
    {
      if (state.selectedObjects.contains(object)) return object;
    }
    return null;
  }

  /**
   * Get the next object under a point on the screen, after the currently selected one.
   */
  static function getNextObjectAtPoint(state:AssetEditorState, screenX:Float, screenY:Float):Null<AssetEditorObject>
  {
    var objects:Array<AssetEditorObject> = getObjectsAtPoint(state, screenX, screenY);
    if (objects.length == 0) return null;

    var selected:Null<AssetEditorObject> = getSelectedObject(state);
    var index:Int = selected != null ? objects.indexOf(selected) : -1;
    return objects[(index + 1) % objects.length];
  }

  public static function updateDoubleClick(state:AssetEditorState):Void
  {
    state.isDoubleClick = false;
    if (!FlxG.mouse.justPressed) return;

    var now:Float = haxe.Timer.stamp();
    var mouseX:Float = FlxG.mouse.gameX;
    var mouseY:Float = FlxG.mouse.gameY;
    var distance:Float = Math.sqrt(Math.pow(mouseX - state.lastClickX, 2) + Math.pow(mouseY - state.lastClickY, 2));
    state.isDoubleClick = now - state.lastClickTime <= DOUBLE_CLICK_TIME && distance <= DOUBLE_CLICK_DISTANCE;

    state.lastClickTime = now;
    state.lastClickX = mouseX;
    state.lastClickY = mouseY;
  }

  static function hitsSprite(state:AssetEditorState, sprite:FlxSprite, screenX:Float, screenY:Float):Bool
  {
    return containsScreenPoint(state, sprite, screenX, screenY) && AssetEditorPixelHitHandler.hitsVisiblePixel(state, sprite, screenX, screenY);
  }

  /**
   * Whether a sprite, or any sprite in it, contains a point on the screen.
   */
  static function containsScreenPoint(state:AssetEditorState, sprite:FlxSprite, screenX:Float, screenY:Float):Bool
  {
    var members:Null<Array<FlxSprite>> = getGroupMembers(sprite);
    if (members != null)
    {
      for (member in members)
      {
        if (member != null && member.exists && member.visible && containsScreenPoint(state, member, screenX, screenY)) return true;
      }
      return false;
    }

    var bounds:FlxRect = getScreenRect(state, sprite);
    var contains:Bool = bounds.containsXY(screenX, screenY);
    bounds.put();
    return contains;
  }

  /**
   * The sprites in a group, or `null` if the sprite isn't a group.
   */
  static function getGroupMembers(sprite:FlxSprite):Null<Array<FlxSprite>>
  {
    return Std.isOfType(sprite, FlxTypedSpriteGroup) ? (cast sprite : FlxTypedSpriteGroup<FlxSprite>).members : null;
  }

  /**
   * How far the game view draws a sprite from where the game camera does, in the editor's world.
   */
  public static function getGameViewOffsetX(state:AssetEditorState, sprite:FlxSprite):Float
  {
    return state.gameView.targetPosition.x + (state.gameCameraScroll.x - state.camGame.scroll.x) * (1 - sprite.scrollFactor.x);
  }

  public static function getGameViewOffsetY(state:AssetEditorState, sprite:FlxSprite):Float
  {
    return state.gameView.targetPosition.y + (state.gameCameraScroll.y - state.camGame.scroll.y) * (1 - sprite.scrollFactor.y);
  }

  /**
   * Where on the screen a sprite is drawn, in pixels. Put the result back when done.
   */
  public static function getScreenRect(state:AssetEditorState, sprite:FlxSprite):FlxRect
  {
    var members:Null<Array<FlxSprite>> = getGroupMembers(sprite);
    if (members != null)
    {
      var result:Null<FlxRect> = null;
      for (member in members)
      {
        if (member == null || !member.exists || !member.visible) continue;
        var bounds:FlxRect = getScreenRect(state, member);
        if (result == null) result = bounds;
        else
        {
          result.union(bounds);
          bounds.put();
        }
      }
      return result ?? FlxRect.get();
    }

    var funkinSprite:Null<FunkinSprite> = Std.downcast(sprite, FunkinSprite);
    var drawn:Null<FlxRect> = null;
    if (funkinSprite != null && funkinSprite.isAnimate) drawn = funkinSprite.getCurrentFrameBounds(FlxRect.get(), state.camGame);
    else if (Std.isOfType(sprite, StageProp) && !Std.isOfType(sprite, BaseCharacter)) drawn = sprite.getScreenBounds(FlxRect.get(), state.camGame);

    var drawPos:FlxPoint = drawn != null ? FlxPoint.get(drawn.x, drawn.y) : sprite.getScreenPosition(FlxPoint.get(), state.camGame);
    var worldX:Float = drawPos.x + getGameViewOffsetX(state, sprite);
    var worldY:Float = drawPos.y + getGameViewOffsetY(state, sprite);
    drawPos.put();
    var width:Float = drawn != null ? drawn.width : sprite.width;
    var height:Float = drawn != null ? drawn.height : sprite.height;
    drawn?.put();

    var view:FlxCamera = state.camView;
    var zoom:Float = view.zoom;
    var x:Float = (worldX - view.scroll.x - view.viewMarginLeft) * zoom + view.x;
    var y:Float = (worldY - view.scroll.y - view.viewMarginTop) * zoom + view.y;
    return FlxRect.get(x, y, width * zoom, height * zoom);
  }
}
#end
