package funkin.play.cutscene;

import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.IScriptedClass;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;
import flixel.FlxCamera;

/**
 * A class representing a cutscene in gameplay.
 */
@:nullSafety
class Cutscene extends FunkinSpriteGroup implements ICutsceneScriptedClass implements IEventHandler
{
  /**
   * ID of the cutscene.
   */
  public var cutsceneId:String;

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
   * Gets the class of a scripted cutscene by id.
   * @param cutsceneId id of the cutscene.
   */
  public static function getScriptedCutscene(id:String):Null<Cutscene>
  {
    if (id == null || id == '') return null;

    var allScriptedCutscenes:Array<String> = Cutscene.listScriptClasses();
    for (cutsceneClass in allScriptedCutscenes)
    {
      var cutscene:Null<Cutscene> = null;
      try
      {
        cutscene = Cutscene.scriptInit(cutsceneClass, 'unknown');
      }
      catch (e:Dynamic)
      {
        trace('[PLAYSTATE] Failed to construct scripted cutscene $cutsceneClass: $e');
      }

      if (cutscene == null)
      {
        continue;
      }

      if (id == cutscene.cutsceneId)
      {
        return cutscene;
      }
    }

    return null;
  }

  public function new(cutsceneId:String, type:CutsceneType = STARTING)
  {
    super();

    this.cutsceneId = cutsceneId;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    var event:UpdateScriptEvent = UpdateScriptEvent.get(elapsed);
    dispatchEvent(event);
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

    super.destroy();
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
    var currentState:IEventHandler = cast FlxG.state;
    currentState?.dispatchEvent(event, finish);
    // trace(event);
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
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneStarted.dispatch();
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

    endCutscene();
  }

  public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
    propagateEvent(event);

    if (event.eventCanceled) return;

    onCutsceneRestarted.dispatch();

    startCutscene();
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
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
    // propagateEvent(event);
  }

  public function onUpdate(event:UpdateScriptEvent):Void
  {
    propagateEvent(event);
  };

  public function onDestroy(event:ScriptEvent):Void
  {
    propagateEvent(event);
  };
}
