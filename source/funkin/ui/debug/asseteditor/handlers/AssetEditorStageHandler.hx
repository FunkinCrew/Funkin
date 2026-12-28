package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterRegistry;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageData;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.song.Song;
import funkin.play.stage.Bopper;
import funkin.play.stage.Stage;
import funkin.play.stage.StageProp;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.commands.AddStagePropCommand;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.util.SortUtil;
import funkin.util.assets.FlxAnimationUtil;
import haxe.io.Path;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import openfl.display.BitmapData;
import openfl.display.BlendMode;

/**
 * Handles loading stages in the Asset Editor. Only one stage can be loaded at a time.
 */
@:nullSafety
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorStageHandler
{
  /**
   * The layer of the loaded stage, behind every other object.
   */
  public static final STAGE_Z_INDEX:Int = -1000;

  /**
   * The most steps the stage catches up on in a frame.
   */
  static final MAX_STEPS_PER_FRAME:Int = 4;

  /**
   * The character types on a stage, in the same order as the stage's character IDs.
   */
  static final STAGE_CHARACTER_TYPES:Array<CharacterType> = [DAD, GF, BF];

  /**
   * Load a stage, asking first if it would replace the loaded one.
   * @param prepare Called right before the stage is built.
   * @param select Whether to select the stage once it's loaded.
   */
  public static function requestStage(state:AssetEditorState, stageId:String, ?prepare:Void->Void, select:Bool = true):Void
  {
    var loaded:Null<AssetEditorObject> = getLoadedStage(state);
    if (loaded != null && loaded.id == stageId)
    {
      state.setSelection([loaded]);
      return;
    }

    if (loaded == null && state.undoHistory.length == 0 && state.redoHistory.length == 0)
    {
      replaceStage(state, stageId, prepare, select);
      return;
    }

    var newName:String = getStageName(stageId);
    var question:String = loaded != null ? 'Replace "${getStageName(loaded.id)}" with "$newName"?' : 'Load "$newName"?';
    Dialogs.messageBox(
      '$question\n\nThis action is destructive. The undo history will be cleared, and loading the stage can\'t be undone.',
      loaded != null ? 'Replace Stage' : 'Load Stage',
      MessageBoxType.TYPE_YESNO,
      true,
      function(button:DialogButton)
      {
        if (button == DialogButton.YES && !state.criticalFailure) replaceStage(state, stageId, prepare, select);
      }
    );
  }

  /**
   * Replace the loaded stage with a new one.
   */
  static function replaceStage(state:AssetEditorState, stageId:String, ?prepare:Void->Void, select:Bool = true):Void
  {
    if (prepare != null) prepare();

    var assetPaths:Array<AssetPath> = AssetEditorLoadingHandler.queryAssets(type -> StageRegistry.instance.queryAssets(type, stageId, {
    }));
    for (charId in getStageCharacterIds(state, stageId))
    {
      if (charId.length > 0) assetPaths = assetPaths.concat(
        AssetEditorLoadingHandler.queryAssets(type -> CharacterRegistry.instance.queryAssets(type, charId))
      );
    }

    var request:Int = ++state.stageLoadRequest;
    AssetEditorLoadingHandler.loadAssets(state, assetPaths, function()
    {
      // A stage asked for later replaces this one.
      if (request == state.stageLoadRequest) finishReplaceStage(state, stageId, select);
    });
  }

  static function finishReplaceStage(state:AssetEditorState, stageId:String, select:Bool):Void
  {
    var object:Null<AssetEditorObject> = buildStageObject(state, stageId);
    if (object == null) return;

    var previous:Null<AssetEditorObject> = getLoadedStage(state);
    var previousStage:Null<Stage> = previous != null ? cast previous.sprite : null;
    var replaced:Array<AssetEditorObject> = previousStage != null ? state.placedObjects.filter(
      placed -> placed.character != null && placed.parentStage == previousStage) : [];

    state.setSelection([]);
    for (old in replaced) state.removeObject(old);
    if (previous != null) state.removeObject(previous);
    state.addObject(object, STAGE_Z_INDEX);

    AssetEditorCommandHandler.clearHistory(state);
    freeRemovedObjects(state);

    AssetEditorToolboxHandler.getObjectsToolbox(state)?.refresh();
    if (select) state.setSelection([object]);

    var request:Int = state.stageLoadRequest;
    var stage:Stage = cast object.sprite;
    for (type in STAGE_CHARACTER_TYPES)
    {
      AssetEditorLoadingHandler.queueStep(state, function()
      {
        if (request == state.stageLoadRequest && object.alive) getCharacterFocus(state, stage, stageId, type);
      });
    }
    AssetEditorLoadingHandler.queueStep(state, function()
    {
      if (request == state.stageLoadRequest && object.alive) state.fitViewToStage(object);
    });
  }

  /**
   * Add a stage made with New Stage to the registry, then load it.
   * @return Whether it was made. It isn't if the ID is taken.
   */
  public static function createStage(state:AssetEditorState, stageId:String, data:StageData):Bool
  {
    if (StageRegistry.instance.hasEntry(stageId)) return false;

    var stage:Null<Stage> = null;
    try
    {
      stage = new Stage(stageId, {
        data: data
      });
    }
    catch (e:Dynamic)
    {
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Make Stage', 'Failed to make "$stageId": $e', Error);
    }
    if (stage == null) return false;
    @:privateAccess StageRegistry.instance.entries.set(stageId, stage);
    state.createdStageIds.push(stageId);

    requestStage(state, stageId);
    return true;
  }

  /**
   * Open a stage's data in the editor, replacing the loaded stage.
   */
  public static function openStageData(state:AssetEditorState, stageId:String, data:StageData):Void
  {
    var found:Null<StageData> = StageRegistry.instance.fetchEntry(stageId)?._data;
    if (found == null)
    {
      createStage(state, stageId, data);
      return;
    }
    var existing:StageData = found;

    var current:Null<AssetEditorObject> = getLoadedStage(state);
    if (current == null || current.id != stageId)
    {
      requestStage(state, stageId, function()
      {
        backUpStageData(state, stageId, existing);
        copyStageMetadata(data, existing);
      });
      return;
    }

    var loaded:AssetEditorObject = current;
    Dialogs.messageBox(
      'Replace "${getStageName(stageId)}" with the opened file?\n\nThis action is destructive. The undo history will be cleared, and opening the file can\'t be undone.',
      'Open Stage',
      MessageBoxType.TYPE_YESNO,
      true,
      function(button:DialogButton)
      {
        if (button != DialogButton.YES || state.criticalFailure) return;
        applyStageSnapshot(state, loaded, data.serialize(false), true);
        AssetEditorCommandHandler.clearHistory(state);
        state.setSelection([loaded]);
      }
    );
  }

  /**
   * Take the stages made with New Stage out of the registry.
   */
  static function forgetCreatedStages(state:AssetEditorState):Void
  {
    for (stageId in state.createdStageIds)
    {
      var stage:Null<Stage> = StageRegistry.instance.fetchEntry(stageId);
      @:privateAccess StageRegistry.instance.entries.remove(stageId);
      stage?.destroy();
    }
    state.createdStageIds = [];
  }

  public static function getStagePropCount(stageObject:AssetEditorObject):Int
  {
    return (cast stageObject.sprite : Stage)._data?.props.length ?? 0;
  }

  /**
   * Add a prop to the loaded stage, in the middle of the editor's view.
   * @return Whether its sprite could be made.
   */
  public static function requestAddProp(state:AssetEditorState, prop:StageDataProp, keepPosition:Bool = false):Bool
  {
    var stageObject:Null<AssetEditorObject> = getLoadedStage(state);
    if (stageObject == null) return false;
    var stage:Stage = cast stageObject.sprite;

    var sprite:Null<StageProp> = buildPropSprite(state, stage, prop);
    if (sprite == null) return false;

    if (!keepPosition)
    {
      var view:FlxCamera = state.camView;
      var centerX:Float = view.scroll.x + view.width / 2;
      var centerY:Float = view.scroll.y + view.height / 2;
      prop.position = [
        Math.round(centerX - sprite.width / 2),
        Math.round(centerY - sprite.height / 2)
      ];
    }
    applyPropToSprite(state, stage, sprite, prop);

    AssetEditorCommandHandler.performCommand(state, new AddStagePropCommand(stageObject, prop, sprite));
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.selectProp(getStagePropCount(stageObject) - 1, true);
    return true;
  }

  /**
   * Make the sprite for a prop.
   * @return The sprite, or `null` if its texture couldn't be loaded.
   */
  static function buildPropSprite(state:AssetEditorState, stage:Stage, prop:StageDataProp):Null<StageProp>
  {
    var danceEvery:Float = prop.danceEvery ?? 0;
    var sprite:StageProp = (prop.animations ?? []).length > 0 || danceEvery != 0 ? new Bopper(danceEvery) : new StageProp();
    applyPropToSprite(state, stage, sprite, prop);
    if (sprite.frames == null || sprite.frames.numFrames == 0)
    {
      sprite.destroy();
      return null;
    }
    return sprite;
  }

  /**
   * Put a prop on a stage, at an index of its props.
   * @param sprite The prop's sprite, or `null` to make it.
   * @return The sprite, or `null` if it couldn't be made.
   */
  public static function insertStageProp(state:AssetEditorState,
    stageObject:AssetEditorObject,
    index:Int,
    prop:StageDataProp,
    sprite:Null<StageProp>):Null<StageProp>
  {
    var stage:Stage = cast stageObject.sprite;
    var data:Null<StageData> = stage._data;
    if (data == null) return null;
    if (sprite == null) sprite = buildPropSprite(state, stage, prop);
    if (sprite == null) return null;

    backUpStageData(state, stageObject.id, data);
    data.props.insert(index, prop);
    stage.dataPropSprites.insert(index, sprite);
    state.removedPropSprites.remove(sprite);

    var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
    if (bopper != null) stage.addBopper(bopper, prop.name);
    else
      stage.addProp(sprite, prop.name);
    applyPropToSprite(state, stage, sprite, prop);
    if (state.ignoreScrollFactors) state.overrideScrollFactors(sprite);
    stage.refresh();

    onStagePropsChanged(state);
    return sprite;
  }

  /**
   * Take a prop off a stage. Its sprite is kept for undo.
   * @return What was taken off, or `null` if there's no prop at the index.
   */
  public static function removeStageProp(state:AssetEditorState, stageObject:AssetEditorObject, index:Int):Null<
    {prop:StageDataProp, sprite:Null<StageProp>}>
  {
    var stage:Stage = cast stageObject.sprite;
    var data:Null<StageData> = stage._data;
    if (data == null || index < 0 || index >= data.props.length) return null;

    state.clearSelectionDither();

    backUpStageData(state, stageObject.id, data);
    var prop:StageDataProp = data.props.splice(index, 1)[0];
    var sprite:Null<StageProp> = stage.dataPropSprites.splice(index, 1)[0];
    if (sprite != null)
    {
      stage.remove(sprite, true);
      @:privateAccess
      {
        var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
        if (bopper != null) stage.boppers.remove(bopper);
        var name:Null<String> = prop.name;
        if (name != null && stage.namedProps.get(name) == sprite) stage.namedProps.remove(name);
      }
      state.removedPropSprites.push(sprite);
    }

    onStagePropsChanged(state);
    return {
      prop: prop,
      sprite: sprite
    };
  }

  /**
   * Show the stage's props again after one was added or taken off.
   */
  static function onStagePropsChanged(state:AssetEditorState):Void
  {
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.onStagePropsChanged();
  }

  /**
   * Back up a stage's data before its first edit.
   */
  static function backUpStageData(state:AssetEditorState, stageId:String, data:StageData):Void
  {
    if (!state.stageDataBackups.exists(stageId)) state.stageDataBackups.set(stageId, data.serialize(false));
  }

  static function forgetPropSprite(state:AssetEditorState, sprite:StageProp):Void
  {
    state.propTextures.remove(sprite);
    state.propAtlasSettings.remove(sprite);
    state.propAnimations.remove(sprite);
  }

  /**
   * Destroy an object's sprite, and what its script added.
   */
  static function destroyObjectSprites(object:AssetEditorObject):Void
  {
    object.sprite.destroy();
    for (companion in object.companions) companion.destroy();
    object.companions = [];
  }

  /**
   * Forget the camera focus points worked out for a stage.
   */
  public static function clearStageFocus(state:AssetEditorState, stageId:String):Void
  {
    for (key in[for (key in state.stageOpponentFocus.keys()) key])
    {
      if (!key.startsWith('$stageId:')) continue;
      state.stageOpponentFocus.get(key)?.put();
      state.stageOpponentFocus.remove(key);
    }
  }

  /**
   * Free every object which was taken out of the editor.
   */
  public static function freeRemovedObjects(state:AssetEditorState):Void
  {
    state.clearSelectionDither();

    var removed:Array<AssetEditorObject> = state.removedObjects;
    state.removedObjects = [];

    for (sprite in state.removedPropSprites)
    {
      forgetPropSprite(state, sprite);
      sprite.destroy();
    }
    state.removedPropSprites = [];

    for (object in removed)
    {
      if (object.category == STAGE) continue;
      removeFromStage(state, object);
      var character:Null<BaseCharacter> = object.character;
      if (character != null) state.stageCharacterScales.remove(character);
      destroyObjectSprites(object);
    }

    for (object in removed)
    {
      if (object.category != STAGE) continue;
      var stage:Stage = cast object.sprite;
      for (sprite in stage.dataPropSprites)
      {
        if (sprite != null) forgetPropSprite(state, sprite);
      }
      state.objectLayer.remove(stage, true);
      disposeStage(stage);
      state.stageCameraFilters.remove(object.id);
      clearStageFocus(state, object.id);
    }
  }

  public static function getLoadedStage(state:AssetEditorState):Null<AssetEditorObject>
  {
    for (object in state.placedObjects)
    {
      if (object.category == STAGE && object.alive) return object;
    }
    return null;
  }

  /**
   * Build a stage.
   * @return The stage, or `null` if it couldn't be built.
   */
  public static function buildStageObject(state:AssetEditorState, stageId:String):Null<AssetEditorObject>
  {
    for (object in state.removedObjects)
    {
      if (object.category == STAGE && object.id == stageId) return object;
    }

    var stage:Null<Stage> = StageRegistry.instance.fetchEntry(stageId);
    if (stage == null)
    {
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Load Stage', 'The stage "$stageId" doesn\'t exist.', Error);
      return null;
    }

    state.camGame.filters = [];
    var previousCamera:FlxCamera = FlxG.camera;
    FlxG.camera = state.camGame;

    // Props with textures from disk are loaded while the stage builds, for its script to find.
    Stage.customPropLoader = (sprite, prop) -> loadExternalFrames(state, sprite, prop);
    try
    {
      stage.revive();
      stage.cameras = [new FunkinCamera('assetEditorStageBuild')];
      var event:ScriptEvent = ScriptEvent.get(CREATE);
      ScriptEventDispatcher.callEvent(stage, event);
      event.finish();
    }
    catch (e:Dynamic)
    {
      Stage.customPropLoader = null;
      FlxG.camera = previousCamera;
      state.camGame.filters = [];
      disposeStage(stage);
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Load Stage', 'Failed to build "$stageId": $e', Error);
      return null;
    }

    Stage.customPropLoader = null;
    FlxG.camera = previousCamera;
    state.stageCameraFilters.set(stageId, state.camGame.filters ?? []);
    buildExternalProps(state, stage);

    var props:Array<StageDataProp> = stage._data?.props ?? [];
    for (i => sprite in stage.dataPropSprites)
    {
      var prop:Null<StageDataProp> = props[i];
      if (sprite == null || prop == null) continue;
      state.propTextures.set(sprite, prop.assetPath);
      state.propAnimations.set(sprite, prop.animations ?? []);
    }
    state.camGame.filters = [];

    return new AssetEditorObject(STAGE, stageId, stage);
  }

  /**
   * Give a prop the frames of its texture from disk.
   * @return Whether the prop's texture is from disk.
   */
  static function loadExternalFrames(state:AssetEditorState, sprite:StageProp, prop:StageDataProp):Bool
  {
    if (!isExternalPropAsset(prop.assetPath)) return false;
    try
    {
      if ((prop.animations ?? []).length > 0) loadExternalAnimatedFrames(state, sprite, prop);
      else
      {
        var graphic:Null<FlxGraphic> = loadExternalGraphic(state, '${prop.assetPath}.png');
        if (graphic != null) sprite.frames = graphic.imageFrame;
      }
    }
    catch (e:Dynamic)
    {
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Load Texture', 'Failed to load "${prop.assetPath}": $e', Error);
    }
    return true;
  }

  /**
   * Build and add the sprites of a stage's props which have textures from disk.
   */
  static function buildExternalProps(state:AssetEditorState, stage:Stage):Void
  {
    var built:Bool = false;
    for (i => prop in stage._data?.props ?? [])
    {
      var existing:Null<StageProp> = stage.dataPropSprites[i];
      // if scripts destroy props... grrr
      if (existing != null && existing.animation == null)
      {
        stage.dataPropSprites[i] = null;
        @:privateAccess stage.boppers.remove(cast existing);
        stage.remove(existing, true);
        var named:Map<String, StageProp> = @:privateAccess stage.namedProps;
        var propName:Null<String> = prop.name;
        if (propName != null && named.get(propName) == existing) named.remove(propName);
      }
      else if (existing != null || !isExternalPropAsset(prop.assetPath)) continue;
      var sprite:Null<StageProp> = buildPropSprite(state, stage, prop);
      if (sprite == null) continue;

      stage.dataPropSprites[i] = sprite;
      var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
      if (bopper != null) stage.addBopper(bopper, prop.name);
      else
        stage.addProp(sprite, prop.name);
      built = true;
    }
    if (built) stage.refresh();
  }

  /**
   * Apply the loaded stage's camera filters to the game camera.
   */
  public static function applyStageCameraFilters(state:AssetEditorState):Void
  {
    var loaded:Null<AssetEditorObject> = getLoadedStage(state);
    state.gameView.stageFilters = loaded != null ? (state.stageCameraFilters.get(loaded.id) ?? []) : [];
  }

  /**
   * Update the loaded stage, for its scripts.
   */
  public static function updateLoadedStage(state:AssetEditorState, elapsed:Float):Void
  {
    var loaded:Null<AssetEditorObject> = getLoadedStage(state);
    if (loaded == null) return;

    var stage:Stage = cast loaded.sprite;
    var previousCamera:FlxCamera = FlxG.camera;
    FlxG.camera = state.camGame;
    state.camGame.scroll.copyFrom(state.gameCameraScroll);
    ScriptEventDispatcher.callEvent(stage, new UpdateScriptEvent(elapsed));
    updateStageBeats(state, stage, elapsed);
    updateEditedPropAnimation(state);
    FlxG.camera = previousCamera;
    state.resetGameCamera();
  }

  /**
   * Update the loaded stage's step and beat, for its scripts.
   */
  static function updateStageBeats(state:AssetEditorState, stage:Stage, elapsed:Float):Void
  {
    var stepLength:Float = 60 / Constants.DEFAULT_BPM / Constants.STEPS_PER_BEAT;
    state.stageStepTime += elapsed / stepLength;

    var targetStep:Int = Math.floor(state.stageStepTime);
    if (targetStep - state.stageStep > MAX_STEPS_PER_FRAME) state.stageStep = targetStep - MAX_STEPS_PER_FRAME;

    while (state.stageStep < targetStep)
    {
      state.stageStep++;
      var step:Int = state.stageStep;
      var beat:Int = Math.floor(step / Constants.STEPS_PER_BEAT);

      var isBeat:Bool = step % Constants.STEPS_PER_BEAT == 0;
      var edited:Null<Bopper> = getEditedPropBopper(state);
      var danceEvery:Float = edited?.danceEvery ?? 0;
      if (edited != null) edited.danceEvery = 0;
      ScriptEventDispatcher.callEvent(stage, new SongTimeScriptEvent(SONG_STEP_HIT, beat, step));
      if (isBeat) ScriptEventDispatcher.callEvent(stage, new SongTimeScriptEvent(SONG_BEAT_HIT, beat, step));
      if (edited != null)
      {
        edited.danceEvery = danceEvery;
        if (danceEvery > 0 && step % (danceEvery * Constants.STEPS_PER_BEAT) == 0) playEditedPropAnimation(state, edited, true);
      }

      for (character in getDancingCharacters(state, stage))
      {
        ScriptEventDispatcher.callEvent(character, new SongTimeScriptEvent(SONG_STEP_HIT, beat, step));
        if (isBeat) ScriptEventDispatcher.callEvent(character, new SongTimeScriptEvent(SONG_BEAT_HIT, beat, step));
      }
    }
  }

  /**
   * The animated prop selected in the Build tab.
   */
  static function getEditedPropBopper(state:AssetEditorState):Null<Bopper>
  {
    var propertiesToolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    if (propertiesToolbox == null || propertiesToolbox.hidden) return null;
    return Std.downcast(propertiesToolbox.getSelectedPropSprite(), Bopper);
  }

  static function updateEditedPropAnimation(state:AssetEditorState):Void
  {
    var bopper:Null<Bopper> = getEditedPropBopper(state);
    if (bopper != null) playEditedPropAnimation(state, bopper, false);
  }

  /**
   * Play the animation picked for the prop being edited.
   * @param beat Whether it's the prop's beat.
   */
  static function playEditedPropAnimation(state:AssetEditorState, bopper:Bopper, beat:Bool):Void
  {
    var name:Null<String> = AssetEditorToolboxHandler.getPropertiesToolbox(state)?.getPreviewedPropAnimation();
    if (name == null || !bopper.animation.exists(name)) return;

    // Dance animations restart on the beat, the others when they finish.
    var bops:Bool = isDanceAnimation(name) && bopper.danceEvery > 0;
    if (bopper.animation.name != name || (bops ? beat : bopper.animation.finished)) bopper.playAnimation(name, true);
  }

  static function isDanceAnimation(name:String):Bool
  {
    return name.startsWith('idle') || name.startsWith('danceLeft') || name.startsWith('danceRight');
  }

  /**
   * The point the camera focuses on for a character type on a stage.
   */
  public static function getCharacterFocus(state:AssetEditorState, stage:Stage, stageId:String, type:CharacterType):Null<FlxPoint>
  {
    var mapKey:Null<String> = getStageCharacterKey(type);
    var index:Int = STAGE_CHARACTER_TYPES.indexOf(type);
    if (mapKey == null || index < 0) return null;

    @:privateAccess
    var placed:Null<BaseCharacter> = stage.characters.get(mapKey);
    if (placed != null && placed.alive) return placed.cameraFocusPoint;

    var charId:String = getStageCharacterIds(state, stageId)[index] ?? '';
    if (charId.length == 0) return null;

    var key:String = '$stageId:$mapKey:$charId';
    var cached:Null<FlxPoint> = state.stageOpponentFocus.get(key);
    if (cached != null) return cached;

    var charData:Null<StageDataCharacter> = getStageCharacterData(stage._data, type);
    if (charData == null) return null;
    var position:Array<Float> = charData.position ?? [0, 0];
    var cameraOffsets:Array<Float> = charData.cameraOffsets ?? getDefaultCameraOffsets(type);
    var offsetKey:String = '$charId:${charData.scale ?? 1.0}';
    var offset:Null<FlxPoint> = state.stageFocusOffsets.get(offsetKey);
    if (offset == null)
    {
      offset = measureFocusOffset(state, stage, charId, type, position, cameraOffsets);
      if (offset == null) return null;
      state.stageFocusOffsets.set(offsetKey, offset);
    }

    var focus:FlxPoint = FlxPoint.get(position[0] + offset.x + cameraOffsets[0], position[1] + offset.y + cameraOffsets[1]);
    state.stageOpponentFocus.set(key, focus);
    return focus;
  }

  /**
   * Build a character to measure its camera focus point, then destroy it.
   */
  static function measureFocusOffset(state:AssetEditorState,
    stage:Stage,
    charId:String,
    type:CharacterType,
    position:Array<Float>,
    cameraOffsets:Array<Float>):Null<FlxPoint>
  {
    var mapKey:Null<String> = getStageCharacterKey(type);
    if (mapKey == null) return null;
    var character:Null<BaseCharacter> = AssetEditorCharacterDataHandler.instantiateCharacter(state, charId);
    if (character == null) return null;

    @:privateAccess
    var previous:Null<BaseCharacter> = stage.characters.get(mapKey);
    stage.addCharacter(character, type);
    stage.remove(character, true);
    @:privateAccess
    if (previous != null) stage.characters.set(mapKey, previous);
    else
      stage.characters.remove(mapKey);

    var focus:FlxPoint = character.cameraFocusPoint;
    var offset:FlxPoint = FlxPoint.get(focus.x - position[0] - cameraOffsets[0], focus.y - position[1] - cameraOffsets[1]);
    character.destroy();
    return offset;
  }

  /**
   * The game camera's zoom on the loaded stage, or 1 with no stage loaded.
   */
  public static function getStageCameraZoom(state:AssetEditorState):Float
  {
    var loaded:Null<AssetEditorObject> = getLoadedStage(state);
    if (loaded == null) return 1.0;
    var zoom:Float = (cast loaded.sprite : Stage)._data?.cameraZoom ?? 1.0;
    return zoom > 0 ? zoom : 1.0;
  }

  /**
   * Take every stage out of the editor, with the characters on them.
   */
  public static function disposeAllStages(state:AssetEditorState):Void
  {
    // Props taken off a stage are freed on their own.
    for (sprite in state.removedPropSprites) sprite.destroy();
    state.removedPropSprites = [];

    for (list in [state.placedObjects, state.removedObjects])
    {
      for (object in list.copy())
      {
        if (object.parentStage == null) continue;
        removeFromStage(state, object);
        list.remove(object);
        destroyObjectSprites(object);
      }
    }
    state.stageCharacterScales.clear();
    for (offset in state.stageFocusOffsets) offset.put();
    state.stageFocusOffsets.clear();

    for (list in [state.placedObjects, state.removedObjects])
    {
      for (object in list.copy())
      {
        if (object.category != STAGE) continue;
        list.remove(object);
        state.objectLayer.remove(object.sprite, true);
        disposeStage(cast object.sprite);
      }
    }
    state.stageCameraFilters.clear();
    state.gameView.stageFilters = [];
    restoreStageData(state);
    forgetCreatedStages(state);
  }

  /**
   * Take apart a stage. The registry keeps stages, so it isn't destroyed.
   */
  static function disposeStage(stage:Stage):Void
  {
    try
    {
      ScriptEventDispatcher.callEvent(stage, new ScriptEvent(DESTROY, false));
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorStageHandler - Failed to clean up stage ${stage.id}: $e');
    }
    @:nullSafety(Off) stage.cameras = null;
    stage.kill();
  }

  // ==============================
  // CHARACTERS
  // ==============================

  /**
   * The characters of a stage, as `[opponent, girlfriend, player]`.
   */
  public static function getStageCharacterIds(state:AssetEditorState, stageId:String):Array<String>
  {
    var ids:Null<Array<String>> = state.stageCharacterIds.get(stageId);
    if (ids == null)
    {
      ids = findSongCharacterIds(stageId);
      state.stageCharacterIds.set(stageId, ids);
    }
    return ids;
  }

  /**
   * The characters of the first song which uses a stage.
   * Falls back to `dad`, `gf` and `bf`.
   */
  static function findSongCharacterIds(stageId:String):Array<String>
  {
    var songIds:Array<String> = SongRegistry.instance.listEntryIds();
    songIds.sort(SortUtil.alphabetically);

    for (songId in songIds)
    {
      var song:Null<Song> = SongRegistry.instance.fetchEntry(songId);
      if (song == null) continue;

      @:privateAccess
      var metadata:Map<String, SongMetadata> = song._metadata;
      var variations:Array<String> = [for (variation in metadata.keys()) variation];
      variations.sort((a, b) -> a == Constants.DEFAULT_VARIATION ? -1 : (b == Constants.DEFAULT_VARIATION ? 1 : SortUtil.alphabetically(a, b)));

      for (variation in variations)
      {
        var playData = metadata.get(variation)?.playData;
        if (playData == null || playData.stage != stageId || playData.characters == null) continue;
        return [
          playData.characters.opponent,
          playData.characters.girlfriend,
          playData.characters.player
        ];
      }
    }

    return ['dad', 'gf', 'bf'];
  }

  /**
   * Build a character which is part of a stage.
   * @return The character's object, or `null` if it couldn't be made.
   */
  public static function buildStageCharacter(state:AssetEditorState, stageObject:AssetEditorObject, charId:String, type:CharacterType):Null<AssetEditorObject>
  {
    var stage:Stage = cast stageObject.sprite;
    var character:Null<BaseCharacter> = AssetEditorCharacterDataHandler.instantiateCharacter(state, charId);
    if (character == null)
    {
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Place Character', 'Couldn\'t make the character "$charId".', Error);
      return null;
    }

    stage.addCharacter(character, type);

    var membersBefore:Array<FlxSprite> = stage.members.copy();
    character.currentStage = stage;
    try
    {
      var event:ScriptEvent = ScriptEvent.get(ADDED);
      ScriptEventDispatcher.callEvent(character, event);
      event.finish();
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorStageHandler - The script of "$charId" failed when added: $e');
    }
    var companions:Array<FlxSprite> = [for (member in stage.members) if (member != null && member != character && !membersBefore.contains(member)) member];
    for (companion in companions) stage.remove(companion, true);
    stage.remove(character, true);

    // The stage scales it on top of its own scale.
    var baseScale:Float = character.getBaseScale();
    state.stageCharacterScales.set(character, baseScale != 0 ? character.scale.x / baseScale : 1.0);

    var object:AssetEditorObject = new AssetEditorObject(CHARACTER, charId, character);
    object.parentStage = stage;
    object.companions = companions;
    return object;
  }

  /**
   * Add the companions of a stage's character to the editor.
   */
  public static function addLooseCompanions(state:AssetEditorState, object:AssetEditorObject):Void
  {
    var character:Null<BaseCharacter> = object.character;
    if (character == null || object.parentStage != null) return;

    var madeHost:Null<Stage> = null;
    try
    {
      madeHost = new Stage('assetEditorCompanionHost', {
        data: new StageData()
      });
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorStageHandler - Couldn\'t make a stage for the companions of "${object.id}": $e');
    }
    if (madeHost == null) return;
    var host:Stage = madeHost;

    var previousStage:Null<Stage> = character.currentStage;
    character.currentStage = host;
    try
    {
      var event:ScriptEvent = ScriptEvent.get(ADDED);
      ScriptEventDispatcher.callEvent(character, event);
      event.finish();
    }
    catch (e:Dynamic)
    {
      trace('AssetEditorStageHandler - The script of "${object.id}" failed when added: $e');
    }
    character.currentStage = previousStage;

    var companions:Array<FlxSprite> = [for (member in host.members) if (member != null && member != character) member];
    for (companion in companions)
    {
      host.remove(companion, true);
      companion.cameras = [state.camGame];
    }

    object.companions = companions;
    object.companionZOffsets = [for (companion in companions) companion.zIndex - character.zIndex];
  }

  /**
   * Put an object which is part of a stage back on it.
   */
  public static function addToStage(state:AssetEditorState, object:AssetEditorObject):Void
  {
    var stage:Null<Stage> = object.parentStage;
    if (stage == null) return;

    // The stage keeps its characters by type, for its script.
    var character:Null<BaseCharacter> = object.character;
    if (character != null)
    {
      var key:Null<String> = getStageCharacterKey(character.characterType);
      @:privateAccess
      if (key != null) stage.characters.set(key, character);
    }

    stage.add(object.sprite);
    for (companion in object.companions) stage.add(companion);
    stage.refresh(); // Layer it between the props.
  }

  /**
   * Take an object which is part of a stage off it.
   */
  public static function removeFromStage(state:AssetEditorState, object:AssetEditorObject):Void
  {
    var stage:Null<Stage> = object.parentStage;
    if (stage == null) return;

    var character:Null<BaseCharacter> = object.character;
    if (character != null)
    {
      @:privateAccess
      for (key in[for (key => placed in stage.characters) if (placed == character) key]) stage.characters.remove(key);
    }

    stage.remove(object.sprite, true);
    for (companion in object.companions) stage.remove(companion, true);
  }

  static function getStageCharacterKey(type:CharacterType):Null<String>
  {
    return switch (type)
    {
      case BF:
        'bf';
      case GF:
        'gf';
      case DAD:
        'dad';
      default:
        null;
    };
  }

  /**
   * The characters on a stage which dance to the beat. The selected one doesn't.
   */
  static function getDancingCharacters(state:AssetEditorState, stage:Stage):Array<BaseCharacter>
  {
    var result:Array<BaseCharacter> = [];
    for (object in state.placedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character == null || object.parentStage != stage || state.selectedObjects.contains(object)) continue;
      result.push(character);
    }
    return result;
  }

  // ==============================
  // DATA
  // ==============================

  /**
   * Make a separate copy of stage data.
   */
  public static function cloneStageData(data:StageData, stageId:String):Null<StageData>
  {
    return parseStageData(data.serialize(false), stageId);
  }

  static function parseStageData(json:String, stageId:String):Null<StageData>
  {
    var parser = new json2object.JsonParser<StageData>({
      ignoreUnknownVariables: Constants.REGISTRY_IGNORE_UNKNOWN_VARIABLES
    });
    parser.fromJson(json, stageId);
    if (parser.errors.length > 0)
    {
      trace('AssetEditorStageHandler - Could not read stage data: $stageId');
      return null;
    }
    return parser.value;
  }

  /**
   * Apply a snapshot of stage data to a stage.
   * @param refreshToolbox Whether to show the change in the Properties toolbox.
   */
  public static function applyStageSnapshot(state:AssetEditorState, stageObject:AssetEditorObject, json:String, refreshToolbox:Bool):Void
  {
    var stage:Stage = cast stageObject.sprite;
    var data:Null<StageData> = stage._data;
    if (data == null) return;

    backUpStageData(state, stageObject.id, data);

    var snapshot:Null<StageData> = parseStageData(json, stageObject.id);
    if (snapshot == null) return;
    copyStageMetadata(snapshot, data);

    applyStageCharacterData(state, stageObject);
    applyStagePropData(state, stageObject);

    // The name shows in the Objects toolbox.
    AssetEditorToolboxHandler.getObjectsToolbox(state)?.reloadEntries();

    if (refreshToolbox) AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  /**
   * Copy a stage's data onto another, in place.
   */
  static function copyStageMetadata(source:StageData, target:StageData):Void
  {
    target.name = source.name;
    target.cameraZoom = source.cameraZoom;
    target.directory = source.directory;
    target.characters = source.characters;
    target.props = source.props;
  }

  /**
   * Update every prop's sprite on a stage to match its data.
   */
  static function applyStagePropData(state:AssetEditorState, stageObject:AssetEditorObject):Void
  {
    var stage:Stage = cast stageObject.sprite;
    var data:Null<StageData> = stage._data;
    if (data == null) return;

    var layersChanged:Bool = false;
    for (i => dataProp in data.props)
    {
      var sprite:Null<StageProp> = stage.dataPropSprites[i];
      if (sprite != null && applyPropToSprite(state, stage, sprite, dataProp)) layersChanged = true;
    }
    if (layersChanged) stage.refresh();
  }

  /**
   * Replace a prop's data.
   * @param refreshToolbox Whether to show the change in the Properties toolbox.
   */
  public static function applyStageProp(state:AssetEditorState, stageObject:AssetEditorObject, index:Int, prop:StageDataProp, refreshToolbox:Bool):Void
  {
    var stage:Stage = cast stageObject.sprite;
    var data:Null<StageData> = stage._data;
    if (data == null || index < 0 || index >= data.props.length) return;

    backUpStageData(state, stageObject.id, data);
    data.props[index] = prop;

    var sprite:Null<StageProp> = stage.dataPropSprites[index];
    if (sprite != null && applyPropToSprite(state, stage, sprite, prop))
    {
      stage.refresh();
      if (!refreshToolbox) AssetEditorToolboxHandler.getPropertiesToolbox(state)?.sortStageProps();
    }

    if (refreshToolbox) AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  /**
   * Update a prop's sprite to match its data.
   * @return Whether its layer changed.
   */
  static function applyPropToSprite(state:AssetEditorState, stage:Stage, sprite:StageProp, dataProp:StageDataProp):Bool
  {
    var isSolidColor:Bool = dataProp.assetPath.startsWith('#');
    var isAtlas:Bool = isAtlasProp(dataProp);

    var atlasSettingsJson:String = haxe.Json.stringify(dataProp.atlasSettings);
    var lastAtlasSettings:Null<String> = state.propAtlasSettings.get(sprite);
    state.propAtlasSettings.set(sprite, atlasSettingsJson);
    var atlasSettingsChanged:Bool = isAtlas && lastAtlasSettings != null && lastAtlasSettings != atlasSettingsJson;

    var textureChanged:Bool =
      !isSolidColor
      && (state.propTextures.get(sprite) != dataProp.assetPath || (atlasSettingsChanged && isExternalPropAsset(dataProp.assetPath)));
    if (textureChanged) loadPropTexture(state, stage, sprite, dataProp);
    else if (!isSolidColor && state.propAnimations.exists(sprite) && state.propAnimations.get(sprite) != (dataProp.animations ?? []))
    {
      applyPropAnimations(state, sprite, dataProp);
    }

    var scaleX:Float = 1.0;
    var scaleY:Float = 1.0;
    switch (dataProp.scale ?? Left(1.0))
    {
      case Left(value):
        scaleX = scaleY = value;
      case Right(values):
        scaleX = values[0];
        scaleY = values[1];
    }

    if (isSolidColor)
    {
      sprite.makeSolidColor(Std.int(scaleX), Std.int(scaleY), FlxColor.fromString(dataProp.assetPath));
    }
    else if (textureChanged || sprite.scale.x != scaleX || sprite.scale.y != scaleY)
    {
      // Only when it changed, since this resets an animated prop's offsets.
      sprite.scale.set(scaleX, scaleY);
      sprite.updateHitbox();
    }

    sprite.x = dataProp.position[0];
    sprite.y = dataProp.position[1];
    sprite.alpha = dataProp.alpha ?? 1.0;
    sprite.antialiasing = !(dataProp.isPixel ?? false);
    sprite.angle = dataProp.angle ?? 0.0;
    sprite.flipX = dataProp.flipX ?? false;
    sprite.flipY = dataProp.flipY ?? false;
    if (!isSolidColor) sprite.color = FlxColor.fromString(dataProp.color ?? '#FFFFFF') ?? FlxColor.WHITE;
    @:privateAccess sprite.blend = BlendMode.fromString(dataProp.blend ?? '');
    if (atlasSettingsChanged) applyAtlasSettingsToSprite(sprite, dataProp);

    var scroll:FlxPoint = state.originalScrollFactors.get(sprite) ?? sprite.scrollFactor;
    var scrollData:Array<Float> = dataProp.scroll ?? [1, 1];
    scroll.set(scrollData[0], scrollData[1]);

    var zIndex:Int = dataProp.zIndex ?? 0;
    var layerChanged:Bool = sprite.zIndex != zIndex;
    if (layerChanged) sprite.zIndex = zIndex;

    var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
    if (bopper != null)
    {
      bopper.danceEvery = dataProp.danceEvery ?? 0.0;
      bopper.originalPosition.set(dataProp.position[0], dataProp.position[1]);
    }
    return layerChanged;
  }

  static function isAtlasProp(prop:StageDataProp):Bool
  {
    return (prop.animations ?? []).length > 0 && (prop.animType ?? '').toLowerCase() == 'animateatlas';
  }

  /**
   * Load the frames of a prop's texture from disk, for an animated prop.
   */
  static function loadExternalAnimatedFrames(state:AssetEditorState, sprite:StageProp, prop:StageDataProp):Void
  {
    var texture:AssetEditorCharacterTexture = getExternalPropTexture(state, prop.assetPath, (prop.animType ?? 'sparrow').toLowerCase());
    if (!isAtlasProp(prop))
    {
      sprite.frames = texture.buildFrames();
      return;
    }
    sprite.frames = texture.buildFrames(cast prop.atlasSettings);
    applyAtlasSettingsToSprite(sprite, prop);
  }

  /**
   * Apply the texture atlas settings which are read when drawing a prop.
   */
  static function applyAtlasSettingsToSprite(sprite:StageProp, prop:StageDataProp):Void
  {
    var settings:Null<TextureAtlasData> = prop.atlasSettings;
    // Setting it updates the timeline bounds, so only when it changed.
    var stageMatrix:Bool = settings?.applyStageMatrix ?? false;
    if (sprite.applyStageMatrix != stageMatrix) sprite.applyStageMatrix = stageMatrix;
    sprite.postStageMatrixApply = settings?.postStageMatrixApply ?? false;
    sprite.useRenderTexture = settings?.useRenderTexture ?? false;
  }

  /**
   * Whether a prop's asset is a file on disk.
   */
  public static function isExternalPropAsset(assetPath:String):Bool
  {
    return !assetPath.startsWith('#') && Path.isAbsolute(assetPath);
  }

  static function loadPropTexture(state:AssetEditorState, stage:Stage, sprite:StageProp, dataProp:StageDataProp):Void
  {
    var isAnimated:Bool = (dataProp.animations ?? []).length > 0;
    var animType:String = (dataProp.animType ?? 'sparrow').toLowerCase();
    var path:String = dataProp.assetPath;
    var folder:String = 'gameplay/stages/${stage.id}';

    try
    {
      if (isExternalPropAsset(path))
      {
        if (isAnimated) loadExternalAnimatedFrames(state, sprite, dataProp);
        else
        {
          var graphic:Null<FlxGraphic> = loadExternalGraphic(state, '$path.png');
          if (graphic == null) throw 'Couldn\'t read $path.png';
          sprite.frames = graphic.imageFrame;
        }
      }
      else if (isAnimated)
      {
        switch (animType)
        {
          case 'packer':
            sprite.loadPacker(funkin.assets.Paths.formatRelative(path, folder, Constants.EXT_IMAGE));
          case 'animateatlas':
            sprite.loadTextureAtlas(funkin.assets.Paths.formatRelative(path, folder), null, cast dataProp.atlasSettings);
          default:
            sprite.loadSparrow(funkin.assets.Paths.formatRelative(path, folder, Constants.EXT_IMAGE));
        }
      }
      else
        sprite.loadTexture(funkin.assets.Paths.formatRelative(path, folder, 'png'));
    }
    catch (e:Dynamic)
    {
      AssetEditorSaveHandler.notify(state, 'Couldn\'t Load Texture', 'Failed to load "$path": $e', Error);
    }
    state.propTextures.set(sprite, path);

    if (!isAnimated) return;
    state.propAnimations.remove(sprite);
    applyPropAnimations(state, sprite, dataProp);
  }

  /**
   * A spritesheet or texture atlas for a prop, loaded from disk.
   * @param path The spritesheet's path without its extension, or the texture atlas folder.
   */
  public static function getExternalPropTexture(state:AssetEditorState, path:String, animType:String):AssetEditorCharacterTexture
  {
    var cached:Null<AssetEditorCharacterTexture> = state.externalPropTextures.get(path);
    if (cached != null) return cached;

    var result = AssetEditorCharacterTexture.load(animType == 'animateatlas' ? path : '$path.xml');
    var texture:Null<AssetEditorCharacterTexture> = result.texture;
    if (texture == null) throw result.error ?? 'Couldn\'t read $path';
    state.externalPropTextures.set(path, texture);
    return texture;
  }

  /**
   * Update a sprite's animations to match its prop's data.
   */
  static function applyPropAnimations(state:AssetEditorState, sprite:StageProp, dataProp:StageDataProp):Void
  {
    var animations:Array<AnimationData> = dataProp.animations ?? [];
    var previous:Null<Array<AnimationData>> = state.propAnimations.get(sprite);
    state.propAnimations.set(sprite, animations);

    // Each animation as it was last added.
    var before:Map<String, String> = [];
    if (previous != null) for (anim in previous) before.set(anim.name, haxe.Json.stringify(anim));

    var playing:Null<String> = sprite.animation.name;
    var playingChanged:Bool = false;
    if (previous == null)
    {
      sprite.animation.destroyAnimations();
      playingChanged = true;
    }
    else
    {
      var names:Array<String> = [for (anim in animations) anim.name];
      for (name in before.keys())
      {
        if (names.contains(name)) continue;
        removeAnimation(sprite, name);
        if (name == playing) playingChanged = true;
      }
    }

    var animType:String = (dataProp.animType ?? 'sparrow').toLowerCase();
    for (anim in animations)
    {
      if (previous != null && before.get(anim.name) == haxe.Json.stringify(anim)) continue;
      removeAnimation(sprite, anim.name);
      if (anim.name == playing) playingChanged = true;
      switch (animType)
      {
        case 'packer':
          var indices:Null<Array<Int>> = anim.frameIndices;
          if (indices != null) sprite.animation.add(anim.name, indices);
        case 'animateatlas':
          FlxAnimationUtil.addTextureAtlasAnimations(sprite, [anim]);
        default:
          FlxAnimationUtil.addAtlasAnimation(sprite, anim);
      }
    }

    var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
    if (bopper == null) return;
    for (anim in animations)
    {
      var offsets:Array<Float> = anim.offsets ?? [0, 0];
      bopper.setAnimationOffsets(anim.name, offsets[0], offsets[1]);
    }
    if (!playingChanged) return;
    var next:Null<String> = playing != null && sprite.animation.exists(playing) ? playing : dataProp.startingAnimation;
    if (next != null && sprite.animation.exists(next)) bopper.playAnimation(next, true);
  }

  /**
   * Take an animation off a sprite.
   * Flixel keeps updating the one playing after it's removed, so it's stopped first.
   */
  @:nullSafety(Off)
  static function removeAnimation(sprite:StageProp, name:String):Void
  {
    if (!sprite.animation.exists(name)) return;
    @:privateAccess
    if (sprite.animation.name == name) sprite.animation._curAnim = null;
    sprite.animation.remove(name);
  }

  /**
   * Load an image from disk for a prop.
   */
  static function loadExternalGraphic(state:AssetEditorState, path:String):Null<FlxGraphic>
  {
    var key:String = 'assetEditorProp:$path';
    var graphic:Null<FlxGraphic> = FlxG.bitmap.get(key);
    if (graphic != null) return graphic;

    var bitmap:Null<BitmapData> = BitmapData.fromFile(path);
    if (bitmap == null) return null;
    graphic = FlxG.bitmap.add(bitmap, false, key);
    if (graphic == null) return null;
    graphic.persist = true;
    graphic.destroyOnNoUse = false;
    state.externalPropGraphicKeys.push(key);
    return graphic;
  }

  /**
   * Remove the images loaded from disk for props.
   */
  public static function disposeExternalPropGraphics(state:AssetEditorState):Void
  {
    for (key in state.externalPropGraphicKeys) FlxG.bitmap.removeByKey(key);
    state.externalPropGraphicKeys = [];
    state.propTextures.clear();
    state.propAtlasSettings.clear();
    state.propAnimations.clear();
    state.externalPropTextures.clear();
  }

  /**
   * Move the characters on a stage to where its data puts them.
   */
  public static function applyStageCharacterData(state:AssetEditorState, stageObject:AssetEditorObject):Void
  {
    var stage:Stage = cast stageObject.sprite;
    for (list in [state.placedObjects, state.removedObjects])
    {
      for (object in list)
      {
        var character:Null<BaseCharacter> = object.character;
        if (object.parentStage != stage || character == null) continue;
        // What the character's script added moves with it.
        var oldX:Float = character.x;
        var oldY:Float = character.y;
        placeOnStage(state, stage, character);
        for (companion in object.companions)
        {
          companion.x += character.x - oldX;
          companion.y += character.y - oldY;
        }
      }
    }
    stage.refresh();
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.sortStageProps();
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refreshWorkspacePosition();

    // The focus points may have moved.
    clearStageFocus(state, stageObject.id);
  }

  /**
   * Position and scale a character on a stage, without adding it again.
   */
  static function placeOnStage(state:AssetEditorState, stage:Stage, character:BaseCharacter):Void
  {
    var charData:Null<StageDataCharacter> = getStageCharacterData(stage._data, character.characterType);
    if (charData == null) return;

    var position:Array<Float> = charData.position ?? [0, 0];
    var scale:Float = charData.scale ?? 1.0;
    var cameraOffsets:Array<Float> = charData.cameraOffsets ?? getDefaultCameraOffsets(character.characterType);
    var scroll:Array<Float> = charData.scroll ?? [1, 1];

    character.setScale(character.getBaseScale());
    character.zIndex = charData.zIndex ?? 0;
    character.x = position[0] - character.characterOrigin.x;
    character.y = position[1] - character.characterOrigin.y;

    character.setScale(character.getBaseScale() * scale);
    state.stageCharacterScales.set(character, scale);
    character.originalPosition.set(character.x, character.y);

    character.resetCameraFocusPoint();
    character.cameraFocusPoint.x += cameraOffsets[0];
    character.cameraFocusPoint.y += cameraOffsets[1];

    character.scrollFactor.set(scroll[0], scroll[1]);
    character.alpha = charData.alpha ?? 1.0;
    character.angle = charData.angle ?? 0.0;
  }

  /**
   * The default camera offsets of a character type.
   */
  public static function getDefaultCameraOffsets(type:CharacterType):Array<Float>
  {
    return switch (type)
    {
      case BF:
        [-100, -100];
      case DAD:
        [100, -100];
      default:
        [0, 0];
    };
  }

  public static function getStageCharacterData(data:Null<StageData>, type:CharacterType):Null<StageDataCharacter>
  {
    if (data == null || data.characters == null) return null;
    return switch (type)
    {
      case BF:
        data.characters.bf;
      case GF:
        data.characters.gf;
      case DAD:
        data.characters.dad;
      default:
        null;
    };
  }

  /**
   * Put back the data of every edited stage.
   */
  static function restoreStageData(state:AssetEditorState):Void
  {
    for (stageId => json in state.stageDataBackups)
    {
      var data:Null<StageData> = StageRegistry.instance.fetchEntry(stageId)?._data;
      var backup:Null<StageData> = parseStageData(json, stageId);
      if (data != null && backup != null) copyStageMetadata(backup, data);
    }
    state.stageDataBackups.clear();
  }

  /**
   * A stage's name.
   */
  public static function getStageName(stageId:String):String
  {
    return StageRegistry.instance.fetchEntry(stageId)?.stageName ?? stageId;
  }
}
#end
