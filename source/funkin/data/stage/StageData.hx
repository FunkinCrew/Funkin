package funkin.data.stage;

import funkin.data.animation.AnimationData;
import funkin.util.tools.ISerializable;

/**
 * The data for a Stage that songs take place on.
 * Provides the information to place and arrange the props and characters.
 */
@:nullSafety
class StageData implements ISerializable
{
  /**
   * The semantic version number of the stage data JSON format.
   * Supports fancy comparisons like NPM does it's neat.
   */
  @:default(funkin.data.stage.StageRegistry.STAGE_DATA_VERSION)
  public var version:String;

  /**
   * A readable name for the stage.
   */
  public var name:String = 'Unknown';

  /**
   * A list of prop data for the stage.
   */
  public var props:Array<StageDataProp> = [];

  /**
   * Information on how to place characters in the stage.
   */
  public var characters:StageDataCharacters;

  /**
   * The default zoom level of the camera.
   * @default `1.0`
   */
  @:default(1.0) @:optional
  public var cameraZoom:Null<Float>;

  /**
   * @deprecated This value is no longer used but actually annotating it with @:deprecated
   *  throws a warning in the Serializer I can't suppress
   */
  @:default('shared') @:optional
  public var directory:Null<String>;

  public function new()
  {
    this.version = StageRegistry.STAGE_DATA_VERSION;
    this.characters = makeDefaultCharacters();
  }

  function makeDefaultCharacters():StageDataCharacters
  {
    return {
      bf: {
        zIndex: 0,
        scale: 1,
        position: [0, 0],
        cameraOffsets: [-100, -100]
      },
      dad: {
        zIndex: 0,
        scale: 1,
        position: [0, 0],
        cameraOffsets: [100, -100]
      },
      gf: {
        zIndex: 0,
        scale: 1,
        position: [0, 0],
        cameraOffsets: [0, 0]
      }
    };
  }

  /**
   * Convert this StageData into a JSON string.
   *
   * @param pretty Whether to output JSON with clean spacing/formatting.
   * @return A JSON string containing this object's data.
   */
  public function serialize(pretty:Bool = true, ?params:json2object.JsonWriterParams):String
  {
    // Update generatedBy and version before writing.
    updateVersionToLatest();
    fillNullArrayDefaults();

    var writer = new json2object.JsonWriter<StageData>(params ?? {
      ignoreNullOptionals: true,
      ignoreDefaults: true
    });
    return writer.write(this, pretty ? ' ' : null);
  }

  function fillNullArrayDefaults():Void
  {
    for (prop in props)
    {
      if (prop.scroll == null) prop.scroll = [1, 1];
      if (prop.animations == null) prop.animations = [];
      for (anim in prop.animations)
      {
        if (anim.offsets == null) anim.offsets = [0, 0];
        if (anim.frameIndices == null) anim.frameIndices = [];
      }
    }

    for (character in [characters?.bf, characters?.dad, characters?.gf])
    {
      if (character == null) continue;
      if (character.position == null) character.position = [0, 0];
      if (character.scroll == null) character.scroll = [1, 1];
    }
  }

  /**
   * Set the JSON data version of the stage data to the current version.
   */
  public function updateVersionToLatest():Void
  {
    this.version = StageRegistry.STAGE_DATA_VERSION;
  }
}

/**
 * Data on how to place the characters in the stage.
 */
typedef StageDataCharacters =
{
  var bf:StageDataCharacter;
  var dad:StageDataCharacter;
  var gf:StageDataCharacter;
};

/**
 * Data on how to render a prop, and place it in the stage.
 */
typedef StageDataProp =
{
  /**
   * The name of the prop for later lookup by scripts.
   * Optional; if unspecified, the prop can't be referenced by scripts.
   */
  @:optional
  var name:String;

  /**
   * The asset used to display the prop.
   * NOTE: As of Stage data v1.0.1, you can also use a color here to create a rectangle, like "#ff0000".
   * In this case, the `scale` property will be used to determine the size of the prop.
   */
  var assetPath:String;

  /**
   * The position of the prop as an [x, y] array of two floats.
   */
  var position:Array<Float>;

  /**
   * A number determining the stack order of the prop, relative to other props and the characters in the stage.
   * Props with lower numbers render below those with higher numbers.
   * This is just like CSS, it isn't hard.
   *
   * @default `0`
   */
  @:optional @:default(0)
  var zIndex:Int;

  /**
   * If set to true, anti-aliasing will be forcibly disabled on the sprite.
   * This prevents blurry images on pixel-art levels.
   * @default false
   */
  @:optional @:default(false)
  var isPixel:Bool;

  /**
   * If set to true, the prop will be flipped horizontally.
   * @default false
   */
  @:optional @:default(false)
  var flipX:Bool;

  /**
   * If set to true, the prop will be flipped vertically.
   * @default false
   */
  @:optional @:default(false)
  var flipY:Bool;

  /**
   * Either the scale of the prop as a float, or the [w, h] scale as an array of two floats.
   * Pro tip: On pixel-art levels, save the sprite small and set this value to 6 or so to save memory.
   */
  @:jcustomparse(funkin.data.DataParse.eitherFloatOrFloats) @:jcustomwrite(funkin.data.DataWrite.eitherFloatOrFloats) @:optional @:default(Left(1.0))
  var scale:haxe.ds.Either<Float, Array<Float>>;

  /**
   * The alpha of the prop, as a float.
   * @default 1.0
   */
  @:optional @:default(1.0)
  var alpha:Float;

  /**
   * If not zero, this prop will play an animation every X beats of the song.
   * This requires animations to be defined. If `danceLeft` and `danceRight` are defined,
   * they will alternated between, otherwise the `idle` animation will be used.
   * Supports up to 0.25 precision.
   * @default 0.0
   */
  @:default(0.0) @:optional
  var danceEvery:Float;

  /**
   * How much the prop scrolls relative to the camera. Used to create a parallax effect.
   * Represented as an [x, y] array of two floats.
   * [1, 1] means the prop moves 1:1 with the camera.
   * [0.5, 0.5] means the prop moves half as much as the camera.
   * [0, 0] means the prop is not moved.
   * @default [1, 1]
   */
  @:optional @:default([1, 1])
  var scroll:Array<Float>;

  /**
   * An optional array of animations which the prop can play.
   * @default Prop has no animations.
   */
  @:optional @:default([])
  var animations:Array<AnimationData>;

  /**
   * If animations are used, this is the name of the animation to play first.
   * @default Don't play an animation.
   */
  @:optional
  var startingAnimation:Null<String>;

  /**
   * The animation type to use.
   * Options: "sparrow", "packer", "animateatlas"
   * @default "sparrow"
   */
  @:default('sparrow') @:optional
  var animType:String;

  /**
   * The angle of the prop, as a float.
   * @default 0.0
   */
  @:optional @:default(0.0)
  var angle:Float;

  /**
   * The blend mode of the prop, as a string.
   * Just like in photoshop.
   * @default Nothing.
   */
  @:default('') @:optional
  var blend:String;

  /**
   * The color of the prop overlay, as a hex string.
   * White overlays, or the ones with the value #FFFFFF, do not appear.
   * @default `#FFFFFF`
   */
  @:default('#FFFFFF') @:optional
  var color:String;

  /**
   * Various settings for the prop.
   * Only available for texture atlases.
   */
  @:optional
  var atlasSettings:TextureAtlasData;
};

typedef TextureAtlasData =
{
  /**
   * If true, the texture atlas will behave as if it was exported as an SWF file.
   * Notably, this allows MovieClip symbols to play.
   */
  @:optional
  var swfMode:Bool;

  /**
   * If true, filters and masks will be cached when the atlas is loaded, instead of during runtime.
   */
  @:optional
  var cacheOnLoad:Bool;

  /**
   * The filter quality.
   * Available values are: HIGH, MEDIUM, LOW, and RUDY.
   *
   * If you're making an atlas sprite in HScript, you pass an Int instead:
   *
   * HIGH - 0
   * MEDIUM - 1
   * LOW - 2
   * RUDY - 3
   */
  @:optional
  var filterQuality:Int;

  /**
   * If true, the texture atlas will use a new slot in the cache.
   */
  @:optional
  var uniqueInCache:Bool;

  /**
   * Whether to apply the stage matrix, if it was exported from a symbol instance.
   * Also positions the Texture Atlas as it displays in Animate.
   * Turning this on is only recommended if you prepositioned the character in Animate.
   * For other cases, it should be turned off to act similarly to a normal FlxSprite.
   */
  @:optional
  var applyStageMatrix:Bool;

  /**
   * Whether to apply the stage matrix of the Texture Atlas before or after FlxSprite calculations.
   * Changes the behaviour of a sprite in relation to the position, scale and rotation of the matrix.
   * When set to ``false`` the stage matrix will apply before other FlxSprite matrix calculations,
   * as if the symbol was contained inside of the sprite.
   * When set to ``true`` the stage matrix will apply after FlxSprite matrix calculations,
   * as if the sprite was contained inside of the symbol.
   */
  @:optional
  var postStageMatrixApply:Bool;

  /**
   * If enabled, the sprite will render as one texture instead of rendering multiple limbs.
   * This is useful for stuff like changing alpha, and shaders that require the whole sprite.
   *
   * Only enable this if your sprite either:
   * - Changes alpha to something other than 1.0
   * - Has a shader or blend mode
   */
  @:optional
  var useRenderTexture:Bool;
};

/**
 * Data on how to place a specific character in the stage.
 */
typedef StageDataCharacter =
{
  /**
   * A number determining the stack order of the character, relative to props and other characters in the stage.
   * Again, just like CSS.
   * @default 0
   */
  @:optional @:default(0)
  var zIndex:Int;

  /**
   * The position to render the character at.
   */
  @:optional @:default([0, 0])
  var position:Array<Float>;

  /**
   * The scale to render the character at.
   */
  @:optional @:default(1)
  var scale:Float;

  /**
   * The camera offsets to apply when focusing on the character on this stage.
   * @default [-100, -100] for BF, [100, -100] for DAD/OPPONENT, [0, 0] for GF
   */
  @:optional
  var cameraOffsets:Array<Float>;

  /**
   * How much the character scrolls relative to the camera. Used to create a parallax effect.
   * Represented as an [x, y] array of two floats.
   * [1, 1] means the character moves 1:1 with the camera.
   * [0.5, 0.5] means the character moves half as much as the camera.
   * [0, 0] means the character is not moved.
   * @default [1, 1]
   */
  @:optional @:default([1, 1])
  var scroll:Array<Float>;

  /**
   * The alpha of the character, as a float.
   * @default 1.0
   */
  @:optional @:default(1.0)
  var alpha:Float;

  /**
   * The angle of the character, as a float.
   * @default 0.0
   */
  @:optional @:default(0.0)
  var angle:Float;
};
