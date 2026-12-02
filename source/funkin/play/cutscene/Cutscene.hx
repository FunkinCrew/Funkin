package funkin.play.cutscene;

import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;
import funkin.play.cutscene.type.CutsceneType;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.IScriptedClass;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
import funkin.assets.Assets.AssetType;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;

/**
 * A class representing a cutscene in gameplay.
 */
@:nullSafety
class Cutscene extends FunkinSpriteGroup implements ICutsceneScriptedClass implements IEventHandler
{
  /**
   * A map of resolved scripted classes by cutscene id.
   */
  public static var resolvedScriptedClasses:Map<String, Null<String>> = [];

  /**
   * ID of the cutscene.
   */
  public var cutsceneId:String;

  /**
   * Whether the cutscene is playing.
   */
  public var playing:Bool = false;

  /**
   * Whether the cutscene may only play in story mode.
   */
  public var storyOnly:Bool = true;

  /**
   * Whether the cutscene is allowed to play in charting mode.
   */
  public var allowInCharting:Bool = false;

  /**
   * Called when the cutscene is started.
   */
  public var onCutsceneStarted:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is paused.
   */
  public var onCutscenePaused:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is resumed.
   */
  public var onCutsceneResumed:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is restarted.
   */
  public var onCutsceneRestarted:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is skipped.
   */
  public var onCutsceneSkipped:FlxSignal = new FlxSignal();

  /**
   * Called when the cutscene is ended or skipped.
   */
  public var onCutsceneEnded:FlxSignal = new FlxSignal();

  /**
   * Called when the `CUTSCENE_NEXT` key is pressed.
   */
  public var onCutsceneNextKey:Null<Void->Void>;

  /**
   * Produce a list of all the AssetPaths that a scripted class depends on to load.
   * This is used to ensure those assets are properly cached.
   *
   * @param type The type of AssetPath to return a list of paths for.
   * @param id The id of the cutscene to get.
   * @return A list of AssetPaths of that type that the interface will use.
   */
  public static function queryAssets(id:String, type:AssetType):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];

    var clsName:Null<String> = getScriptedCutsceneClass(id);
    if (clsName == null) return results;

    if (!Cutscene.scriptStaticHas(clsName, 'queryAssets'))
    {
      return results;
    }

    var scriptedResults:Null<Array<AssetPath>> = Cutscene.scriptStaticCall(clsName, 'queryAssets', [type]);
    if (scriptedResults != null) results.append(scriptedResults);

    return results;
  }

  /**
   * Gets scripted cutscene by id.
   * @param id The id of the cutscene to get.
   */
  public static function getScriptedCutscene(id:String):Null<Cutscene>
  {
    final cutsceneClass:Null<String> = getScriptedCutsceneClass(id);

    if (cutsceneClass == null) return null;

    var cutscene:Null<Cutscene> = null;
    try
    {
      cutscene = Cutscene.scriptInit(cutsceneClass, 'unknown');
    }
    catch (e:Dynamic)
    {
      trace('[CUTSCENE] Failed to construct scripted cutscene $cutsceneClass: $e');
    }

    return cutscene;
  }

  /**
   * Gets the class of a scripted cutscene by id.
   * @param id id of the cutscene.
   */
  public static function getScriptedCutsceneClass(id:String):Null<String>
  {
    if (id == null || id == '') return null;

    final allScriptedCutscenes:Array<String> = Cutscene.listScriptClasses();

    final resolvedClass:Null<String> = resolvedScriptedClasses.get(id);
    if (resolvedClass != null && allScriptedCutscenes.contains(resolvedClass))
    {
      return resolvedClass;
    }

    for (cutsceneClass in allScriptedCutscenes)
    {
      final cutscene:Null<Cutscene> = getScriptedCutscene(cutsceneClass);
      if (cutscene != null && id == cutscene.cutsceneId)
      {
        resolvedScriptedClasses.set(id, cutsceneClass);

        return cutsceneClass;
      }
    }

    return null;
  }

  public function new(cutsceneId:String)
  {
    super();

    playing = false;

    this.cutsceneId = cutsceneId;

    onCutsceneNextKey = () -> PlayState.instance?.pause(Cutscene);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (!isPlayStateCurrentCutscene())
    {
      var event:UpdateScriptEvent = UpdateScriptEvent.get(elapsed);
      ScriptEventDispatcher.callEvent(this, event);
      event.finish();
    }
  }

  override public function destroy():Void
  {
    var event:ScriptEvent = ScriptEvent.get(DESTROY);
    ScriptEventDispatcher.callEvent(this, event);
    event.finish();

    FlxDestroyUtil.destroy(onCutsceneStarted);
    FlxDestroyUtil.destroy(onCutscenePaused);
    FlxDestroyUtil.destroy(onCutsceneResumed);
    FlxDestroyUtil.destroy(onCutsceneRestarted);
    FlxDestroyUtil.destroy(onCutsceneSkipped);
    FlxDestroyUtil.destroy(onCutsceneEnded);

    playing = false;

    super.destroy();
  }

  /**
   * Whether the cutscene can be played.
   */
  public function mayPlayCutscene():Bool
  {
    final isChartingMode:Bool = PlayState.instance?.isChartingMode ?? false;
    if (!allowInCharting && isChartingMode)
    {
      return false;
    }

    if (storyOnly && !PlayStatePlaylist.isStoryMode)
    {
      return false;
    }

    return true;
  }

  /**
   * Starts the cutscene.
   */
  public function startCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_START, this, true);
    dispatchEvent(event);
  }

  /**
   * Advances the cutscene.
   */
  public function cutsceneNext():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_NEXT, this, true);
    dispatchEvent(event);
  }

  /**
   * Pauses the cutscene.
   */
  public function pauseCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_PAUSE, this, true);
    dispatchEvent(event);
  }

  /**
   * Resumes the cutscene.
   */
  public function resumeCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_RESUME, this, true);
    dispatchEvent(event);
  }

  /**
   * Skips the cutscene.
   */
  public function skipCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_SKIP, this, true);
    dispatchEvent(event);
  }

  /**
   * Restarts the cutscene.
   */
  public function restartCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_RESTART, this, true);
    dispatchEvent(event);
  }

  /**
   * End the cutscene.
   */
  public function endCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_END, this, true);
    dispatchEvent(event);
  }

  /**
   * Dispatches an event in the current state if possible.
   */
  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    final playState:Null<PlayState> = PlayState.instance;

    final forwardedByPlayState:Bool = isPlayStateCurrentCutscene();

    if (playState != null)
    {
      playState.dispatchEvent(event, false);
    }

    if (!forwardedByPlayState)
    {
      ScriptEventDispatcher.callEvent(this, event);
    }

    if (finish) event.finish();
  }

  /**
   */
  function isPlayStateCurrentCutscene():Bool
  {
    return PlayState.instance != null && PlayState.instance.cutscenePlayer.currentCutscene == this;
  }

  /**
   * Propogate event to children if they are scripted classes
   * @param event
   */
  function propagateEvent(event:ScriptEvent):Void
  {
    for (child in this.children)
    {
      if (!Std.isOfType(child, IScriptedClass) || child == null || !child.exists) continue;

      final scriptedClass:IScriptedClass = cast child;
      ScriptEventDispatcher.callEvent(scriptedClass, event);
    }
  }

  public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    if (!mayPlayCutscene())
    {
      endCutscene();

      return;
    }

    PlayState.instance?.gameplayState.enterCutscene();

    playing = true;

    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneStarted.dispatch();

    trace(event);
  }

  public function onCutsceneNext(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    if (onCutsceneNextKey != null)
    {
      onCutsceneNextKey();
    }
  }

  public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutscenePaused.dispatch();
  }

  public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneResumed.dispatch();
  }

  public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneSkipped.dispatch();

    trace('bleh');

    endCutscene();
  }

  public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneRestarted.dispatch();

    trace('bleh');

    startCutscene();
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
    playing = false;

    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneEnded.dispatch();

    destroy();
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
    propagateEvent(event);
  };

  public function onCreate(event:ScriptEvent):Void
  {
    propagateEvent(event);
  }

  public function onUpdate(event:UpdateScriptEvent):Void
  {
    if (PlayerSettings.controls.CUTSCENE_NEXT)
    {
      trace('next!!');
      cutsceneNext();
    }

    propagateEvent(event);
  };

  public function onDestroy(event:ScriptEvent):Void
  {
    propagateEvent(event);
  };

  override public function toString():String
  {
    return 'Cutscene($cutsceneId)';
  }

  public function getType():CutsceneType
  {
    return CutsceneType.CUSTOM;
  }
}
