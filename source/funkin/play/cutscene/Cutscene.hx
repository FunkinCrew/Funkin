package funkin.play.cutscene;

import funkin.play.PlayState;
import funkin.group.FunkinGroup.FunkinSpriteGroup;
import funkin.modding.events.ScriptEvent;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;

/**
 * A class representing a cutscene in gameplay.
 */
@:nullSafety
class Cutscene implements ICutsceneScriptedClass implements IEventHandler
{
  /**
   * ID of the cutscene.
   */
  public var id:String;

  /**
   * Callback that gets called once the cutscene ends.
   */
  public var completeCallback:Null<Void->Void>;

  /**
   * Gets the class of a scripted cutscene by id.
   * @param cutsceneId id of the cutscene.
   */
  public static function getScriptedCutscene(cutsceneId:String):Null<Cutscene>
  {
    if (cutsceneId == null || cutsceneId == '') return null;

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

      if (cutsceneId == cutscene.id)
      {
        return cutscene;
      }
    }

    return null;
  }

  public function new(id:String, ?completeCallback:Void->Void)
  {
    this.id = id;

    if (completeCallback != null)
    {
      this.completeCallback = completeCallback;
    }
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
   * Skips the cutscene.
   */
  public function skipCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_SKIP, this, true);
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
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
  }

  public function onCreate(event:ScriptEvent):Void
  {
    startCutscene();
  }

  public function onDestroy(event:ScriptEvent):Void
  {
  }

  public function onUpdate(event:UpdateScriptEvent):Void
  {
  }

  public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    // Skip the cutscene by default.
    skipCutscene();
  }

  public function onCutsceneSkip(event:CutsceneScriptEvent):Void
  {
    endCutscene();
  }

  public function onCutsceneEnd(event:CutsceneScriptEvent):Void
  {
    if (completeCallback != null)
    {
      completeCallback();
    }
  }
}
