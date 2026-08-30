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
import funkin.util.TimerUtil;
import funkin.util.TouchUtil;
import funkin.graphics.video.platform.IPlatformVideo;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;
#if html5
import funkin.graphics.video.platform.WebVideo;
#end
#if hxvlc
import funkin.graphics.video.platform.NativeVideo;
#end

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
   * A sequence for the cutscene.
   */
  public var sequence:Null<CutsceneSequence>;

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
   * Whether to destroy fully on end or not.
   */
  public var destroyOnEnd:Bool = true;

  /**
   * Are we restartin?!
   * Simple helper variable.
   */
  public var restarting(default, null):Bool = false;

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

    var scriptedResults:Null<Array<AssetPath>> = Cutscene.scriptStaticCall(clsName, 'queryAssets', [id, type]);
    if (scriptedResults != null) results.append(scriptedResults);

    return results;
  }

  /**
   * Gets scripted cutscene by id.
   * @param cutsceneClass The class of the cutscene to get.
   */
  public static function getScriptedCutscene(cutsceneClass:Null<String>):Null<Cutscene>
  {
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

    // TODO: bandaid for handleCutsceneKey never reaching skip on ending cutscenes..
    final player:Null<CutscenePlayer> = PlayState.instance?.cutscenePlayer;
    if (player != null && player.skipQueued && player.currentCutscene == this && !(PlayState.instance?.gameplayState.isGamePaused ?? false))
    {
      FlxG.signals.postUpdate.addOnce(player.processQueuedSkip);
    }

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
   * Checks if the cutsceneNext must be called.
   */
  public function checkCutsceneNextAction():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    if (PlayState.instance != null && PlayState.instance.pauseButton != null)
    {
      if (TouchUtil.overlapsComplex(PlayState.instance.pauseButton)) return false;
    }

    if (TouchUtil.justPressed) return true;
    #end

    return PlayerSettings.player1.controls.CUTSCENE_NEXT;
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

  /**
   * Creates and loads a platform video (native or web), for custom cutscenes that need a video as one of their parts.
   * The caller is responsible for adding it (`add(video)`), starting it, and putting it on a camera.
   *
   * @param assetPath The video to load.
   * @param onFinished Called when the video finishes playing.
   * @return The video, or `null` if video playback isn't available or loading failed.
   */
  public function createPlatformVideo(assetPath:AssetPath, ?onFinished:Void->Void):Null<IPlatformVideo>
  {
    var video:Null<IPlatformVideo> = null;

    #if NO_FEATURE_VIDEO_PLAYBACK
    trace(' WARNING '.warning() + ' Video playback is not enabled.');
    #elseif html5
    video = new WebVideo();
    #elseif hxvlc
    video = new NativeVideo();
    #end

    if (video == null) return null;

    final callback:Void->Void = onFinished ?? function()
    {
    };
    if (!video.loadAsset(assetPath, callback))
    {
      trace(' WARNING '.warning() + ' Failed to load video ${assetPath.toString()}');
      return null;
    }

    return video;
  }

  /**
   * Initialize the sequence.
   */
  public function initializeSequence(?events:Array<SequenceEvent>):Void
  {
    sequence = new CutsceneSequence(events);
    sequence.onComplete.add(endCutscene);
  }

  /**
   * Starts the sequence.
   */
  public function startSequence():Void
  {
    sequence?.start();
  }

  /**
   * Add an event to the sequence.
   * @param time Timestamp to play the event at.
   * @param callback A callback of the event.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function addSequenceEvent(time:Float, callback:Void->Void, force:Bool = false):Void
  {
    sequence?.addEvent(time, callback, force);
  }

  /**
   * Adds a list of events into the sequence.
   * @param events The events to add.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function mergeSequenceEvents(events:Array<SequenceEvent>, force:Bool = false):Void
  {
    sequence?.addEvents(events, force);
  }

  /**
   * Remove an event from the sequence.
   * @param time Timestamp to play the event at.
   */
  public function removeSequenceEvent(time:Float):Void
  {
    sequence?.removeEvent(time);
  }

  /**
   * Moves an event's to another timestamp.
   * @param time Current time of the event.
   * @param newTime New time of the event.
   * @param force Whether the event must override the existing event at the timestamp if there is one.
   */
  public function moveSequenceEventTimestamp(time:Float, newTime:Float, force:Bool = false):Void
  {
    sequence?.moveEventTimestamp(time, newTime, force);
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

    sequence?.pause();

    onCutscenePaused.dispatch();
  }

  public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    sequence?.resume();

    onCutsceneResumed.dispatch();
  }

  public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneSkipped.dispatch();

    trace('[CUTSCENE] Skipping cutscene.');

    endCutscene();
  }

  public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneRestarted.dispatch();

    restarting = true;
    prepareRestart();
    startCutscene();
    restarting = false;
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
    playing = false;

    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneEnded.dispatch();

    release();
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
    sequence?.update(event.elapsed);

    if (checkCutsceneNextAction())
    {
      trace('[CUTSCENE] Advancing cutscene.');
      cutsceneNext();
    }

    propagateEvent(event);
  };

  public function onDestroy(event:ScriptEvent):Void
  {
    propagateEvent(event);
  }

  public function onCustom(event:CustomScriptEvent):Void
  {
    propagateEvent(event);
  }

  public function release():Void
  {
    playing = false;
    if (destroyOnEnd)
    {
      destroy();
      return;
    }
    clearSignalListeners();
    resetForReuse();
  }

  public function clearSignalListeners():Void
  {
    onCutsceneStarted.removeAll();
    onCutscenePaused.removeAll();
    onCutsceneResumed.removeAll();
    onCutsceneRestarted.removeAll();
    onCutsceneSkipped.removeAll();
    onCutsceneEnded.removeAll();
  }

  override public function toString():String
  {
    return 'Cutscene($cutsceneId)';
  }

  public function getType():CutsceneType
  {
    return CutsceneType.CUSTOM;
  }

  /**
   * For subclass overrides, usually used by dialogue cutscenes.
   */
  public function resetForReuse():Void
  {
  }

  public function prepareRestart():Void
  {
  }
}
