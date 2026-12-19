package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFramesCollection;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.play.character.AnimateAtlasCharacter;
import funkin.play.character.BaseCharacter;
import funkin.play.character.MultiAnimateAtlasCharacter;
import funkin.play.character.MultiSparrowCharacter;
import funkin.play.character.SparrowCharacter;
import funkin.play.stage.Stage;
import funkin.ui.debug.asseteditor.AssetEditorCharacterTexture;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorObjectsToolbox;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.util.assets.FlxAnimationUtil;
import haxe.io.Path;

/**
 * One of the textures a character uses.
 */
typedef AssetEditorTextureInfo =
{
  /**
   * The name to show the user.
   */
  var label:String;

  /**
   * The texture's asset path, or `null` for the character's main texture.
   */
  var assetPath:Null<String>;

  /**
   * Whether the texture is a texture atlas.
   */
  var atlas:Bool;
}

/**
 * A frame prefix in a texture. For texture atlases, a frame label or symbol.
 */
typedef AssetEditorFramePrefix =
{
  var name:String;

  /**
   * `framelabel` or `symbol` for texture atlases, empty for spritesheets.
   */
  var animType:String;
}

/**
 * Handles the data of characters in the Asset Editor.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorCharacterDataHandler
{
  /**
   * Matches the frame number at the end of a frame name.
   */
  static final FRAME_NUMBER_SUFFIX:EReg = ~/\d+$/;

  /**
   * Get a character's data to edit, backing it up first.
   */
  public static function editCharacterData(state:AssetEditorState, charId:String):Null<CharacterData>
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null) return null;

    if (!state.characterDataBackups.exists(charId) && !isNewCharacter(state, charId))
    {
      var backup:Null<CharacterData> = cloneCharacterData(data, charId);
      if (backup != null) state.characterDataBackups.set(charId, backup);
    }

    if (!state.characterBaselineJson.exists(charId)) state.characterBaselineJson.set(charId, data.serialize(false));

    return data;
  }

  /**
   * Whether a character has unsaved changes.
   */
  public static function hasUnsavedChanges(state:AssetEditorState, charId:String):Bool
  {
    return state.characterUnsaved.get(charId) ?? computeUnsavedChanges(state, charId);
  }

  static function computeUnsavedChanges(state:AssetEditorState, charId:String):Bool
  {
    if (isNewCharacter(state, charId) && !state.savedCreatedCharacters.exists(charId)) return true;

    var baseline:Null<String> = state.characterBaselineJson.get(charId);
    if (baseline == null) return false;
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    return data != null && data.serialize(false) != baseline;
  }

  /**
   * Work out again whether a character has unsaved changes.
   */
  public static function updateUnsavedState(state:AssetEditorState, charId:String):Void
  {
    var unsaved:Bool = computeUnsavedChanges(state, charId);
    if (state.characterUnsaved.get(charId) == unsaved) return;
    state.characterUnsaved.set(charId, unsaved);
    onCharacterDataChanged(state, charId);
  }

  /**
   * Mark a character as having no unsaved changes.
   */
  public static function markCharacterSaved(state:AssetEditorState, charId:String):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data != null) state.characterBaselineJson.set(charId, data.serialize(false));
    // The saved data stays in the game after the editor closes.
    if (!isCreatedCharacter(state, charId)) state.characterDataBackups.remove(charId);
    if (isNewCharacter(state, charId)) state.savedCreatedCharacters.set(charId, true);
    updateUnsavedState(state, charId);
  }

  /**
   * Update the toolboxes which show a character's name, or whether it's unsaved.
   */
  public static function onCharacterDataChanged(state:AssetEditorState, charId:String):Void
  {
    for (key in[for (key in state.stageFocusOffsets.keys()) key])
    {
      if (!key.startsWith('$charId:')) continue;
      state.stageFocusOffsets.get(key)?.put();
      state.stageFocusOffsets.remove(key);
    }
    var stage:Null<AssetEditorObject> = AssetEditorStageHandler.getLoadedStage(state);
    if (stage != null) AssetEditorStageHandler.clearStageFocus(state, stage.id);

    var objectsToolbox:Null<AssetEditorObjectsToolbox> = cast state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_OBJECTS);
    objectsToolbox?.refreshCharacter(charId);

    var propertiesToolbox:Null<AssetEditorPropertiesToolbox> = cast state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES);
    propertiesToolbox?.updateTitle();
  }

  /**
   * Put back the data of every edited character, and forget the ones made with New Character.
   */
  public static function restoreCharacterData(state:AssetEditorState):Void
  {
    // Created ones go first. A file opened over a game character is one, and the game's data is put back after.
    for (charId in state.createdCharacterTextures.keys())
    {
      @:privateAccess
      CharacterRegistry.characterCache.remove(charId);
    }
    for (charId in state.createdVariations.keys())
    {
      @:privateAccess
      CharacterRegistry.characterCache.remove(charId);
    }

    for (charId => backup in state.characterDataBackups)
    {
      // Variations made in the editor have nothing in the game to put back.
      if (state.createdVariations.exists(charId)) continue;
      @:privateAccess
      CharacterRegistry.characterCache.set(charId, backup);
    }
    state.characterDataBackups.clear();

    var textures:Array<AssetEditorCharacterTexture> = [];
    for (texture in state.createdCharacterTextures)
    {
      if (!textures.contains(texture)) textures.push(texture);
    }
    for (extraTextures in state.createdCharacterExtraTextures)
    {
      for (texture in extraTextures)
      {
        if (!textures.contains(texture)) textures.push(texture);
      }
    }
    for (texture in textures) texture.dispose();

    state.createdCharacterTextures.clear();
    state.createdCharacterExtraTextures.clear();
    state.createdVariations.clear();
    state.characterBaselineJson.clear();
    state.characterUnsaved.clear();
    state.savedCreatedCharacters.clear();
    CharacterRegistry.instance.rebuildCharacterVariations();
  }

  /**
   * Add a character made with New Character.
   */
  public static function createCharacter(state:AssetEditorState,
    charId:String,
    data:CharacterData,
    texture:AssetEditorCharacterTexture,
    ?extraTextures:Array<AssetEditorCharacterTexture>):Void
  {
    @:privateAccess
    CharacterRegistry.characterCache.set(charId, data);
    state.createdCharacterTextures.set(charId, texture);
    state.createdCharacterExtraTextures.set(charId, extraTextures ?? []);
    // An opened file can be a variation.
    CharacterRegistry.instance.rebuildCharacterVariations();
  }

  /**
   * Make the data for a new variation of a character.
   */
  public static function makeVariationData(parentId:String, variationId:String, variationName:String):Null<CharacterData>
  {
    var parentData:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(parentId);
    if (parentData == null) return null;
    var data:Null<CharacterData> = cloneCharacterData(parentData, variationId);
    if (data == null) return null;
    data.variation = {
      parent: CharacterRegistry.instance.getBaseCharacterId(parentId) ?? parentId,
      name: variationName
    };
    return data;
  }

  /**
   * Add a variation made in the editor.
   */
  public static function createVariation(state:AssetEditorState, parentId:String, variationId:String, data:CharacterData):Void
  {
    state.createdVariations.set(variationId, true);

    var texture:Null<AssetEditorCharacterTexture> = state.createdCharacterTextures.get(parentId);
    if (texture != null)
    {
      createCharacter(state, variationId, data, texture, (state.createdCharacterExtraTextures.get(parentId) ?? []).copy());
      return;
    }

    @:privateAccess
    CharacterRegistry.characterCache.set(variationId, data);
    CharacterRegistry.instance.rebuildCharacterVariations();
  }

  /**
   * Change a character's data, and optionally its textures.
   * @param texture The new textures, or `null` to keep the character's own.
   */
  public static function replaceCharacterData(state:AssetEditorState,
    charId:String,
    data:CharacterData,
    texture:Null<AssetEditorCharacterTexture>,
    extraTextures:Array<AssetEditorCharacterTexture>):Void
  {
    // Backs up the character's own data.
    editCharacterData(state, charId);

    if (texture != null) createCharacter(state, charId, data, texture, extraTextures);
    else
    {
      @:privateAccess
      CharacterRegistry.characterCache.set(charId, data);
    }

    AssetEditorCharacterHandler.rebuildCharacters(state, charId);
    AssetEditorCommandHandler.clearHistory(state);
    onCharacterDataChanged(state, charId);
  }

  /**
   * Take out a character made with New Character.
   */
  public static function removeCreatedCharacter(state:AssetEditorState, charId:String):Void
  {
    @:privateAccess
    CharacterRegistry.characterCache.remove(charId);
    state.createdCharacterTextures.remove(charId);
    state.createdCharacterExtraTextures.remove(charId);
    state.createdVariations.remove(charId);
    state.characterDataBackups.remove(charId);
    CharacterRegistry.instance.rebuildCharacterVariations();
  }

  /**
   * Whether a character was made with New Character.
   */
  public static function isCreatedCharacter(state:AssetEditorState, charId:String):Bool
  {
    return state.createdCharacterTextures.exists(charId);
  }

  /**
   * Whether a character was made in the editor, with New Character or as a variation.
   */
  public static function isNewCharacter(state:AssetEditorState, charId:String):Bool
  {
    return isCreatedCharacter(state, charId) || state.createdVariations.exists(charId);
  }

  /**
   * Make an instance of a character.
   */
  public static function instantiateCharacter(state:AssetEditorState, charId:String):Null<BaseCharacter>
  {
    var texture:Null<AssetEditorCharacterTexture> = state.createdCharacterTextures.get(charId);
    if (texture == null)
    {
      var fetched:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(charId, {
        debug: true
      });
      return fetched != null ? muteAnimationScripts(fetched) : null;
    }

    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null) return null;

    var extraTextures:Array<AssetEditorCharacterTexture> = state.createdCharacterExtraTextures.get(charId) ?? [];
    var mainIsAtlas:Bool = texture.type == ANIMATE_ATLAS;

    var isMulti:Bool = data.renderType == CharacterRenderType.MultiAnimateAtlas || data.renderType == CharacterRenderType.MultiSparrow;
    var character:BaseCharacter;
    if (isMulti) character = mainIsAtlas ? new MultiAnimateAtlasCharacter(charId) : new MultiSparrowCharacter(charId);
    else
      character = mainIsAtlas ? new AnimateAtlasCharacter(charId) : new SparrowCharacter(charId);
    if (extraTextures.length == 0) character.frames = texture.buildFrames();
    else
    {
      var ordered:Array<AssetEditorCharacterTexture> = extraTextures.copy();
      if (mainIsAtlas) ordered.unshift(texture);
      else
        ordered.push(texture);
      character.frames = combineTextures(ordered);
    }
    character.debug = true;
    character.antialiasing = !(data.isPixel ?? CharacterData.DEFAULT_ISPIXEL);

    for (anim in data.animations ?? []) addAnimation(character, data, anim);

    character.setScale(data.scale ?? CharacterData.DEFAULT_SCALE);
    character.resetCharacter(true);
    return character;
  }

  /**
   * Combine several textures into one. A texture atlas has to be the base the others are added to.
   */
  static function combineTextures(textures:Array<AssetEditorCharacterTexture>):FlxAtlasFrames
  {
    var baseTexture:Null<AssetEditorCharacterTexture> = null;
    for (texture in textures)
    {
      if (texture.type != ANIMATE_ATLAS) continue;
      baseTexture = texture;
      break;
    }

    @:nullSafety(Off)
    var combined:FlxAtlasFrames = baseTexture != null ? baseTexture.buildFrames() : new FlxAtlasFrames(null);
    for (texture in textures)
    {
      if (texture != baseTexture) combined.addAtlas(texture.buildFrames());
    }
    return combined;
  }

  /**
   * Make a separate copy of character data.
   */
  public static function cloneCharacterData(data:CharacterData, charId:String):Null<CharacterData>
  {
    return parseCharacterData(data.serialize(false), charId);
  }

  public static function parseCharacterData(json:String, charId:String):Null<CharacterData>
  {
    var parser = new json2object.JsonParser<CharacterData>({
      ignoreUnknownVariables: Constants.REGISTRY_IGNORE_UNKNOWN_VARIABLES
    });
    parser.fromJson(json, charId);
    if (parser.errors.length > 0)
    {
      trace('AssetEditorCharacterDataHandler - Could not read character data: $charId');
      return null;
    }
    return CharacterData.validateCharacterData(charId, parser.value);
  }

  /**
   * Apply a snapshot of a character's data.
   * @param json The data, from `CharacterData.serialize()`.
   * @param refreshToolbox Whether to show the change in the Properties toolbox.
   * @param animName The animation to show in the Properties toolbox.
   */
  public static function applyCharacterSnapshot(state:AssetEditorState, charId:String, json:String, refreshToolbox:Bool, ?animName:String):Void
  {
    var data:Null<CharacterData> = editCharacterData(state, charId);
    if (data == null) return;

    var snapshot:Null<CharacterData> = parseCharacterData(json, charId);
    if (snapshot == null) return;

    var oldMetadata:String = metadataKey(data);
    var oldAtlasSettings:String = atlasSettingsKey(data.atlasSettings);
    var oldCameraOffsets:String = Std.string(data.cameraOffsets);
    var oldVariation:String = haxe.Json.stringify(data.variation);
    var oldAnimations:Map<String, AnimationData> = [for (anim in data.animations ?? []) anim.name => anim];

    // Placed characters keep a reference to the data, so change it in place.
    copyCharacterData(snapshot, data);
    if (haxe.Json.stringify(data.variation) != oldVariation) CharacterRegistry.instance.rebuildCharacterVariations();

    // Only rebuild the animations which changed.
    for (name => oldAnim in oldAnimations)
    {
      if (!(data.animations ?? []).exists(anim -> anim.name == name)) rebuildCharacterAnimation(state, charId, oldAnim, name, true);
    }
    for (anim in data.animations ?? [])
    {
      var oldAnim:Null<AnimationData> = oldAnimations.get(anim.name);
      var offsets:Array<Float> = anim.offsets ?? [0, 0];
      if (oldAnim == null || animationKey(oldAnim) != animationKey(anim)) rebuildCharacterAnimation(state, charId, anim);
      else if (Std.string(oldAnim.offsets ?? [0, 0]) != Std.string(offsets)) applyAnimationOffsets(state, charId, anim.name, offsets);
    }

    if (atlasSettingsKey(data.atlasSettings) != oldAtlasSettings) applyCharacterAtlasSettings(state, charId);
    if (Std.string(data.cameraOffsets) != oldCameraOffsets)
    {
      var stageObject:Null<AssetEditorObject> = AssetEditorStageHandler.getLoadedStage(state);
      if (stageObject != null) AssetEditorStageHandler.applyStageCharacterData(state, stageObject);
    }
    if (metadataKey(data) != oldMetadata) applyCharacterMetadata(state, charId);
    else
      updateUnsavedState(state, charId);

    if (refreshToolbox)
    {
      var propertiesToolbox:Null<AssetEditorPropertiesToolbox> = cast state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES);
      propertiesToolbox?.showCharacterChanges(charId, animName);
    }
  }

  /**
   * Atlas settings which affect how a character is built, for comparing whether they changed.
   */
  static function atlasSettingsKey(settings:Null<funkin.data.stage.StageData.TextureAtlasData>):String
  {
    if (settings == null) return 'null';
    var values:Array<Dynamic> = [
      settings.swfMode,
      settings.cacheOnLoad,
      settings.filterQuality,
      settings.uniqueInCache,
      settings.applyStageMatrix,
      settings.postStageMatrixApply,
      settings.useRenderTexture
    ];
    return values.join('|');
  }

  static function copyCharacterData(source:CharacterData, target:CharacterData):Void
  {
    target.version = source.version;
    target.name = source.name;
    target.assetPath = source.assetPath;
    target.renderType = source.renderType;
    target.scale = source.scale;
    target.variation = source.variation;
    target.healthIcon = source.healthIcon;
    target.death = source.death;
    target.offsets = source.offsets;
    target.cameraOffsets = source.cameraOffsets;
    target.isPixel = source.isPixel;
    target.danceEvery = source.danceEvery;
    target.singTime = source.singTime;
    target.animations = source.animations;
    target.startingAnimation = source.startingAnimation;
    target.flipX = source.flipX;
    target.atlasSettings = source.atlasSettings;
    target.discordRPCImage = source.discordRPCImage;
  }

  /**
   * The metadata `applyCharacterMetadata()` puts on characters.
   */
  static function metadataKey(data:CharacterData):String
  {
    var values:Array<Dynamic> = [
      data.name,
      data.scale,
      data.flipX,
      data.isPixel,
      data.offsets,
      data.danceEvery
    ];
    return Std.string(values);
  }

  /**
   * Everything about an animation which needs it rebuilt when it changes.
   */
  static function animationKey(anim:AnimationData):String
  {
    var values:Array<Dynamic> = [
      anim.prefix,
      anim.assetPath,
      anim.looped,
      anim.flipX,
      anim.flipY,
      anim.frameRate,
      anim.frameIndices,
      anim.animType,
      anim.renderType,
      haxe.Json.stringify(anim.atlasSettings)
    ];
    return Std.string(values);
  }

  /**
   * Every character in the editor with the given ID, including the placement preview.
   */
  public static function getCharactersWithId(state:AssetEditorState, charId:String):Array<BaseCharacter>
  {
    var result:Array<BaseCharacter> = [];
    for (object in state.placedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character != null && object.alive && character.characterId == charId) result.push(character);
    }
    // Deleted characters are kept up to date too.
    for (object in state.removedObjects)
    {
      var character:Null<BaseCharacter> = object.character;
      if (character != null && character.characterId == charId) result.push(character);
    }
    var ghost:Null<BaseCharacter> = state.placementGhost;
    if (ghost != null && ghost.characterId == charId) result.push(ghost);
    var onion:Null<BaseCharacter> = state.onionSkinCharacter;
    if (onion != null && onion.characterId == charId) result.push(onion);
    return result;
  }

  /**
   * Apply a character's metadata to every character with that ID.
   */
  public static function applyCharacterMetadata(state:AssetEditorState, charId:String):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null) return;

    // The name may have changed too.
    state.characterUnsaved.set(charId, computeUnsavedChanges(state, charId));
    onCharacterDataChanged(state, charId);

    for (character in getCharactersWithId(state, charId))
    {
      @:privateAccess
      character.characterName = data.name;
      var flipX:Bool = data.flipX ?? CharacterData.DEFAULT_FLIPX;
      character.flipX = character.characterType == BF ? !flipX : flipX;
      character.antialiasing = !(data.isPixel ?? CharacterData.DEFAULT_ISPIXEL);
      character.globalOffsets = data.offsets ?? CharacterData.DEFAULT_OFFSETS.copy();
      character.danceEvery = data.danceEvery ?? CharacterData.DEFAULT_DANCEEVERY;
      var scale:Float = (data.scale ?? CharacterData.DEFAULT_SCALE) * (state.stageCharacterScales.get(character) ?? 1.0);
      if (character.scale.x != scale) setScaleKeepingCenter(character, scale);
    }
  }

  /**
   * Apply a character's texture atlas settings to every character with that ID.
   */
  static function applyCharacterAtlasSettings(state:AssetEditorState, charId:String):Void
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null || !isAtlasRenderType(data.renderType)) return;

    var settings:Null<funkin.data.stage.StageData.TextureAtlasData> = data.atlasSettings;
    for (character in getCharactersWithId(state, charId))
    {
      var stageMatrix:Bool = settings?.applyStageMatrix ?? false;
      if (character.applyStageMatrix != stageMatrix) character.applyStageMatrix = stageMatrix;
      character.postStageMatrixApply = settings?.postStageMatrixApply ?? false;
      character.useRenderTexture = settings?.useRenderTexture ?? false;
    }
  }

  static function setScaleKeepingCenter(character:BaseCharacter, scale:Float):Void
  {
    var centerX:Float = character.x + character.width / 2;
    var centerY:Float = character.y + character.height / 2;
    character.setScale(scale);
    character.x = centerX - character.width / 2;
    character.y = centerY - character.height / 2;
  }

  /**
   * Rebuild an animation on every character with that ID.
   * @param oldName The animation's previous name, if it was renamed or removed.
   * @param removed Whether the animation was removed from the data.
   */
  public static function rebuildCharacterAnimation(state:AssetEditorState, charId:String, anim:AnimationData, ?oldName:String, removed:Bool = false):Void
  {
    var previousName:String = oldName ?? anim.name;

    for (character in getCharactersWithId(state, charId))
    {
      var wasPlaying:Bool = character.getCurrentAnimation() == previousName;

      removeAnimation(character, previousName);
      if (removed) continue;

      var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
      if (data != null) addAnimation(character, data, anim);

      if (wasPlaying) playCharacterAnimation(character, anim.name);
    }

    updateUnsavedState(state, charId);
  }

  /**
   * Change the offsets of an animation on every character with that ID.
   */
  public static function applyAnimationOffsets(state:AssetEditorState, charId:String, name:String, offsets:Array<Float>):Void
  {
    for (character in getCharactersWithId(state, charId))
    {
      character.setAnimationOffsets(name, offsets[0], offsets[1]);
      @:privateAccess
      if (character.getCurrentAnimation() == name) character.applyAnimationOffsets(name);
    }

    updateUnsavedState(state, charId);
  }

  /**
   * Add an animation to a character.
   */
  static function addAnimation(character:BaseCharacter, data:CharacterData, anim:AnimationData):Void
  {
    var atlas:Bool = isAtlasAnimation(data, anim);
    if (countAnimationFrames(character, anim.prefix, anim.animType ?? CharacterData.DEFAULT_ANIMTYPE, atlas) > 0)
    {
      if (atlas) FlxAnimationUtil.addTextureAtlasAnimation(character, anim);
      else
        FlxAnimationUtil.addAtlasAnimation(character, anim);
    }

    var offsets:Array<Float> = anim.offsets ?? [0, 0];
    character.setAnimationOffsets(anim.name, offsets[0], offsets[1]);
  }

  static function removeAnimation(character:BaseCharacter, name:String):Void
  {
    if (character.animation.getByName(name) != null)
    {
      if (character.getCurrentAnimation() == name)
      {
        character.animation.stop();
        character.animation.curAnim = null;
      }
      character.animation.remove(name);
    }
    character.animationOffsets.remove(name);
  }

  /**
   * How opaque the onion skin is.
   */
  static final ONION_SKIN_ALPHA:Float = 0.6;

  /**
   * The animations the onion skin shows when none was picked, in order of preference.
   */
  static final DEFAULT_ONION_SKIN_ANIMATIONS:Array<String> = ['idle', 'danceLeft', 'danceRight'];

  /**
   * Show the onion skin behind the selected character.
   */
  public static function updateOnionSkin(state:AssetEditorState):Void
  {
    var primary:Null<BaseCharacter> = state.getSelectedCharacter();
    if (!state.onionSkinEnabled || primary == null)
    {
      destroyOnionSkin(state);
      return;
    }
    var parentStage:Null<Stage> = state.getSelectedObject()?.parentStage;

    var onion:Null<BaseCharacter> = state.onionSkinCharacter;
    if (onion == null || onion.characterId != primary.characterId || state.onionSkinStage != parentStage)
    {
      destroyOnionSkin(state);

      onion = instantiateCharacter(state, primary.characterId);
      if (onion == null) return;

      onion.alpha = ONION_SKIN_ALPHA;
      onion.useRenderTexture = true;
      onion.cameras = [state.camGame];
      state.onionSkinCharacter = onion;
      state.onionSkinStage = parentStage;

      if (parentStage != null)
      {
        onion.zIndex = primary.zIndex - 1;
        parentStage.add(onion);
        parentStage.refresh();
      }
      else
      {
        var index:Int = state.members.indexOf(state.objectLayer);
        if (index >= 0) state.insert(index, onion);
        else
          state.add(onion);
      }

      resetOnionSkin(state);
    }
    else if (onion.getCurrentAnimation() != getOnionSkinAnimation(state, onion))
    {
      resetOnionSkin(state);
    }

    onion.flipX = primary.flipX;
    onion.scale.copyFrom(primary.scale);
    onion.origin.copyFrom(primary.origin);
    onion.antialiasing = primary.antialiasing;
    onion.globalOffsets = primary.globalOffsets;
    onion.scrollFactor.copyFrom(primary.scrollFactor);
    onion.x = primary.x;
    onion.y = primary.y;

    if (parentStage != null && onion.zIndex != primary.zIndex - 1)
    {
      onion.zIndex = primary.zIndex - 1;
      parentStage.refresh();
    }
  }

  /**
   * The animation the onion skin shows for a character.
   */
  public static function getOnionSkinAnimation(state:AssetEditorState, character:BaseCharacter):Null<String>
  {
    var picked:Null<String> = state.onionSkinAnimations.get(character.characterId);
    if (picked != null && character.hasAnimation(picked)) return picked;

    for (name in DEFAULT_ONION_SKIN_ANIMATIONS)
    {
      if (character.hasAnimation(name)) return name;
    }
    return null;
  }

  public static function setOnionSkinAnimation(state:AssetEditorState, charId:String, animName:String):Void
  {
    state.onionSkinAnimations.set(charId, animName);
    resetOnionSkin(state);
  }

  /**
   * Restart the onion skin's animation.
   */
  public static function resetOnionSkin(state:AssetEditorState):Void
  {
    var onion:Null<BaseCharacter> = state.onionSkinCharacter;
    if (onion == null) return;

    var name:Null<String> = getOnionSkinAnimation(state, onion);
    if (name != null) playCharacterAnimation(onion, name);
  }

  public static function destroyOnionSkin(state:AssetEditorState):Void
  {
    var onion:Null<BaseCharacter> = state.onionSkinCharacter;
    if (onion == null) return;

    var parentStage:Null<Stage> = state.onionSkinStage;
    if (parentStage != null) parentStage.remove(onion, true);
    else
      state.remove(onion, true);
    onion.destroy();
    state.onionSkinCharacter = null;
    state.onionSkinStage = null;
  }

  /**
   * Keep the previewed animation looping on the selected character.
   */
  public static function updateAnimationPreview(state:AssetEditorState):Void
  {
    var name:Null<String> = state.previewAnimationName;
    var charId:Null<String> = state.previewCharacterId;
    if (name == null || charId == null) return;

    var character:Null<BaseCharacter> = state.getSelectedCharacter();
    if (character == null || character.characterId != charId) return;
    if (character.getCurrentAnimation() != name || character.isAnimationFinished()) playCharacterAnimation(character, name);
  }

  /**
   * Play an animation on a character from the start.
   */
  public static function playCharacterAnimation(character:BaseCharacter, name:String):Void
  {
    if (character.animation.getByName(name) == null) return;

    character.canPlayOtherAnims = true;
    character.animation.play(name, true, false, 0);
    @:privateAccess character.applyAnimationOffsets(name);
  }

  /**
   * Stop a character's scripts from hearing about its animations.
   */
  static function muteAnimationScripts(character:BaseCharacter):BaseCharacter
  {
    character.animation.onFrameChange.removeAll();
    character.animation.onFinish.removeAll();
    character.animation.onFinish.add(_ -> character.canPlayOtherAnims = true);
    return character;
  }

  /**
   * Count the frames an animation would use.
   * @param prefix The frame prefix. For texture atlases, the frame label or symbol name.
   * @param animType For texture atlases, `framelabel` or `symbol`.
   * @param atlas Whether the animation uses a texture atlas.
   */
  public static function countAnimationFrames(character:BaseCharacter, prefix:Null<String>, animType:String, atlas:Bool):Int
  {
    if (prefix == null || prefix.length == 0) return 0;

    if (atlas)
    {
      if (!character.isAnimate) return 0;

      // Characters with several texture atlases keep the extra ones in the library's added collections.
      if (animType == 'symbol')
      {
        if (!existsSymbolInAnyAtlas(character, prefix)) return 0;
        return character.library.getSymbol(prefix)?.timeline?.frameCount ?? 0;
      }

      var labelFrames:Int = character.anim.findFrameLabelIndices(prefix).length;
      if (labelFrames > 0) return labelFrames;
      for (timeline in character.anim.getCollectionTimelines())
      {
        labelFrames = character.anim.findFrameLabelIndices(prefix, timeline).length;
        if (labelFrames > 0) return labelFrames;
      }
      return 0;
    }

    if (character.frames == null) return 0;

    var count:Int = 0;
    for (frame in character.frames.frames)
    {
      if (frame?.name != null && frame.name.startsWith(prefix)) count++;
    }
    return count;
  }

  /**
   * Find the first frame index which doesn't exist.
   * @return The first missing index, or `null` if they all exist.
   */
  public static function findMissingFrameIndex(character:BaseCharacter, prefix:Null<String>, animType:String, atlas:Bool, indices:Null<Array<Int>>):Null<Int>
  {
    if (indices == null || indices.length == 0) return null;
    if (prefix == null || prefix.length == 0) return indices[0];

    if (atlas)
    {
      var count:Int = countAnimationFrames(character, prefix, animType, true);
      for (index in indices) if (index >= count) return index;
      return null;
    }

    var available:Map<Int, Bool> = [];
    if (character.frames != null)
    {
      for (frame in character.frames.frames)
      {
        if (frame?.name == null || !frame.name.startsWith(prefix)) continue;
        var frameNumber:Null<Int> = Std.parseInt(frame.name.substring(prefix.length));
        if (frameNumber != null) available.set(frameNumber, true);
      }
    }
    for (index in indices) if (!available.exists(index)) return index;
    return null;
  }

  static function existsSymbolInAnyAtlas(character:BaseCharacter, symbol:String):Bool
  {
    if (character.library.existsSymbol(symbol)) return true;
    @:privateAccess
    for (collection in character.library.addedCollections)
    {
      if (collection != null && collection.existsSymbol(symbol)) return true;
    }
    return false;
  }

  /**
   * List the frame prefixes in one of a character's textures.
   * @param texture The texture to list, from `getCharacterTextures()`.
   */
  public static function listTexturePrefixes(state:AssetEditorState, character:BaseCharacter, texture:AssetEditorTextureInfo):Array<AssetEditorFramePrefix>
  {
    var created:Null<AssetEditorCharacterTexture> = getCreatedTexture(state, character.characterId, texture.assetPath);
    if (created != null) return created.listPrefixes();

    if (texture.atlas)
    {
      if (!character.isAnimate) return [];
      // The main atlas is the library itself.
      if (texture.assetPath == null) return listFramePrefixes(character.library);

      @:privateAccess
      for (collection in character.library.addedCollections)
      {
        if (collection != null && collection.path != null && matchesAssetPath(collection.path, texture.assetPath)) return listFramePrefixes(collection);
      }
      return [];
    }

    if (character.frames == null) return [];
    // Frames which aren't from another spritesheet are from the main one.
    var sheets:Array<AssetEditorTextureInfo> = getCharacterTextures(state, character.characterId);
    var otherSheets:Array<String> = [for (other in sheets) if (
      !other.atlas
      && other.assetPath != null
      && other.assetPath != texture.assetPath
    ) other.assetPath];
    var frames:Array<FlxFrame> = [];
    for (frame in character.frames.frames)
    {
      var key:Null<String> = frame?.parent?.key;
      if (frame == null || key == null) continue;
      var fromTexture:Bool = texture.assetPath != null ? matchesAssetPath(key, texture.assetPath) : !otherSheets.exists(path -> matchesAssetPath(key, path));
      if (fromTexture) frames.push(frame);
    }
    return listSpritesheetPrefixes(frames);
  }

  /**
   * Whether a loaded texture's path is the asset path of a character's texture.
   */
  static function matchesAssetPath(loadedPath:String, assetPath:String):Bool
  {
    var loaded:String = Path.withoutExtension(loadedPath.replace('\\', '/'));
    var target:String = Paths.stripLibrary(assetPath).replace('\\', '/');
    return loaded == target || loaded.endsWith('/$target');
  }

  /**
   * List the frame prefixes in a texture. For texture atlases, the frame labels and symbols.
   */
  public static function listFramePrefixes(frames:Null<FlxFramesCollection>):Array<AssetEditorFramePrefix>
  {
    var result:Array<AssetEditorFramePrefix> = [];
    if (frames == null) return result;

    if (Std.isOfType(frames, FlxAnimateFrames))
    {
      var atlas:FlxAnimateFrames = cast frames;

      var seenLabels:Array<String> = [];
      for (layer in atlas.timeline.layers)
      {
        if (layer.frames == null) continue;
        for (frame in layer.frames)
        {
          var label:String = frame.name.rtrim();
          if (label.length == 0 || seenLabels.contains(label)) continue;
          seenLabels.push(label);
          result.push({
            name: label,
            animType: 'framelabel'
          });
        }
      }

      @:privateAccess
      for (symbol in atlas.dictionary.keys())
      {
        result.push({
          name: symbol,
          animType: 'symbol'
        });
      }
      return result;
    }

    return listSpritesheetPrefixes(frames.frames);
  }

  /**
   * List the prefixes of spritesheet frames.
   */
  static function listSpritesheetPrefixes(frames:Array<FlxFrame>):Array<AssetEditorFramePrefix>
  {
    var result:Array<AssetEditorFramePrefix> = [];
    var seen:Map<String, Bool> = [];
    for (frame in frames)
    {
      if (frame?.name == null) continue;
      var prefix:String = FRAME_NUMBER_SUFFIX.replace(frame.name, '');
      if (seen.exists(prefix)) continue;
      seen.set(prefix, true);
      result.push({
        name: prefix,
        animType: ''
      });
    }
    result.sort((a, b) -> Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase()));
    return result;
  }

  /**
   * Words in animation names which don't help find the prefix.
   */
  static final GENERIC_ANIMATION_WORDS:Array<String> = ['sing'];

  /**
   * Guess the frame prefix of an animation from its name.
   * @return The best match and the texture it's in, or `null` if nothing matches.
   */
  public static function detectAnimationPrefix(state:AssetEditorState, character:BaseCharacter, animName:String):Null<
    {name:String, animType:String, texture:AssetEditorTextureInfo}>
  {
    for (texture in getCharacterTextures(state, character.characterId))
    {
      var match:Null<AssetEditorFramePrefix> = detectPrefixInList(listTexturePrefixes(state, character, texture), animName);
      if (match != null) return {
        name: match.name,
        animType: match.animType,
        texture: texture
      };
    }
    return null;
  }

  /**
   * Find the prefix which best matches an animation name.
   * @return The best match, or `null` if nothing matches.
   */
  public static function detectPrefixInList(prefixes:Array<AssetEditorFramePrefix>,
    animName:String):Null<AssetEditorFramePrefix>
  {
    var nameWords:Array<String> = splitWords(animName);
    var required:Array<String> = nameWords.filter(word -> !GENERIC_ANIMATION_WORDS.contains(word));
    if (required.length == 0) required = nameWords;
    if (required.length == 0) return null;

    var best:Null<AssetEditorFramePrefix> = null;
    var bestExtraWords:Int = 0;

    for (entry in prefixes)
    {
      var prefixWords:Array<String> = splitWords(entry.name);
      if (!required.foreach(word -> prefixWords.contains(word))) continue;

      var extraWords:Int = prefixWords.filter(word -> !nameWords.contains(word)).length;
      // Frame labels are preferred over symbols on ties.
      if (best == null || extraWords < bestExtraWords || (extraWords == bestExtraWords && best.animType == 'symbol' && entry.animType != 'symbol'))
      {
        best = entry;
        bestExtraWords = extraWords;
      }
    }

    return best;
  }

  /**
   * The animations New Character looks for in a texture.
   */
  public static final STANDARD_ANIMATIONS:Array<String> = [
    'idle',
    'danceLeft',
    'danceRight',
    'singLEFT',
    'singDOWN',
    'singUP',
    'singRIGHT',
    'singLEFTmiss',
    'singDOWNmiss',
    'singUPmiss',
    'singRIGHTmiss',
    'hey'
  ];

  /**
   * Find which of the standard animations a set of textures has.
   * @return Each animation found, with the index of the texture it's in.
   */
  public static function detectStandardAnimations(textures:Array<AssetEditorCharacterTexture>):Array<
    {name:String, prefix:String, animType:String, texture:Int}>
  {
    var result:Array<
      {name:String, prefix:String, animType:String, texture:Int}> = [];
    for (name in STANDARD_ANIMATIONS)
    {
      for (i in 0...textures.length)
      {
        var match:Null<AssetEditorFramePrefix> = detectPrefixInList(textures[i].listPrefixes(), name);
        if (match == null) continue;
        result.push({
          name: name,
          prefix: match.name,
          animType: match.animType,
          texture: i
        });
        break;
      }
    }
    return result;
  }

  // ==============================
  // TEXTURES
  // ==============================

  /**
   * Whether a character's main texture is a texture atlas.
   */
  public static function isAtlasRenderType(renderType:Null<CharacterRenderType>):Bool
  {
    return renderType == CharacterRenderType.AnimateAtlas || renderType == CharacterRenderType.MultiAnimateAtlas;
  }

  /**
   * Whether an animation uses a texture atlas.
   */
  public static function isAtlasAnimation(data:CharacterData, anim:AnimationData):Bool
  {
    return switch (data.renderType)
    {
      case CharacterRenderType.MultiAnimateAtlas:
        anim.renderType != 'sparrow';
      case CharacterRenderType.MultiSparrow:
        anim.renderType == 'animateatlas';
      case CharacterRenderType.AnimateAtlas:
        true;
      default:
        false;
    };
  }

  /**
   * Every texture a character uses, main texture first.
   */
  public static function getCharacterTextures(state:AssetEditorState, charId:String):Array<AssetEditorTextureInfo>
  {
    var data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(charId);
    if (data == null) return [];

    var result:Array<AssetEditorTextureInfo> = [{
      label: 'Main (${textureName(data.assetPath ?? '')})',
      assetPath: null,
      atlas: isAtlasRenderType(data.renderType)
    }];

    var extraTextures:Null<Array<AssetEditorCharacterTexture>> = state.createdCharacterExtraTextures.get(charId);
    if (extraTextures != null)
    {
      for (extra in extraTextures)
      {
        result.push({
          label: textureName(extra.path),
          assetPath: extra.path,
          atlas: extra.type == ANIMATE_ATLAS
        });
      }
      return result;
    }

    var seen:Array<String> = [];
    for (anim in data.animations ?? [])
    {
      var assetPath:Null<String> = anim.assetPath;
      if (assetPath == null || assetPath.length == 0 || seen.contains(assetPath)) continue;
      seen.push(assetPath);
      result.push({
        label: textureName(assetPath),
        assetPath: assetPath,
        atlas: isAtlasAnimation(data, anim)
      });
    }
    return result;
  }

  public static function getAnimationTexture(state:AssetEditorState, charId:String, anim:AnimationData):Null<AssetEditorTextureInfo>
  {
    var textures:Array<AssetEditorTextureInfo> = getCharacterTextures(state, charId);
    var assetPath:Null<String> = (anim.assetPath ?? '').length > 0 ? anim.assetPath : null;
    for (texture in textures)
    {
      if (texture.assetPath == assetPath) return texture;
    }
    return textures[0];
  }

  /**
   * Make an animation use a texture.
   */
  public static function assignAnimationTexture(data:CharacterData, anim:AnimationData, texture:AssetEditorTextureInfo):Void
  {
    anim.assetPath = texture.assetPath;
    switch (data.renderType)
    {
      case CharacterRenderType.MultiAnimateAtlas:
        anim.renderType = texture.atlas ? '' : 'sparrow';
      case CharacterRenderType.MultiSparrow:
        anim.renderType = texture.atlas ? 'animateatlas' : '';
      default:
    }
  }

  /**
   * The texture made with New Character at an asset path, or its main texture for `null`.
   */
  static function getCreatedTexture(state:AssetEditorState, charId:String, assetPath:Null<String>):Null<AssetEditorCharacterTexture>
  {
    if (assetPath == null) return state.createdCharacterTextures.get(charId);
    for (extra in state.createdCharacterExtraTextures.get(charId) ?? [])
    {
      if (extra.path == assetPath) return extra;
    }
    return null;
  }

  /**
   * A texture's file or folder name.
   */
  public static function textureName(path:String):String
  {
    return Path.withoutDirectory(Path.removeTrailingSlashes(path));
  }

  static function splitWords(name:String):Array<String>
  {
    var spaced:String = ~/([a-z0-9])([A-Z])/g.replace(name, "$1 $2");
    spaced = ~/([A-Z]{2,})([a-z])/g.replace(spaced, "$1 $2");
    spaced = ~/([a-zA-Z])([0-9])/g.replace(spaced, "$1 $2");
    return ~/[^a-z0-9]+/g.split(spaced.toLowerCase()).filter(word -> word.length > 0);
  }

  /**
   * Parse a list of frame indices, e.g. `0-3, 5, 7`.
   * @return The indices, or `null` if the text is invalid.
   */
  public static function parseFrameIndices(text:Null<String>):Null<Array<Int>>
  {
    var result:Array<Int> = [];
    if (text == null || text.trim().length == 0) return result;

    for (part in text.split(','))
    {
      var token:String = part.trim();
      if (token.length == 0) continue;

      var dash:Int = token.indexOf('-', 1); // Skip the first character, so a leading minus isn't read as a range.
      if (dash != -1)
      {
        var start:Null<Int> = Std.parseInt(token.substr(0, dash).trim());
        var end:Null<Int> = Std.parseInt(token.substr(dash + 1).trim());
        if (start == null || end == null || start < 0 || end < 0) return null;
        var step:Int = start <= end ? 1 : -1;
        var i:Int = start;
        while (true)
        {
          result.push(i);
          if (i == end) break;
          i += step;
        }
      }
      else
      {
        var value:Null<Int> = Std.parseInt(token);
        if (value == null || value < 0 || Std.string(value) != token) return null;
        result.push(value);
      }
    }

    return result;
  }

  /**
   * Format frame indices as text, collapsing runs into ranges.
   */
  public static function formatFrameIndices(indices:Null<Array<Int>>):String
  {
    if (indices == null || indices.length == 0) return '';

    var parts:Array<String> = [];
    var i:Int = 0;
    while (i < indices.length)
    {
      var start:Int = indices[i];
      var end:Int = start;
      while (i + 1 < indices.length && indices[i + 1] == end + 1)
      {
        end++;
        i++;
      }
      parts.push(end - start >= 2 ? '$start-$end' : (end == start ? '$start' : '$start, $end'));
      i++;
    }
    return parts.join(', ');
  }
}
#end
