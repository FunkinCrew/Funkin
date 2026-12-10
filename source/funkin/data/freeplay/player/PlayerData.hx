package funkin.data.freeplay.player;

import funkin.data.animation.AnimationData;
import funkin.util.tools.ISerializable;
import funkin.ui.charSelect.characters.CharSelectCharacter;

/**
 * The data for a playable character.
 * Includes the information needed to display it in the UI and load its songs.
 */
@:nullSafety
class PlayerData implements ISerializable
{
  /**
   * The semantic version number of the player data JSON format.
   * Supports fancy comparisons like NPM does it's neat.
   */
  @:default(funkin.data.freeplay.player.PlayerRegistry.PLAYER_DATA_VERSION)
  public var version:String;

  /**
   * A readable name for this playable character.
   */
  public var name:String = 'Unknown';

  /**
   * The character IDs this character is associated with.
   * Only songs that use these characters will show up in Freeplay.
   */
  @:default([])
  public var ownedChars:Array<String> = [];

  /**
   * Whether to show songs with character IDs that aren't associated with any specific character.
   */
  @:optional @:default(false)
  public var showUnownedChars:Bool = false;

  /**
   * The default sticker pack to use for songs featuring this playable character.
   * Can be overridden by specific songs.
   * @default `default`
   */
  @:optional @:default(funkin.util.Constants.DEFAULT_STICKER_PACK)
  public var stickerPack:String = Constants.DEFAULT_STICKER_PACK;

  /**
   * Which freeplay style to use for this character.
   */
  @:optional @:default('bf')
  public var freeplayStyle:String = Constants.DEFAULT_FREEPLAY_STYLE;

  /**
   * Data for displaying this character in the Freeplay menu.
   * If null, display no DJ.
   */
  @:optional
  public var freeplayDJ:Null<PlayerFreeplayDJData> = null;

  /**
   * Data for displaying this character in the Character Select menu.
   * If null, exclude from Character Select.
   */
  @:optional
  public var charSelect:Null<PlayerCharSelectData> = null;

  /**
   * Data for displaying this character in the results screen.
   */
  @:optional
  public var results:Null<PlayerResultsData> = null;

  /**
   * Whether this character is unlocked by default.
   * Extend PlayableCharacter in a script to add custom logic.
   */
  @:optional @:default(true)
  public var unlocked:Bool = true;

  public function new()
  {
    this.version = PlayerRegistry.PLAYER_DATA_VERSION;
  }

  /**
   * Convert this StageData into a JSON string.
   *
   * @param pretty Whether to use pretty formatting on the output.
   * @return This object, converted into a JSON string.
   */
  public function serialize(pretty:Bool = true,
    ?params:json2object.JsonWriterParams):String
  {
    // Update generatedBy and version before writing.
    updateVersionToLatest();

    var writer = new json2object.JsonWriter<PlayerData>(params ?? {
      ignoreNullOptionals: true,
      ignoreDefaults: true
    });
    return writer.write(this, pretty ? ' ' : null);
  }

  public function updateVersionToLatest():Void
  {
    this.version = PlayerRegistry.PLAYER_DATA_VERSION;
  }
}

class PlayerFreeplayDJData
{
  var assetPath:String;
  var animations:Array<AnimationData>;
  @:optional @:default(false)
  var applyStageMatrix:Bool;
  @:optional @:default('BOYFRIEND')
  var text1:String;
  @:optional @:default('HOT BLOODED IN MORE WAYS THAN ONE')
  var text2:String;
  @:optional @:default('PROTECT YO NUTS')
  var text3:String;
  @:jignored
  var animationOffsets:Map<String, Array<Float>>;
  @:optional
  var charSelect:Null<PlayerFreeplayDJCharSelectData>;
  @:optional
  var fistPump:Null<PlayerFreeplayDJFistPumpData>;

  @:optional
  public var atlasSettings:funkin.data.stage.StageData.TextureAtlasData;
  @:optional @:default('animateatlas')
  public var renderType:Null<String>;
  @:optional @:default('')
  public var scriptClass:Null<String>;
  @:optional @:default(false)
  public var useAnimatePosition:Bool;

  @:optional @:default([0, 0])
  var offsets:Array<Float>;
  @:jignored
  var _initializedAnimations:Bool = false;

  public function new()
  {
  }

  public function getAtlasPath():String
  {
    return assetPath;
  }

  public function useApplyStageMatrix():Bool
  {
    return applyStageMatrix;
  }

  public inline function getAssetPath():String return assetPath;

  public inline function getAnimationsList():Array<AnimationData> return animations;

  public function getGlobalOffsets():Array<Float>
  {
    return offsets;
  }

  /**
   * Normally, we'd let `FunkinSprite` handle the settings validation, but
   * Freeplay DJs have a special case where the turntable lights use a movieclip
   * that remains static without SWF mode enabled!
   * So we have to manually validate the settings to have SWF mode enabled by default.
   *
   * @return The configuration for the texture atlas.
   */
  public function getAtlasSettings():funkin.graphics.FunkinSprite.AtlasSpriteSettings
  {
    return {
      swfMode: atlasSettings?.swfMode ?? true,
      cacheOnLoad: atlasSettings?.cacheOnLoad ?? false,
      filterQuality: cast atlasSettings?.filterQuality ?? animate.FlxAnimateFrames.FilterQuality.MEDIUM,
      applyStageMatrix: atlasSettings?.applyStageMatrix ?? false,
      postStageMatrixApply: atlasSettings?.postStageMatrixApply ?? false,
      useRenderTexture: atlasSettings?.useRenderTexture ?? false
    }
  }

  public function getFreeplayDJText(index:Int):String
  {
    switch (index)
    {
      case 1:
        return text1;
      case 2:
        return text2;
      case 3:
        return text3;
      default:
        return '';
    }
  }

  @:deprecated('Use getAnimationOffsets() instead')
  public function getAnimationOffsetsByPrefix(prefix:String):Array<Float>
  {
    return getAnimationOffsets(prefix);
  }

  @:deprecated('You really should NOT use animation prefixes for Freeplay DJs anymore.')
  public function getAnimationPrefix(name:String):Null<String>
  {
    if (!_initializedAnimations) _initializeMap();

    for (animation in animations)
    {
      if (animation.prefix == name) return animation.prefix;
    }

    return null;
  }

  public function getAnimationOffsets(name:String):Array<Float>
  {
    if (!_initializedAnimations) _initializeMap();

    return animationOffsets.get(name) ?? [0, 0];
  }

  public function getFistPumpIntroStartFrame():Int
  {
    return fistPump?.introStartFrame ?? 0;
  }

  public function getFistPumpIntroEndFrame():Int
  {
    return fistPump?.introEndFrame ?? 0;
  }

  public function getFistPumpLoopStartFrame():Int
  {
    return fistPump?.loopStartFrame ?? 0;
  }

  public function getFistPumpLoopEndFrame():Int
  {
    return fistPump?.loopEndFrame ?? 0;
  }

  public function getFistPumpIntroBadStartFrame():Int
  {
    return fistPump?.introBadStartFrame ?? 0;
  }

  public function getFistPumpIntroBadEndFrame():Int
  {
    return fistPump?.introBadEndFrame ?? 0;
  }

  public function getFistPumpLoopBadStartFrame():Int
  {
    return fistPump?.loopBadStartFrame ?? 0;
  }

  public function getFistPumpLoopBadEndFrame():Int
  {
    return fistPump?.loopBadEndFrame ?? 0;
  }

  public function getCharSelectTransitionDelay():Float
  {
    return charSelect?.transitionDelay ?? 0.25;
  }

  function _initializeMap():Void
  {
    if (animationOffsets == null)
    {
      animationOffsets = new Map<String, Array<Float>>();

      animationOffsets.clear();

      for (animation in animations)
      {
        animationOffsets.set(animation.name, animation.offsets);
      }
    }

    _initializedAnimations = true;
  }
}

class PlayerCharSelectData
{
  /**
   * The asset path to use for this character.
   * This should point to a valid asset path.
   * @default `ui/character-select/characters/$charId`,
   */
  @:optional @:default('')
  public var assetPath:String;

  /**
   * Optional data about the character.
   */
  @:optional
  public var characterData:PlayerCharSelectCharacterData;

  /**
   * A zero-indexed number for the character's preferred position in the grid.
   * 0 = top left, 4 = center, 8 = bottom right
   * In the event of a conflict, the first character alphabetically gets it,
   * and others get shifted over.
   */
  @:optional
  public var position:Null<Int>;

  /**
   * Optional data about the accompanying GF character.
   */
  @:optional
  public var gf:PlayerCharSelectGFData;

  /**
   * Optional offsets for the pixel icon.
   */
  @:optional @:default([0, 0])
  public var pixelIconOffsets:Array<Float>;

  /**
   * The default animations for the GF character.
   */
  @:jignored
  static var DEFAULT_ANIMATIONS_GF:Array<AnimationData> = [
    {
      name: 'idle',
      prefix: 'idle'
    },
    {
      name: 'select',
      prefix: 'confirm',
      looped: true
    },
    {
      name: 'deselect',
      prefix: 'deselect'
    }
  ];

  /**
   * The default animations for the player character.
   */
  @:jignored
  static var DEFAULT_ANIMATIONS_PLAYER:Array<AnimationData> = [
    {
      name: 'idle',
      prefix: 'idle'
    },
    {
      name: 'unlock',
      prefix: 'unlock'
    },
    {
      name: 'select',
      prefix: 'select'
    },
    {
      name: 'deselect',
      prefix: 'deselect'
    },
    {
      name: 'deselect-hold',
      prefix: 'deselect loop start'
    },
    {
      name: 'slideOut',
      prefix: 'slideout'
    },
    {
      name: 'slideIn',
      prefix: 'slidein'
    },
    {
      name: 'slideInPoint',
      prefix: 'slidein idle point'
    }
  ];

  /**
   * The default animations for the locked character.
   */
  @:jignored
  static var DEFAULT_ANIMATIONS_LOCKED:Array<AnimationData> = [
    {
      name: 'idle',
      prefix: 'idle',
      looped: true
    },
    {
      name: 'unlock',
      prefix: 'unlock'
    },
    {
      name: 'locked',
      prefix: 'cannot select'
    },
    {
      name: 'slideOut',
      prefix: 'slideout'
    },
    {
      name: 'slideIn',
      prefix: 'slidein'
    }
  ];

  /**
   * Return the array of default animations for the player character.
   * Used for backwards compatibility with older versions.
   *
   * @param characterType The type of character.
   * @return The array of default animations.
   */
  public static function getDefaultAnimations(characterType:CharacterSelectType):Array<AnimationData>
  {
    switch (characterType)
    {
      case PLAYER:
        return DEFAULT_ANIMATIONS_PLAYER;
      case GF:
        return DEFAULT_ANIMATIONS_GF;
      case LOCKED_PLAYER:
        return DEFAULT_ANIMATIONS_LOCKED;
    }
  }

  public function getAssetType():String
  {
    return characterData?.renderType ?? 'animateatlas';
  }

  public function getAnimateAtlasAssetPath(charId:String):String
  {
    var wantedAssetPath = characterData?.assetPath ?? assetPath ?? '';
    if (wantedAssetPath.isBlank())
    {
      return 'ui/character-select/characters/${charId}';
    }

    return wantedAssetPath;
  }
}

typedef PlayerCharSelectGFData =
{
  /**
   * The asset path to use for this character.
   * This should point to a valid asset path.
   * @default `ui/character-select/characters/$charId`,
   */
  @:optional @:default('')
  public var assetPath:String;

  /**
   * Optional data about the character.
   */
  @:optional
  public var characterData:PlayerCharSelectCharacterData;

  @:optional @:jignored @:deprecated('This is no longer used.')
  public var animInfoPath:String;
  @:optional @:default(false)
  public var visualizer:Bool;
}

typedef PlayerCharSelectCharacterData =
{
  /**
   * The asset path to use for this character.
   * This should point to a valid asset path.
   * @default `ui/character-select/characters/$charId`,
   */
  @:optional @:default('')
  public var assetPath:String;

  /**
   * Optional render type for the character. Defaults to using texture atlases.
   */
  @:optional @:default('animateatlas')
  public var renderType:String;

  /**
   * Optional script class to use for the character, allowing for custom behavior.
   */
  @:optional
  public var scriptClass:String;

  /**
   * Optional list of animations for the character.
   */
  @:optional
  public var animations:Array<AnimationData>;

  /**
   * Optional settings for the character's texture atlas, if it is one.
   */
  @:optional
  public var atlasSettings:funkin.data.stage.StageData.TextureAtlasData;

  /**
   * The number of beats to wait before playing the idle animation.
   */
  @:optional @:default(1.0)
  public var danceEvery:Float;

  /**
   * The global offsets for the character's position.
   */
  @:optional @:default([0, 0])
  public var offsets:Array<Float>;
}

typedef PlayerResultsData =
{
  var music:PlayerResultsMusicData;
  var perfectGold:Array<PlayerResultsAnimationData>;
  var perfect:Array<PlayerResultsAnimationData>;
  var excellent:Array<PlayerResultsAnimationData>;
  var great:Array<PlayerResultsAnimationData>;
  var good:Array<PlayerResultsAnimationData>;
  var loss:Array<PlayerResultsAnimationData>;
};

typedef PlayerResultsMusicData =
{
  @:optional
  var PERFECT_GOLD:String;
  @:optional
  var PERFECT:String;
  @:optional
  var EXCELLENT:String;
  @:optional
  var GREAT:String;
  @:optional
  var GOOD:String;
  @:optional
  var SHIT:String;
}

typedef PlayerResultsAnimationData =
{
  /**
   * `sparrow` or `animate` or whatever
   */
  var renderType:String;

  @:optional @:default(false)
  var applyStageMatrix:Bool;
  @:optional
  var assetPath:Null<String>;
  @:optional
  var scriptClass:Null<String>;
  @:optional @:default([0, 0])
  var offsets:Array<Float>;
  @:optional @:default('both')
  var filter:String;
  @:optional @:default(500)
  var zIndex:Int;
  @:optional @:default(0.0)
  var delay:Float;
  @:optional @:default(1.0)
  var scale:Float;
  @:optional @:default('')
  var startFrameLabel:Null<String>;
  @:optional @:default('')
  var sound:Null<String>;
  @:optional @:default(true)
  var looped:Bool;
  @:optional
  var loopFrame:Null<Int>;
  @:optional
  var loopFrameLabel:Null<String>;
};

typedef PlayerFreeplayDJCharSelectData =
{
  var transitionDelay:Float;
}

typedef PlayerFreeplayDJFistPumpData =
{
  @:default(0)
  var introStartFrame:Int;
  @:default(4)
  var introEndFrame:Int;
  @:default(4)
  var loopStartFrame:Int;
  @:default(-1)
  var loopEndFrame:Int;
  @:default(0)
  var introBadStartFrame:Int;
  @:default(4)
  var introBadEndFrame:Int;
  @:default(4)
  var loopBadStartFrame:Int;
  @:default(-1)
  var loopBadEndFrame:Int;
};
