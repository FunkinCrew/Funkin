package funkin.modding;

import funkin.modding.events.ScriptEvent;

/**
 * Defines a set of callbacks available to all scripted classes.
 *
 * Includes events handling basic life cycle relevant to all scripted classes.
 */
interface IScriptedClass
{
  public function onScriptEvent(event:ScriptEvent):Void;
  public function onCreate(event:ScriptEvent):Void;
  public function onDestroy(event:ScriptEvent):Void;
  public function onUpdate(event:UpdateScriptEvent):Void;
  public function onCustom(event:CustomScriptEvent):Void;
}

/**
 * Defines an element which can receive script events and propagate them to its children,
 * generally the current state.
 */
interface IEventHandler
{
  /**
   * Propagate a script event to this handler's children.
   *
   * @param event The script event to propagate.
   * @param finish If `true`, the event will automatically be marked as not in use once dispatched to all relevant children.
   *   Keep this `true` by default to allow event objects to be reused, optimizing memory usage.
   *   Set to `false` if you plan to perform other operations on the event before freeing it.
   */
  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void;
}

/**
 * Defines a set of callbacks available to scripted classes which can follow the game between states.
 */
interface IStateChangingScriptedClass extends IScriptedClass
{
  public function onStateChangeBegin(event:StateChangeScriptEvent):Void;
  public function onStateChangeEnd(event:StateChangeScriptEvent):Void;
  public function onSubStateOpenBegin(event:SubStateScriptEvent):Void;
  public function onSubStateOpenEnd(event:SubStateScriptEvent):Void;
  public function onSubStateCloseBegin(event:SubStateScriptEvent):Void;
  public function onSubStateCloseEnd(event:SubStateScriptEvent):Void;
  public function onFocusLost(event:FocusScriptEvent):Void;
  public function onFocusGained(event:FocusScriptEvent):Void;
}

/**
 * Defines a set of callbacks available to scripted classes which can be added to the current state.
 * Generally requires the class to be an instance of FlxBasic.
 */
interface IStateStageProp extends IScriptedClass
{
  /**
   * Called when the relevant element is added to the game state.
   */
  public function onAdd(event:ScriptEvent):Void;
}

/**
 * Defines a set of callbacks available to scripted classes which represent notes.
 */
interface INoteScriptedClass extends IScriptedClass
{
  /**
   * Called when a note enters the field of view and approaches the strumline.
   */
  public function onNoteIncoming(event:NoteScriptEvent):Void;

  /**
   * Called when EITHER player hits a note.
   * Query the note attached to the event to determine if it was hit by the player or CPU.
   */
  public function onNoteHit(event:HitNoteScriptEvent):Void;

  /**
   * Called when EITHER player (usually the player) misses a note.
   */
  public function onNoteMiss(event:NoteScriptEvent):Void;

  /**
   * Called when either player holds a note.
   */
  public function onNoteHoldHit(event:HoldNoteScriptEvent):Void;

  /**
   * Called when EITHER player (usually the player) drops a hold note.
   */
  public function onNoteHoldDrop(event:HoldNoteScriptEvent):Void;
}

/**
 * Defines a set of callbacks available to scripted classes which represent sprites synced with the BPM.
 */
interface IBPMSyncedScriptedClass extends IScriptedClass
{
  /**
   * Called once every step of the song.
   */
  public function onStepHit(event:SongTimeScriptEvent):Void;

  /**
   * Called once every beat of the song.
   */
  public function onBeatHit(event:SongTimeScriptEvent):Void;
}

/**
 * Developer note:
 *
 * I previously considered adding events for onKeyDown, onKeyUp, mouse events, etc.
 * However, I realized that you can simply call something like the following within a module:
 * `FlxG.state.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);`
 * This is more efficient than adding an entire event handler for every key press.
 *
 * -Eric
 */
/**
 * Defines a set of callbacks available to scripted classes that involve the lifecycle of the Play State.
 */
interface IPlayStateScriptedClass extends INoteScriptedClass extends IBPMSyncedScriptedClass
{
  /**
   * Called when the game is paused.
   * Has properties to set whether the pause easter egg will happen,
   * and can be cancelled by scripts.
   */
  public function onPause(event:PauseScriptEvent):Void;

  /**
   * Called when the game is unpaused.
   */
  public function onResume(event:ScriptEvent):Void;

  /**
   * Called when the song has been parsed, before notes have been placed.
   * Use this to mutate the chart.
   */
  public function onSongLoaded(event:SongLoadScriptEvent):Void;

  /**
   * Called when the song starts (conductor time is 0 seconds).
   */
  public function onSongStart(event:ScriptEvent):Void;

  /**
   * Called when the song ends and the song is about to be unloaded.
   */
  public function onSongEnd(event:ScriptEvent):Void;

  /**
   * Called as the player runs out of health just before the game over substate is entered.
   */
  public function onGameOver(event:ScriptEvent):Void;

  /**
   * Called when the player restarts the song, either via pause menu or restarting after a game over.
   */
  public function onSongRetry(event:SongRetryEvent):Void;

  /**
   * Called when the player presses a key when no note is on the strumline.
   */
  public function onNoteGhostMiss(event:GhostMissNoteScriptEvent):Void;

  /**
   * Called when the song reaches an event.
   */
  public function onSongEvent(event:SongEventScriptEvent):Void;

  /**
   * Called every frame while a Custom Event runs, from 0% to 100%.
   */
  public function onCustomEvent(event:CustomEventScriptEvent):Void;

  /**
   * Called when the countdown of the song starts.
   */
  public function onCountdownStart(event:CountdownScriptEvent):Void;

  /**
   * Called when the a part of the countdown happens.
   */
  public function onCountdownStep(event:CountdownScriptEvent):Void;

  /**
   * Called when the countdown of the song ends.
   */
  public function onCountdownEnd(event:CountdownScriptEvent):Void;
}

/**
 * Defines a set of callbacks activated in Freeplay.
 */
interface IFreeplayScriptedClass extends IScriptedClass
{
  /**
   * Called when a capsule is selected.
   */
  public function onCapsuleSelected(event:CapsuleScriptEvent):Void;

  /**
   * Called when the current difficulty is changed.
   */
  public function onDifficultySwitch(event:CapsuleScriptEvent):Void;

  /**
   * Called when a song is selected.
   */
  public function onSongSelected(event:CapsuleScriptEvent):Void;

  /**
   * Called when the intro for Freeplay finishes.
   */
  public function onFreeplayIntroDone(event:FreeplayScriptEvent):Void;

  /**
   * Called when the Freeplay outro begins.
   */
  public function onFreeplayOutro(event:FreeplayScriptEvent):Void;

  /**
   * Called when Freeplay is closed.
   */
  public function onFreeplayClose(event:FreeplayScriptEvent):Void;

  /**
   * Called when a capsule receives a new rank.
   */
  public function onCapsuleNewRank(event:CapsuleScriptEvent):Void;

  /**
   * Called when the new rank letter slams onto the current freeplay capsule.
   */
  public function onRankSlam(event:CapsuleScriptEvent):Void;

  /**
   * Called when the entire freeplay capsule slams down, after a new rank transition.
   */
  public function onCapsuleSlam(event:CapsuleScriptEvent):Void;
}

/**
 * Defines a set of callbacks activated in Character Select.
 */
interface ICharacterSelectScriptedClass extends IScriptedClass
{
  /**
   * Called when a character is selected.
   */
  public function onCharacterSelect(event:CharacterSelectScriptEvent):Void;

  /**
   * Called when the user presses BACK after confirming a character.
   */
  public function onCharacterDeselect(event:CharacterSelectScriptEvent):Void;

  /**
   * Called when a character has been confirmed.
   */
  public function onCharacterConfirm(event:CharacterSelectScriptEvent):Void;
}

/**
 * Defines a set of callbacks activated during a cutscene.
 */
interface ICutsceneScriptedClass extends IScriptedClass
{
  /**
   * Called as the cutscene starts.
   */
  public function onCutsceneStart(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene gets advanced.
   */
  public function onCutsceneNext(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene pauses.
   */
  public function onCutscenePause(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene resumes.
   */
  public function onCutsceneResume(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene skips.
   */
  public function onCutsceneSkip(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene restarts.
   */
  public function onCutsceneRestart(event:CutsceneScriptEvent):Void;

  /**
   * Called as the cutscene ends.
   */
  public function onCutsceneEnd(event:CutsceneScriptEvent):Void;
}

/**
 * Defines a set of callbacks activated during a cutscene queue.
 */
interface ICutsceneQueueScriptedClass extends IScriptedClass
{
  /**
   * Called as the queue starts.
   */
  public function onCutsceneQueueStart(event:CutsceneQueueScriptEvent):Void;

  /**
   * Called as the queue cycled.
   */
  public function onCutsceneQueueCycled(event:CutsceneQueueScriptEvent):Void;

  /**
   * Called as the queue ends.
   */
  public function onCutsceneQueueEnd(event:CutsceneQueueScriptEvent):Void;
}

/**
 * Defines a set of callbacks activated during a dialogue conversation.
 */
interface IDialogueScriptedClass extends ICutsceneScriptedClass
{
  /**
   * Called as the dialogue text is typing.
   */
  public function onDialogueTypingComplete(event:DialogueScriptEvent):Void;

  /**
   * Called as the dialogue text is typing.
   */
  public function onDialogueTyping(event:DialogueScriptEvent):Void;

  /**
   * Called when the user presses ACCEPT to advance the conversation while it is already advancing.
   */
  public function onDialogueCompleteLine(event:DialogueScriptEvent):Void;

  /**
   * Called when the conversation starts, or when the user presses ACCEPT to advance the conversation.
   */
  public function onDialogueLine(event:DialogueScriptEvent):Void;
}
