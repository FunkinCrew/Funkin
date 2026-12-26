package funkin.modding.events;

import funkin.modding.IScriptedClass.IPlayStateScriptedClass;
import funkin.modding.IScriptedClass;
import funkin.modding.ScriptGuard;
import funkin.modding.module.Module;

/**
 * Utility functions to assist with handling scripted classes.
 */
@:nullSafety
class ScriptEventDispatcher
{
  static final ADDED_EVENTS:Array<ScriptEventType> = [ScriptEventType.ADDED];
  static final DIALOGUE_EVENTS:Array<ScriptEventType> = [
    ScriptEventType.DIALOGUE_TYPING_COMPLETE,
    ScriptEventType.DIALOGUE_TYPING,
    ScriptEventType.DIALOGUE_LINE,
    ScriptEventType.DIALOGUE_COMPLETE_LINE
  ];
  static final CUTSCENE_EVENTS:Array<ScriptEventType> = [
    ScriptEventType.CUTSCENE_START,
    ScriptEventType.CUTSCENE_NEXT,
    ScriptEventType.CUTSCENE_SKIP,
    ScriptEventType.CUTSCENE_PAUSE,
    ScriptEventType.CUTSCENE_RESUME,
    ScriptEventType.CUTSCENE_RESTART,
    ScriptEventType.CUTSCENE_END
  ];
  static final CUTSCENE_QUEUE_EVENTS:Array<ScriptEventType> = [
    ScriptEventType.CUTSCENE_QUEUE_START,
    ScriptEventType.CUTSCENE_QUEUE_CYCLE,
    ScriptEventType.CUTSCENE_QUEUE_END
  ];
  static final NOTE_EVENTS:Array<ScriptEventType> = [
    ScriptEventType.NOTE_INCOMING,
    ScriptEventType.NOTE_HIT,
    ScriptEventType.NOTE_MISS,
    ScriptEventType.NOTE_HOLD_DROP,
    ScriptEventType.NOTE_HOLD_HIT
  ];
  static final RHYTHM_EVENTS:Array<ScriptEventType> = [ScriptEventType.SONG_BEAT_HIT, ScriptEventType.SONG_STEP_HIT];

  /**
   * Invoke the given event hook on the given scripted class.
   * @param target The target class to call script hooks on.
   * @param event The event, which determines the script hook to call and provides parameters for it.
   */
  public static function callEvent(target:Null<IScriptedClass>, event:ScriptEvent):Void
  {
    if (target == null || event == null) return;
    if (ScriptGuard.brokenCount > 0 && ScriptGuard.isBroken(target)) return;

    try
    {
      dispatch(target, event);
    }
    catch (e:UnhandledEventError)
    {
      // Not a script problem, the dispatcher is missing a case.
      throw 'No corresponding function called for dispatched event type: ${e.type}';
    }
    catch (e:Dynamic)
    {
      ScriptGuard.handle(e, 'the ${event.type} event', target);
    }
  }

  static function dispatch(target:IScriptedClass, event:ScriptEvent):Void
  {
    target.onScriptEvent(event);

    // If one target says to stop propagation, stop.
    if (!event.shouldPropagate)
    {
      return;
    }

    // IScriptedClass
    switch (event.type)
    {
      case CREATE:
        target.onCreate(event);
        return;
      case STATE_CREATE:
        if (Std.isOfType(target, Module))
        {
          var t:Module = cast(target, Module);
          t.onStateCreate(event);
        }
        return;
      case SUB_STATE_CREATE:
        if (Std.isOfType(target, Module))
        {
          var t:Module = cast(target, Module);
          t.onSubStateCreate(event);
        }
        return;
      case DESTROY:
        target.onDestroy(event);
        return;
      case UPDATE:
        target.onUpdate(cast event);
        return;
      default: // Continue;
    }

    if (Std.isOfType(target, IStateStageProp))
    {
      var t:IStateStageProp = cast(target, IStateStageProp);
      switch (event.type)
      {
        case ADDED:
          t.onAdd(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (ADDED_EVENTS.contains(event.type)) return;
    }

    if (Std.isOfType(target, IDialogueScriptedClass))
    {
      var t:IDialogueScriptedClass = cast(target, IDialogueScriptedClass);
      switch (event.type)
      {
        case DIALOGUE_TYPING_COMPLETE:
          t.onDialogueTypingComplete(cast event);
          return;
        case DIALOGUE_TYPING:
          t.onDialogueTyping(cast event);
          return;
        case DIALOGUE_LINE:
          t.onDialogueLine(cast event);
          return;
        case DIALOGUE_COMPLETE_LINE:
          t.onDialogueCompleteLine(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (DIALOGUE_EVENTS.contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, ICutsceneScriptedClass))
    {
      var t:ICutsceneScriptedClass = cast(target, ICutsceneScriptedClass);
      switch (event.type)
      {
        case CUTSCENE_START:
          t.onCutsceneStart(cast event);
          return;
        case CUTSCENE_NEXT:
          t.onCutsceneNext(cast event);
          return;
        case CUTSCENE_PAUSE:
          t.onCutscenePause(cast event);
          return;
        case CUTSCENE_RESUME:
          t.onCutsceneResume(cast event);
          return;
        case CUTSCENE_SKIP:
          t.onCutsceneSkip(cast event);
          return;
        case CUTSCENE_RESTART:
          t.onCutsceneRestart(cast event);
          return;
        case CUTSCENE_END:
          t.onCutsceneEnd(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (CUTSCENE_EVENTS.contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, ICutsceneQueueScriptedClass))
    {
      var t:ICutsceneQueueScriptedClass = cast(target, ICutsceneQueueScriptedClass);
      switch (event.type)
      {
        case CUTSCENE_QUEUE_START:
          t.onCutsceneQueueStart(cast event);
          return;
        case CUTSCENE_QUEUE_CYCLE:
          t.onCutsceneQueueCycled(cast event);
          return;
        case CUTSCENE_QUEUE_END:
          t.onCutsceneQueueEnd(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (CUTSCENE_QUEUE_EVENTS.contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, INoteScriptedClass))
    {
      var t:INoteScriptedClass = cast(target, INoteScriptedClass);
      switch (event.type)
      {
        case NOTE_INCOMING:
          t.onNoteIncoming(cast event);
          return;
        case NOTE_HIT:
          t.onNoteHit(cast event);
          return;
        case NOTE_MISS:
          t.onNoteMiss(cast event);
          return;
        case NOTE_HOLD_HIT:
          t.onNoteHoldHit(cast event);
          return;
        case NOTE_HOLD_DROP:
          t.onNoteHoldDrop(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (NOTE_EVENTS.contains(event.type)) return;
    }

    if (Std.isOfType(target, IBPMSyncedScriptedClass))
    {
      var t:IBPMSyncedScriptedClass = cast(target, IBPMSyncedScriptedClass);
      switch (event.type)
      {
        case SONG_BEAT_HIT:
          t.onBeatHit(cast event);
          return;
        case SONG_STEP_HIT:
          t.onStepHit(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if (RHYTHM_EVENTS.contains(event.type)) return;
    }

    if (Std.isOfType(target, IPlayStateScriptedClass))
    {
      var t:IPlayStateScriptedClass = cast(target, IPlayStateScriptedClass);
      switch (event.type)
      {
        case NOTE_GHOST_MISS:
          t.onNoteGhostMiss(cast event);
          return;
        case SONG_START:
          t.onSongStart(event);
          return;
        case SONG_END:
          t.onSongEnd(event);
          return;
        case SONG_RETRY:
          t.onSongRetry(cast event);
          return;
        case GAME_OVER:
          t.onGameOver(event);
          return;
        case PAUSE:
          t.onPause(cast event);
          return;
        case RESUME:
          t.onResume(event);
          return;
        case SONG_EVENT:
          t.onSongEvent(cast event);
          return;
        case CUSTOM_EVENT:
          t.onCustomEvent(cast event);
          return;
        case COUNTDOWN_START:
          t.onCountdownStart(cast event);
          return;
        case COUNTDOWN_STEP:
          t.onCountdownStep(cast event);
          return;
        case COUNTDOWN_END:
          t.onCountdownEnd(cast event);
          return;
        case SONG_LOADED:
          t.onSongLoaded(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if ([
        ScriptEventType.NOTE_GHOST_MISS,
        ScriptEventType.SONG_START,
        ScriptEventType.SONG_END,
        ScriptEventType.SONG_RETRY,
        ScriptEventType.GAME_OVER,
        ScriptEventType.PAUSE,
        ScriptEventType.RESUME,
        ScriptEventType.SONG_EVENT,
        ScriptEventType.CUSTOM_EVENT,
        ScriptEventType.COUNTDOWN_START,
        ScriptEventType.COUNTDOWN_STEP,
        ScriptEventType.COUNTDOWN_END,
        ScriptEventType.SONG_LOADED
      ].contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, IStateChangingScriptedClass))
    {
      var t = cast(target, IStateChangingScriptedClass);
      switch (event.type)
      {
        case STATE_CHANGE_BEGIN:
          t.onStateChangeBegin(cast event);
          return;
        case STATE_CHANGE_END:
          t.onStateChangeEnd(cast event);
          return;
        case SUBSTATE_OPEN_BEGIN:
          t.onSubStateOpenBegin(cast event);
          return;
        case SUBSTATE_OPEN_END:
          t.onSubStateOpenEnd(cast event);
          return;
        case SUBSTATE_CLOSE_BEGIN:
          t.onSubStateCloseBegin(cast event);
          return;
        case SUBSTATE_CLOSE_END:
          t.onSubStateCloseEnd(cast event);
          return;
        case FOCUS_LOST:
          t.onFocusLost(cast event);
          return;
        case FOCUS_GAINED:
          t.onFocusGained(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if ([
        ScriptEventType.STATE_CHANGE_BEGIN,
        ScriptEventType.STATE_CHANGE_END,
        ScriptEventType.SUBSTATE_OPEN_BEGIN,
        ScriptEventType.SUBSTATE_OPEN_END,
        ScriptEventType.SUBSTATE_CLOSE_BEGIN,
        ScriptEventType.SUBSTATE_CLOSE_END,
        ScriptEventType.FOCUS_LOST,
        ScriptEventType.FOCUS_GAINED
      ].contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, IFreeplayScriptedClass))
    {
      var t:IFreeplayScriptedClass = cast target;
      switch (event.type)
      {
        case CAPSULE_SELECTED:
          t.onCapsuleSelected(cast event);
          return;
        case DIFFICULTY_SWITCH:
          t.onDifficultySwitch(cast event);
          return;
        case SONG_SELECTED:
          t.onSongSelected(cast event);
          return;
        case FREEPLAY_INTRO:
          t.onFreeplayIntroDone(cast event);
          return;
        case FREEPLAY_OUTRO:
          t.onFreeplayOutro(cast event);
          return;
        case FREEPLAY_CLOSE:
          t.onFreeplayClose(cast event);
          return;
        case FREEPLAY_NEW_RANK:
          t.onCapsuleNewRank(cast event);
          return;
        case FREEPLAY_RANK_SLAM:
          t.onRankSlam(cast event);
          return;
        case FREEPLAY_CAPSULE_SLAM:
          t.onCapsuleSlam(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if ([
        ScriptEventType.CAPSULE_SELECTED,
        ScriptEventType.DIFFICULTY_SWITCH,
        ScriptEventType.SONG_SELECTED,
        ScriptEventType.FREEPLAY_INTRO,
        ScriptEventType.FREEPLAY_OUTRO,
        ScriptEventType.FREEPLAY_CLOSE,
        ScriptEventType.FREEPLAY_NEW_RANK,
        ScriptEventType.FREEPLAY_RANK_SLAM,
        ScriptEventType.FREEPLAY_CAPSULE_SLAM
      ].contains(event.type))
      {
        return;
      }
    }

    if (Std.isOfType(target, ICharacterSelectScriptedClass))
    {
      var t:ICharacterSelectScriptedClass = cast target;
      switch (event.type)
      {
        case CHARACTER_SELECTED:
          t.onCharacterSelect(cast event);
          return;
        case CHARACTER_DESELECTED:
          t.onCharacterDeselect(cast event);
          return;
        case CHARACTER_CONFIRMED:
          t.onCharacterConfirm(cast event);
          return;
        default: // Continue;
      }
    }
    else
    {
      // If the target doesn't support the event, stop trying to dispatch.
      if ([
        ScriptEventType.CHARACTER_SELECTED,
        ScriptEventType.CHARACTER_DESELECTED,
        ScriptEventType.CHARACTER_CONFIRMED
      ].contains(event.type))
      {
        return;
      }
    }

    // If we reach this line, it means a script event was dispatched while not being properly handled.
    // Throw an error so we know to add additional fallbacks.
    throw new UnhandledEventError(event.type);
  }

  /**
   * Invoke the given event hook on all given scripted classes.
   *
   * @param targets The target classes to call script hooks on.
   * @param event The event, which determines the script hook to call and provides parameters for it.
   */
  public static function callEventOnAllTargets(targets:Iterator<IScriptedClass>,
    event:ScriptEvent):Void
  {
    if (targets == null || event == null) return;

    if (Std.isOfType(targets, Array))
    {
      var t = cast(targets, Array<Dynamic>);
      if (t.length == 0) return;
    }

    for (target in targets)
    {
      var t:IScriptedClass = cast target;
      if (t == null) continue;

      callEvent(t, event);

      // If one target says to stop propagation, stop.
      if (!event.shouldPropagate)
      {
        return;
      }
    }
  }
}

/**
 * Thrown when the dispatcher has no case for an event, which is a bug in the game and not in a script.
 */
private class UnhandledEventError
{
  public final type:ScriptEventType;

  public function new(type:ScriptEventType)
  {
    this.type = type;
  }
}
