package funkin.play.cutscene.dialogue;

import flixel.FlxSprite;
import funkin.graphics.FunkinSprite;
import funkin.data.IRegistryEntry;
import funkin.modding.events.ScriptEvent;
import flixel.graphics.frames.FlxFramesCollection;
import funkin.util.assets.FlxAnimationUtil;
import funkin.modding.IScriptedClass.IDialogueScriptedClass;
import funkin.data.dialogue.SpeakerData;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.data.dialogue.SpeakerRegistry.SpeakerEntryParams;
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.ValidatedPaths as Paths;

/**
 * The character sprite which displays during dialogue.
 *
 * Most conversations have two speakers, with one being flipped.
 */
class Speaker extends FunkinSprite implements IDialogueScriptedClass implements IRegistryEntry<SpeakerData>
{
  /**
   * A readable name for this speaker.
   */
  public var speakerName(get, never):String;

  function get_speakerName():String
  {
    return _data.name;
  }

  /**
   * Offset the speaker's sprite by this much when playing each animation.
   */
  var animationOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();

  /**
   * The position without offsets applied.
   */
  var originalPosition:Array<Float> = [0, 0];

  /**
   * The current animation offset being used.
   */
  var animOffsets(default, set):Array<Float> = [0, 0];

  function set_animOffsets(value:Array<Float>):Array<Float>
  {
    if (animOffsets == null) animOffsets = [0, 0];
    if (animOffsets == value) return value;

    this.x = globalOffsets[0] + originalPosition[0] + value[0];
    this.localX = globalOffsets[0] + originalPosition[0] + value[0];
    this.y = globalOffsets[1] + originalPosition[1] + value[1];
    this.localY = globalOffsets[1] + originalPosition[1] + value[1];

    return animOffsets = value;
  }

  /**
   * The offset of the speaker overall.
   */
  public var globalOffsets(default, set):Array<Float> = [0, 0];

  function set_globalOffsets(value:Array<Float>):Array<Float>
  {
    if (globalOffsets == null) globalOffsets = [0, 0];
    if (globalOffsets == value) return value;

    final newX:Float = value[0] + originalPosition[0] + animOffsets[0];
    final newY:Float = value[1] + originalPosition[1] + animOffsets[1];

    this.x = newX;
    this.localX = newX;
    this.y = newY;
    this.localY = newY;

    return globalOffsets = value;
  }

  /**
   * Retrieve a list of all the asset paths required to load the speaker.
   *
   * If you have a scripted class which initializes sprites, or plays sounds or something,
   * make sure you add them here so they get cached in the loading screen.
   *
   * @param type The type of asset to query
   * @param entryId The speaker ID, used to look up the specific assets.
   * @param params The entry parameters, if any.
   * @return An array of asset paths, or empty if no assets of that type are required.
   */
  public static function queryAssets(type:funkin.assets.Assets.AssetType,
    entryId:String,
    ?params:SpeakerEntryParams):Array<funkin.assets.Paths.AssetPath>
  {
    var results:Array<funkin.assets.Paths.AssetPath> = [];

    var _data:Null<SpeakerData> = Speaker._fetchData(entryId);
    if (_data == null) return results;

    switch (type)
    {
      case IMAGE:
        results.push(funkin.assets.Paths.image(_data.assetPath));
      case XML:
        results.push(funkin.assets.Paths.xml(_data.assetPath));
      default:
        // Nothing
    }
    return results;
  }

  public function new(id:String, ?params:Dynamic)
  {
    super();

    this.id = id;
    this._data = _fetchData(id);

    if (_data == null)
    {
      throw 'Could not parse speaker data for id: $id';
    }
  }

  /**
   * Called when speaker is being created.
   * @param event The script event.
   */
  public function onCreate(event:ScriptEvent):Void
  {
    this.x = 0;
    this.localX = 0;
    this.y = 0;
    this.localY = 0;
    this.globalOffsets = [0, 0];
    this.alpha = 1;

    loadSpritesheet();
    loadAnimations();
  }

  /**
   * Calls `kill()` on the group's members and then on the group itself.
   * You can revive this group later via `revive()` after this.
   */
  override public function kill():Void
  {
    FlxG.bitmap.remove(graphic);
    graphic = null;
    frames = null;

    super.kill();
  }

  override public function revive():Void
  {
    super.revive();

    this.x = 0;
    this.localX = 0;
    this.y = 0;
    this.localY = 0;
    this.globalOffsets = [0, 0];
    this.visible = true;
    this.alpha = 1.0;

    loadSpritesheet();
    loadAnimations();
  }

  function loadSpritesheet():Void
  {
    trace('[SPEAKER] Loading spritesheet ${_data.assetPath} for ${id}');

    var tex:FlxFramesCollection = Paths.getSparrowAtlas(_data.assetPath);
    if (tex == null)
    {
      trace('[SPEAKER] Could not load Sparrow sprite: ${_data.assetPath}');
      return;
    }

    this.frames = tex;

    if (_data.isPixel)
    {
      this.antialiasing = false;
    }
    else
    {
      this.antialiasing = true;
    }

    this.screenCenter();

    originalPosition[0] = this.x;
    originalPosition[1] = this.y;

    this.flipX = _data.flipX;
    this.flipY = _data.flipY;
    this.globalOffsets = _data.offsets;
    this.setScale(_data.scale);

    this.localX = this.x;
    this.localY = this.y;
  }

  /**
   * Set the sprite scale to the appropriate value.
   *
   * @param scale The desired scale.
   */
  public function setScale(scale:Null<Float>):Void
  {
    if (scale == null) scale = 1.0;

    this.scale.x = scale;
    this.localScale.x = scale;
    this.scale.y = scale;
    this.localScale.y = scale;

    this.updateHitbox();
  }

  function loadAnimations():Void
  {
    trace('[SPEAKER] Loading ${_data.animations.length} animations for ${id}');

    FlxAnimationUtil.addAtlasAnimations(this, _data.animations);

    for (anim in _data.animations)
    {
      if (anim.offsets == null)
      {
        setAnimationOffsets(anim.name, 0, 0);
      }
      else
      {
        setAnimationOffsets(anim.name, anim.offsets[0], anim.offsets[1]);
      }
    }

    var animNames:Array<String> = this.animation.getNameList();
    trace('[SPEAKER] Successfully loaded ${animNames.length} animations for ${id}');
  }

  /**
   * @param name The name of the animation to play.
   * @param restart Whether to restart the animation if it is already playing.
   */
  public function playAnimation(name:String, restart:Bool = false):Void
  {
    var correctName:String = correctAnimationName(name);
    if (correctName == null) return;

    this.animation.play(correctName, restart, false, 0);

    applyAnimationOffsets(correctName);
  }

  /**
   * Ensure that a given animation exists before playing it.
   * Will gracefully check for name, then name with stripped suffixes, then 'idle', then fail to play.
   * @param name
   */
  function correctAnimationName(name:String):String
  {
    // If the animation exists, we're good.
    if (hasAnimation(name)) return name;

    FlxG.log.notice('Speaker tried to play animation "$name" that does not exist, stripping suffixes...');

    // Attempt to strip a `-alt` suffix, if it exists.
    if (name.lastIndexOf('-') != -1)
    {
      var correctName = name.substring(0, name.lastIndexOf('-'));
      FlxG.log.notice('Speaker tried to play animation "$name" that does not exist, stripping suffixes...');
      return correctAnimationName(correctName);
    }
    else
    {
      if (name != 'idle')
      {
        FlxG.log.warn('Speaker tried to play animation "$name" that does not exist, fallback to idle...');
        return correctAnimationName('idle');
      }
      else
      {
        FlxG.log.error('Speaker tried to play animation "idle" that does not exist! This is bad!');
        return null;
      }
    }
  }

  /**
   * Define the animation offsets for a specific animation.
   */
  public function setAnimationOffsets(name:String, xOffset:Float, yOffset:Float):Void
  {
    animationOffsets.set(name, [xOffset, yOffset]);
  }

  /**
   * Retrieve an apply the animation offsets for a specific animation.
   */
  function applyAnimationOffsets(name:String):Void
  {
    var offsets:Array<Float> = animationOffsets.get(name);
    if (offsets != null && !(offsets[0] == 0 && offsets[1] == 0))
    {
      this.animOffsets = offsets;
    }
    else
    {
      this.animOffsets = [0, 0];
    }
  }

  override public function toString():String
  {
    return 'Speaker($id)';
  }

  public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneNext(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
  }

  public function onDialogueTypingComplete(event:DialogueScriptEvent):Void
  {
  }

  public function onDialogueTyping(event:DialogueScriptEvent):Void
  {
  }

  public function onDialogueCompleteLine(event:DialogueScriptEvent):Void
  {
  }

  public function onDialogueLine(event:DialogueScriptEvent):Void
  {
  }

  public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
  }

  public function onUpdate(event:UpdateScriptEvent):Void
  {
  }

  public function onDestroy(event:ScriptEvent):Void
  {
    frames = null;

    this.x = 0;
    this.localX = 0;
    this.y = 0;
    this.localY = 0;
    this.globalOffsets = [0, 0];
    this.alpha = 0;

    this.kill();
  }

  public function onCustom(event:CustomScriptEvent):Void
  {
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
  }
}
