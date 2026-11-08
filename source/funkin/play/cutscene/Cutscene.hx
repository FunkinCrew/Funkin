package funkin.play.cutscene;

import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.IScriptedClass.ICutsceneScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import flixel.group.FlxGroup.FlxSpriteGroup;
import flixel.FlxCamera;

/**
 * A class representing a cutscene in gameplay.
 */
@:nullSafety
class Cutscene extends FlxSpriteGroup implements IPlayStateScriptedClass implements ICutsceneScriptedClass implements IEventHandler
{
  /**
   * ID of the cutscene.
   */
  public var id:String;

  /**
   * Type of the cutscene.
   */
  public var type:CutsceneType = CutsceneType.STARTING;

  /**
   * Called when the cutscene is started.
   */
  public var onStarted:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is paused.
   */
  public var onPaused:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is resumed.
   */
  public var onResumed:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is restarted.
   */
  public var onRestarted:FlxSignal = new FlxSignal();

  /**
   * Called if the cutscene is skipped.
   */
  public var onSkipped:FlxSignal = new FlxSignal();

  /**
   * Called when the cutscene is ended or skipped.
   */
  public var onEnded:FlxSignal = new FlxSignal();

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

  public function new(id:String, type:CutsceneType)
  {
    super();

    this.id = id;
    this.type = type;
  }

  public override function create():Void
  {
    super.create();

    prepareCutscene();
  }

  public function prepareCutscene():Void
  {
  }

  /**
   * Starts the cutscene.
   */
  public function startCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_START, this, false);
    dispatchEvent(event);

    onStarted.dispatch();
  }

  /**
   * Skips the cutscene.
   */
  public function skipCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_SKIP, this, true);
    dispatchEvent(event);

    onSkipped.dispatch();
  }

  /**
   * Restarts the cutscene.
   */
  public function restartCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_RESTART, this, true);
    dispatchEvent(event);

    onRestarted.dispatch();
  }

  /**
   * End the cutscene.
   */
  public function endCutscene():Void
  {
    var event:CutsceneScriptEvent = CutsceneScriptEvent.get(CUTSCENE_END, this, false);
    dispatchEvent(event);

    onEnded.dispatch();
  }

  /**
   * Dispatches an event in the current state if possible.
   */
  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    var currentState:IEventHandler = cast FlxG.state;
    currentState?.dispatchEvent(event, finish);
  }

  public function onPause(event:PauseScriptEvent):Void
  {
    onPaused.dispatch();
  };

  public function onResume(event:ScriptEvent):Void
  {
    onResumed.dispatch();
  };

  public function onSongLoaded(event:SongLoadScriptEvent):Void
  {
  };

  public function onSongStart(event:ScriptEvent):Void
  {
  };

  public function onSongEnd(event:ScriptEvent):Void
  {
  };

  public function onGameOver(event:ScriptEvent):Void
  {
  };

  public function onSongRetry(event:SongRetryEvent):Void
  {
  };

  public function onNoteIncoming(event:NoteScriptEvent)
  {
  };

  public function onNoteHit(event:HitNoteScriptEvent)
  {
  };

  public function onNoteHoldHit(event:HoldNoteScriptEvent)
  {
  }

  public function onNoteMiss(event:NoteScriptEvent):Void
  {
  };

  public function onNoteHoldDrop(event:HoldNoteScriptEvent)
  {
  }

  public function onNoteGhostMiss(event:GhostMissNoteScriptEvent):Void
  {
  };

  public function onSongEvent(event:SongEventScriptEvent):Void
  {
  };

  public function onStepHit(event:SongTimeScriptEvent):Void
  {
  };

  public function onBeatHit(event:SongTimeScriptEvent):Void
  {
  };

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

  public function onCutsceneStart(event:CutsceneScriptEvent):Void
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
}
