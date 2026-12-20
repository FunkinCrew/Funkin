package funkin.play.character;

import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;
import animate.FlxAnimateFrames;
import funkin.graphics.FunkinSprite;
import funkin.modding.events.ScriptEvent;
import funkin.util.assets.FlxAnimationUtil;
import funkin.data.character.CharacterData.CharacterRenderType;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.ValidatedPaths as Paths;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Assets.AssetType;

/**
 * For some characters which use Sparrow atlases, the spritesheets need to be split
 * into multiple files. This character renderer concatenates these together into a single sprite.
 *
 * Examples in base game include BF Holding GF (most of the sprites are in one file
 * but the death animation is in a separate file).
 * Only example I can think of in mods is Tricky (which has a separate file for each animation).
 *
 * BaseCharacter has game logic, MultiSparrowCharacter has only rendering logic.
 * KEEP THEM SEPARATE!
 */
class MultiSparrowCharacter extends BaseCharacter
{
  var _usedAtlases:Array<FlxAtlasFrames> = [];
  var _mainAtlas:Null<FlxAtlasFrames> = null;

  /**
   * Retrieve a list of all the asset paths required to load the character.
   *
   * If you have a scripted class which initializes sprites, or plays sounds or something,
   * make sure you add them here so they get cached in the loading screen.
   *
   * @param type The type of asset to query
   * @param charId The character ID, used to look up the specific assets.
   * @return An array of asset paths, or empty if no assets of that type are required.
   */
  public static function queryAssets(type:AssetType, entryId:String, ?params:CharacterEntryParams):Array<AssetPath>
  {
    // trace('ASSETS: Querying assets for MultiSparrow character "${charId}"')
    // Specific implementations handle figuring out which assets to load.
    var results:Array<AssetPath> = BaseCharacter.queryBaseAssets(type, entryId, params);

    var _data:Null<CharacterData> = CharacterRegistry.instance.fetchCharacterData(entryId);
    if (_data == null) return results;

    switch (type)
    {
      case IMAGE:
        results.pushUnique(Paths.image(_data.assetPath));

        for (animation in _data.animations)
        {
          if (animation.assetPath == null) continue;
          results.pushUnique(Paths.image(animation.assetPath));
        }

      case XML:
        results.pushUnique(Paths.xml(_data.assetPath));

        for (animation in _data.animations)
        {
          if (animation.assetPath == null) continue;
          results.pushUnique(Paths.xml(animation.assetPath));
        }

      default:
        // Nothing
    }

    return results;
  }

  public function new(id:String)
  {
    super(id, {
      renderType: CharacterRenderType.MultiSparrow
    });
  }

  override function onCreate(event:ScriptEvent):Void
  {
    // Display a custom scope for debugging purposes.
    #if FEATURE_DEBUG_TRACY
    cpp.vm.tracy.TracyProfiler.zoneScoped('MultiSparrowCharacter.create(${this.characterId})');
    #end

    buildSprites();
    super.onCreate(event);
  }

  function buildSprites():Void
  {
    buildSpritesheet();
    buildAnimations();

    if (_data.isPixel)
    {
      this.isPixel = true;
      this.antialiasing = false;
    }
    else
    {
      this.isPixel = false;
      this.antialiasing = true;
    }
  }

  function buildSpritesheet():Void
  {
    log('Loading assets for Multi-Sparrow character "${characterId}"');

    var textureList:Array<FlxAtlasFrames> = [];
    var addedAssetPaths:Array<String> = [];

    var assetPath:String = funkin.assets.Paths.formatRelative(_data.assetPath, 'gameplay/characters/$characterId', Constants.EXT_IMAGE);
    var mainTexture:FlxAtlasFrames = Paths.getSparrowAtlas(assetPath);
    if (mainTexture == null)
    {
      log('Multi-Sparrow atlas could not load PRIMARY texture: ${_data.assetPath}');
      FlxG.log.error('Multi-Sparrow atlas could not load PRIMARY texture: ${_data.assetPath}');
      return;
    }
    else
    {
      log('Creating multi-sparrow atlas: ${_data.assetPath}');
      mainTexture.parent.destroyOnNoUse = false;
      _mainAtlas = mainTexture;
    }

    var hasTextureAtlas:Bool = false;

    for (anim in _data.animations)
    {
      if (anim.renderType == "animateatlas")
      {
        hasTextureAtlas = true;
        break;
      }
    }

    if (hasTextureAtlas)
    {
      // Precache the main texture to prevent Mix and Matching causing the main texture to get unloaded. 
      funkin.assets.Assets.cacheFlxGraphic(funkin.assets.Paths.image(assetPath));
    }

    for (animation in _data.animations)
    {
      if (animation.assetPath == null) continue;
      if (addedAssetPaths.contains(animation.assetPath)) continue;

      switch (animation.renderType)
      {
        case "animateatlas":
          var atlasPath:String = funkin.assets.Paths.formatRelative(animation.assetPath, 'gameplay/characters/$characterId');
          var subAssetLibrary:String = Paths.getLibrary(atlasPath);
          var subAssetPath:String = Paths.stripLibrary(atlasPath);

          var subTexture:FlxAnimateFrames = Paths.getAnimateAtlas(subAssetPath, subAssetLibrary, cast animation.atlasSettings ?? _data.atlasSettings);

          log('Concatenating texture atlas: ${animation.assetPath}');
          subTexture.parent.destroyOnNoUse = false;

          textureList.push(subTexture);
        default:
          var sparrowPath:String = funkin.assets.Paths.formatRelative(animation.assetPath, 'gameplay/characters/$characterId', Constants.EXT_IMAGE);
          var subTexture:FlxAtlasFrames = Paths.getSparrowAtlas(sparrowPath);
          // If we don't do this, the unused textures will be removed as soon as they're loaded.

          if (subTexture == null)
          {
            log('Multi-Sparrow atlas could not load subtexture: ${animation.assetPath}');
            FlxG.log.error('Multi-Sparrow atlas could not load subtexture: ${animation.assetPath}');
            continue;
          }
          else
          {
            log('Concatenating multi-sparrow atlas: ${animation.assetPath}');
            subTexture.parent.destroyOnNoUse = false;

            // Only cache the texture if we don't have a texture atlas animation.
            // Caching sparrows breaks mix-and-match and I wanna fix it at some point...
            // TODO: Re-enable this line once a proper fix is found.
            // - Abnormal
            if (!hasTextureAtlas)
            {
              funkin.assets.Assets.cacheFlxGraphic(funkin.assets.Paths.image(animation.assetPath));
            }
          }

          textureList.push(subTexture);

          if (!_usedAtlases.contains(subTexture)) _usedAtlases.push(subTexture);
      }

      addedAssetPaths.push(animation.assetPath);
    }

    // Finally, add the main texture to the list
    // Prevents sub-textures from overriding the the frames of the main texture
    textureList.push(mainTexture);
    _usedAtlases.push(mainTexture);

    this.frames = FlxAnimateFrames.combineAtlas(textureList);
    this.setScale(_data.scale);
  }

  function buildAnimations():Void
  {
    log('[MULTISPARROWCHAR] Loading ${_data.animations.length} animations for ${characterId}');

    var combinedFrames = this.frames;
    if (combinedFrames == null) return;

    // We need to swap to the proper frame collection before adding the animations, I think?
    for (anim in _data.animations)
    {
      switch (anim.renderType)
      {
        case "animateatlas":
          FlxAnimationUtil.addTextureAtlasAnimation(this, anim);

        default:
          if (_mainAtlas == null) continue;

          var sourceFrames:FlxFramesCollection = _mainAtlas;

          if (anim.assetPath != null)
          {
            var sparrowPath:String = funkin.assets.Paths.formatRelative(anim.assetPath, 'gameplay/characters/$characterId', Constants.EXT_IMAGE);
            var loadedFrames = Paths.getSparrowAtlas(sparrowPath);

            if (loadedFrames == null)
            {
              FlxG.log.error('Could not load animation atlas: ${anim.assetPath}');
              continue;
            }

            sourceFrames = loadedFrames;
          }

          FlxAnimationUtil.addAtlasAnimationFromFrames(this, anim, sourceFrames, combinedFrames);
      }

      if (anim.offsets == null)
      {
        setAnimationOffsets(anim.name, 0, 0);
      }
      else
      {
        setAnimationOffsets(anim.name, anim.offsets[0], anim.offsets[1]);
      }
    }

    var animationNames:Array<String> = this.animation.getNameList();
    log('[MULTISPARROWCHAR] Successfully loaded ${animationNames.length} animations for ${characterId}');
  }

  static function log(message:String):Void
  {
    trace(' MULTIATLASCHAR '.bold().bg_blue() + ' $message');
  }

  override function destroy():Void
  {
    for (atlas in _usedAtlases)
    {
      if (atlas.parent == null) continue;
      atlas.parent.destroyOnNoUse = true;
    }

    _usedAtlases.clear();
    _mainAtlas = null;

    super.destroy();
  }

  public override function toString():String
  {
    return 'MultiSparrowCharacter($characterName ($characterId), pos=[$x, $y])';
  }
}
