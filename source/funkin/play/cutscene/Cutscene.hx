package funkin.play.cutscene;

import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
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

  /**
   * Starts the cutscene.
   */
  public function startCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_START, this, false);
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
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_END, this, false);
    dispatchEvent(event);
  }

  /**
   * Dispatches an event in the current state if possible.
   */
  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    var currentState:IEventHandler = cast FlxG.state;
    currentState?.dispatchEvent(event, finish);
  }

  public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneRestart(event:CutsceneScriptEvent):Void
  {
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
  };

  public function onCreate(event:ScriptEvent):Void
  {
  }

  public function onDestroy(event:ScriptEvent):Void
  {
  };

  public function onUpdate(event:UpdateScriptEvent):Void
  {
  };
}
