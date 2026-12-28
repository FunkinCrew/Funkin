package funkin.modding.events;

import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongEventData;
import flixel.FlxState;
import flixel.FlxSubState;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.Countdown.CountdownStep;
import funkin.play.cutscene.dialogue.Conversation;
import funkin.play.cutscene.Cutscene;
import funkin.play.cutscene.CutsceneQueue;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.SustainTrail;
import funkin.play.cutscene.dialogue.Conversation;
import funkin.play.Countdown.CountdownStep;
import funkin.play.notes.NoteDirection;
import funkin.ui.freeplay.SongMenuItem;
import funkin.play.scoring.Scoring.ScoringRank;
import openfl.events.KeyboardEvent;

/**
 * This is a base class for all events that are issued to scripted classes.
 * It can be used to identify the type of event called, store data, and cancel event propagation.
 */
@:nullSafety
@:build(funkin.util.macro.ScriptEventPoolMacro.buildPool())
@:autoBuild(funkin.util.macro.ScriptEventPoolMacro.buildPool())
class ScriptEvent
{
  /**
   * If true, the behavior associated with this event can be prevented.
   * For example, cancelling COUNTDOWN_START should prevent the countdown from starting,
   * until another script restarts it, or cancelling NOTE_HIT should cause the note to be missed.
   */
  public var cancelable(default, null):Bool;

  /**
   * The type associated with the event.
   */
  public var type(default, null):ScriptEventType;

  /**
   * Whether the event should continue to be triggered on additional targets.
   */
  public var shouldPropagate(default, null):Bool;

  /**
   * Whether the event has been canceled by one of the scripts that received it.
   */
  public var eventCanceled(default, null):Bool;

  /**
   * Whether the event has been used in the pool.
   * In certain cases, such as when switching states in `onStateChangeBegin`, multiple of the same events would be needed,
   * and this variable signified whether another event instance should be created.
   */
  public var isInUse(default, null):Bool = false;

  public function new(type:ScriptEventType, cancelable:Bool = false):Void
  {
    this.type = type;
    this.cancelable = cancelable;
    this.eventCanceled = false;
    this.shouldPropagate = true;
  }

  /**
   * Call this function on a cancelable event to cancel the associated behavior.
   * For example, cancelling COUNTDOWN_START will prevent the countdown from starting.
   */
  public function cancelEvent():Void
  {
    if (cancelable)
    {
      eventCanceled = true;
    }
  }

  /**
   * Cancel this event.
   * This is an alias for cancelEvent() but I make this typo all the time.
   */
  public function cancel():Void
  {
    cancelEvent();
  }

  /**
   * Call this function to stop any other Scripteds from receiving the event.
   */
  public function stopPropagation():Void
  {
    shouldPropagate = false;
  }

  /**
   * Make this event reusable in the pool.
   */
  public function finish():Void
  {
    isInUse = false;
  }

  public function toString():String
  {
    return 'ScriptEvent(type=$type, cancelable=$cancelable)';
  }
}

/**
 * SPECIFIC EVENTS
 */
/**
 * An event that is fired associated with a specific note.
 */
class NoteScriptEvent extends ScriptEvent
{
  /**
   * The note associated with this event.
   * You cannot replace it, but you can edit it.
   */
  public var note(default, null):NoteSprite;

  /**
   * The combo count as it is with this event.
   * Will be (combo) on miss events and (combo + 1) on hit events (the stored combo count won't update if the event is cancelled).
   */
  public var comboCount(default, null):Int;

  /**
   * Whether to play the record scratch sound (if this event type is `NOTE_MISS`).
   */
  public var playSound(default, default):Bool;

  /**
   * The health gained or lost from this note.
   * This affects both hits and misses. Remember that max health is 2.00.
   */
  public var healthChange:Float;

  public function new(type:ScriptEventType, note:NoteSprite, healthChange:Float, comboCount:Int = 0, cancelable:Bool = false):Void
  {
    super(type, cancelable);
    this.note = note;
    this.comboCount = comboCount;
    this.playSound = true;
    this.healthChange = healthChange;
  }

  override public function toString():String
  {
    return 'NoteScriptEvent(type=' + type + ', cancelable=' + cancelable + ', note=' + note + ', comboCount=' + comboCount + ')';
  }
}

class HitNoteScriptEvent extends NoteScriptEvent
{
  /**
   * The judgement the player received for hitting the note.
   */
  public var judgement:String;

  /**
   * The score the player received for hitting the note.
   */
  public var score:Float;

  /**
   * If the hit causes a combo break.
   */
  public var isComboBreak:Bool = false;

  /**
   * The time difference when the player hit the note
   */
  public var hitDiff:Float = 0;

  /**
   * Whether this note hit causes a note splash to display.
   * Defaults to true only on "sick" notes.
   */
  public var doesNotesplash:Bool = false;

  public function new(note:NoteSprite,
    healthChange:Float,
    score:Float,
    judgement:String,
    isComboBreak:Bool,
    comboCount:Int = 0,
    hitDiff:Float = 0,
    doesNotesplash:Bool = false):Void
  {
    super(NOTE_HIT, note, healthChange, comboCount, true);
    this.score = score;
    this.judgement = judgement;
    this.isComboBreak = isComboBreak;
    this.doesNotesplash = doesNotesplash;
    this.hitDiff = hitDiff;
  }

  override public function toString():String
  {
    return
      'HitNoteScriptEvent(note='
      + note
      + ', comboCount='
      + comboCount
      + ', judgement='
      + judgement
      + ', score='
      + score
      + ', isComboBreak='
      + isComboBreak
      + ', hitDiff='
      + hitDiff
      + ', doesNotesplash='
      + doesNotesplash
      + ')';
  }
}

/**
 * An event that is fired when you press a key with no note present.
 */
class GhostMissNoteScriptEvent extends ScriptEvent
{
  /**
   * The direction that was mistakenly pressed.
   */
  public var dir(default, null):NoteDirection;

  /**
   * Whether there was a note within judgement range when this ghost note was pressed.
   */
  public var hasPossibleNotes(default, null):Bool;

  /**
   * How much health should be lost when this ghost note is pressed.
   * Remember that max health is 2.00.
   */
  public var healthChange(default, default):Float;

  /**
   * How much score should be lost when this ghost note is pressed.
   */
  public var scoreChange(default, default):Float;

  /**
   * Whether to play the record scratch sound.
   */
  public var playSound(default, default):Bool;

  /**
   * Whether to play the miss animation on the player.
   */
  public var playAnim(default, default):Bool;

  public function new(dir:NoteDirection, hasPossibleNotes:Bool, healthChange:Float, scoreChange:Float):Void
  {
    super(NOTE_GHOST_MISS, true);
    this.dir = dir;
    this.hasPossibleNotes = hasPossibleNotes;
    this.healthChange = healthChange;
    this.scoreChange = scoreChange;
    this.playSound = true;
    this.playAnim = true;
  }

  override public function toString():String
  {
    return 'GhostMissNoteScriptEvent(dir=' + dir + ', hasPossibleNotes=' + hasPossibleNotes + ')';
  }
}

class HoldNoteScriptEvent extends NoteScriptEvent
{
  /**
   * The hold note that was hit (or dropped).
   */
  public var holdNote:SustainTrail;

  /**
   * The score the player received for hitting the note.
   */
  public var score:Float;

  /**
   * If the hit causes a combo break.
   */
  public var isComboBreak:Bool = false;

  /**
   * The time difference when the player hit the note
   */
  public var hitDiff:Float = 0;

  /**
   * Whether this note hit causes a note splash to display.
   * Defaults to true only on "sick" notes.
   */
  public var doesNotesplash:Bool = false;

  public function new(type:ScriptEventType,
    holdNote:SustainTrail,
    healthChange:Float,
    score:Float,
    isComboBreak:Bool,
    comboCount:Int = 0,
    cancelable:Bool = false):Void
  {
    super(type, null, healthChange, comboCount, true);
    this.holdNote = holdNote;
    this.score = score;
    this.isComboBreak = isComboBreak;
  }

  override public function toString():String
  {
    return 'HoldNoteScriptEvent(type=$type, holdNote=$holdNote, healthChange=$healthChange, score=$score, isComboBreak=$isComboBreak, cancelable=$cancelable)';
  }
}

/**
 * An event that is fired when the song reaches an event.
 */
class SongEventScriptEvent extends ScriptEvent
{
  /**
   * The note associated with this event.
   * You cannot replace it, but you can edit it.
   */
  public var eventData(default, null):funkin.data.song.SongData.SongEventData;

  public function new(eventData:funkin.data.song.SongData.SongEventData):Void
  {
    super(SONG_EVENT, true);
    this.eventData = eventData;
  }

  override public function toString():String
  {
    return 'SongEventScriptEvent(event=' + eventData + ')';
  }
}

/**
 * A custom event that gives a progress value.
 */
class CustomEventScriptEvent extends ScriptEvent
{
  public var eventData(default, null):funkin.data.song.SongData.SongEventData;
  public var name(default, null):String;
  public var progress(default, null):Float;
  public var eased(default, null):Float;
  public var elapsedMs(default, null):Float;
  public var durationMs(default, null):Float;

  /**
   * At 0%.
   */
  public var isFirst(default, null):Bool;

  /**
   * At 100%.
   */
  public var isLast(default, null):Bool;

  public var isReplay(default, null):Bool;

  public function new(eventData:funkin.data.song.SongData.SongEventData,
    progress:Float,
    eased:Float,
    elapsedMs:Float,
    durationMs:Float,
    isFirst:Bool,
    isLast:Bool,
    isReplay:Bool):Void
  {
    super(CUSTOM_EVENT, false);
    this.eventData = eventData;
    this.name = funkin.play.event.CustomSongEvent.nameOf(eventData);
    this.progress = progress;
    this.eased = eased;
    this.elapsedMs = elapsedMs;
    this.durationMs = durationMs;
    this.isFirst = isFirst;
    this.isLast = isLast;
    this.isReplay = isReplay;
  }

  public function ease(value:Float):Float
  {
    return funkin.play.event.CustomSongEvent.easeOf(eventData)(Math.min(1, Math.max(0, value)));
  }

  public function seekAnimation(sprite:Null<flixel.FlxSprite>):Bool
  {
    var anim:Null<flixel.animation.FlxAnimation> = sprite?.animation?.curAnim;
    if (anim == null || anim.numFrames <= 0) return false;
    var frame:Int = Std.int(elapsedMs / 1000 * anim.frameRate);
    if (!anim.looped && frame >= anim.numFrames)
    {
      anim.finish();
      return true;
    }
    anim.curFrame = anim.looped ? frame % anim.numFrames : frame;
    return false;
  }

  override public function toString():String
  {
    return 'CustomEventScriptEvent(name=$name, progress=$progress, replay=$isReplay)';
  }
}

/**
 * An event that is fired during the update loop.
 */
class UpdateScriptEvent extends ScriptEvent
{
  /**
   * The note associated with this event.
   * You cannot replace it, but you can edit it.
   */
  public var elapsed(default, null):Float;

  public function new(elapsed:Float):Void
  {
    super(UPDATE, false);
    this.elapsed = elapsed;
  }

  override public function toString():String
  {
    return 'UpdateScriptEvent(elapsed=$elapsed)';
  }
}

/**
 * An event that is fired regularly during the song.
 * May be on beat or on step.
 */
class SongTimeScriptEvent extends ScriptEvent
{
  /**
   * The current beat of the song.
   */
  public var beat(default, null):Int;

  /**
   * The current step of the song.
   */
  public var step(default, null):Int;

  public function new(type:ScriptEventType, beat:Int, step:Int):Void
  {
    super(type, true);
    this.beat = beat;
    this.step = step;
  }

  override public function toString():String
  {
    return 'SongTimeScriptEvent(type=' + type + ', beat=' + beat + ', step=' + step + ')';
  }
}

/**
 * An event that is fired regularly during the song.
 * May be on beat or on step.
 */
class CountdownScriptEvent extends ScriptEvent
{
  /**
   * The current step of the countdown.
   */
  public var step(default, null):CountdownStep;

  public function new(type:ScriptEventType, step:CountdownStep, cancelable:Bool = true):Void
  {
    super(type, cancelable);
    this.step = step;
  }

  override public function toString():String
  {
    return 'CountdownScriptEvent(type=' + type + ', step=' + step + ')';
  }
}

/**
 * An event that is fired during a dialogue.
 */
class DialogueScriptEvent extends ScriptEvent
{
  /**
   * The dialogue being referenced by the event.
   */
  public var conversation(default, null):Conversation;

  public var typing(default, null):Bool;

  public function new(type:ScriptEventType, conversation:Conversation, typing:Bool = false, cancelable:Bool = true):Void
  {
    super(type, cancelable);
    this.conversation = conversation;
    this.typing = typing;
  }

  override public function toString():String
  {
    return 'DialogueScriptEvent(type=$type, conversation=$conversation, typing=$typing)';
  }
}

/**
 * An event that is fired during a cutscene.
 */
class CutsceneScriptEvent extends ScriptEvent
{
  /**
   * The cutscene being referenced by the event.
   */
  public var cutscene(default, null):Cutscene;

  public function new(type:ScriptEventType, cutscene:Cutscene, cancelable:Bool = true):Void
  {
    super(type, cancelable);
    this.cutscene = cutscene;
  }

  override public function toString():String
  {
    return 'CutsceneScriptEvent(type=$type, cutscene=$cutscene)';
  }
}

/**
 * An event that is fired during a cutscene queue.
 */
class CutsceneQueueScriptEvent extends ScriptEvent
{
  /**
   * The queue being referenced by the event.
   */
  public var queue(default, null):CutsceneQueue;

  public function new(type:ScriptEventType, queue:CutsceneQueue, cancelable:Bool = true):Void
  {
    super(type, cancelable);
    this.queue = queue;
  }

  override public function toString():String
  {
    return 'CutsceneQueueScriptEvent(type=$type, cutscene=$queue)';
  }
}

/**
 * An event that is fired when the player presses a key.
 */
class KeyboardInputScriptEvent extends ScriptEvent
{
  /**
   * The associated keyboard event.
   */
  public var keyEvent(default, null):KeyboardEvent;

  public function new(type:ScriptEventType, keyEvent:KeyboardEvent):Void
  {
    super(type, false);
    this.keyEvent = keyEvent;
  }

  override public function toString():String
  {
    return 'KeyboardInputScriptEvent(type=' + type + ', event=' + keyEvent + ')';
  }
}

/**
 * An event that is fired once the song's chart has been parsed.
 *
 * The event data includes the song's full note data and event data, which lets you modify it if you like.
 * Override `onSongLoad(event:SongLoadScriptEvent)` on a song/character/stage/module to use it.
 */
class SongLoadScriptEvent extends ScriptEvent
{
  /**
   * The note data for the song that just loaded.
   * Modifying this will carry over to the song, so feel free to edit it
   * (to easily mirror a chart, randomize it, add/remove notes, etc.)
   */
  public var notes(default, set):Array<SongNoteData>;

  /**
   * The event data for the song that just loaded.
   * Modifying this will carry over to the song, so feel free to edit it
   * (add/remove events, modify event data, etc.)
   */
  public var events(default, set):Array<SongEventData>;

  /**
   * The ID of the song that just loaded.
   */
  public var id(default, null):String;

  /**
   * The difficulty of the song that just loaded.
   */
  public var difficulty(default, null):String;

  function set_notes(notes:Array<SongNoteData>):Array<SongNoteData>
  {
    this.notes = notes;
    return this.notes;
  }

  function set_events(events:Array<SongEventData>):Array<SongEventData>
  {
    this.events = events;
    return this.events;
  }

  public function new(id:String, difficulty:String, notes:Array<SongNoteData>, events:Array<SongEventData>):Void
  {
    super(SONG_LOADED, false);
    this.id = id;
    this.difficulty = difficulty;
    this.notes = notes;
    this.events = events;
  }

  override public function toString():String
  {
    var noteStr = notes == null ? 'null' : 'Array(' + notes.length + ')';
    var eventStr = events == null ? 'null' : 'Array(' + events.length + ')';
    return 'SongLoadScriptEvent(notes=$noteStr, events=$eventStr, id=$id, difficulty=$difficulty)';
  }
}

/**
 * An event that is fired when the player retries the song.
 */
class SongRetryEvent extends ScriptEvent
{
  /**
   * The new difficulty of the song.
   */
  public var difficulty(default, null):String;

  public function new(difficulty:String):Void
  {
    super(SONG_RETRY, false);
    this.difficulty = difficulty;
  }

  override public function toString():String
  {
    return 'SongRetryEvent(difficulty=$difficulty)';
  }
}

/**
 * An event that is fired when moving out of or into an FlxState.
 */
class StateChangeScriptEvent extends ScriptEvent
{
  /**
   * The state the game is moving into.
   */
  public var targetState(default, null):FlxState;

  public function new(type:ScriptEventType, targetState:FlxState, cancelable:Bool = false):Void
  {
    super(type, cancelable);
    this.targetState = targetState;
  }

  override public function toString():String
  {
    return 'StateChangeScriptEvent(type=' + type + ', targetState=' + targetState + ')';
  }
}

/**
 * An event that is fired when the game loses or gains focus.
 */
class FocusScriptEvent extends ScriptEvent
{
  public function new(type:ScriptEventType):Void
  {
    super(type, false);
  }

  override public function toString():String
  {
    return 'FocusScriptEvent(type=' + type + ')';
  }
}

/**
 * An event that is fired when a capsule is selected.
 */
class CapsuleScriptEvent extends ScriptEvent
{
  /**
   * The capsule that was selected.
   */
  public var capsule(default, null):SongMenuItem;

  /**
   * The difficulty ID of the selected song.
   */
  public var difficultyId(default, null):String;

  /**
   * The variation ID of the selected song.
   */
  public var variationId(default, null):String;

  /**
   * The rank achieved on the selected song.
   */
  public var rank(default, null):ScoringRank;

  public function new(type:ScriptEventType, capsule:SongMenuItem, difficultyId:String, variationId:String, ?rank:ScoringRank):Void
  {
    super(type, false);
    this.capsule = capsule;
    this.difficultyId = difficultyId;
    this.variationId = variationId;
    this.rank = rank;
  }

  override public function toString():String
  {
    var songName = this.capsule.freeplayData?.fullSongName ?? 'Random';
    return 'CapsuleScriptEvent(type=$type, capsule=$songName)';
  }
}

/**
 * An event that is fired when Freeplay is entered or exited.
 */
class FreeplayScriptEvent extends ScriptEvent
{
  public function new(type:ScriptEventType):Void
  {
    super(type, false);
  }

  override public function toString():String
  {
    return 'FreeplayScriptEvent(type=' + type + ')';
  }
}

/**
 * An event that is fired when a character is selected or deselected.
 */
class CharacterSelectScriptEvent extends ScriptEvent
{
  /**
   * The character ID of the selected character.
   */
  public var characterId(default, null):String;

  public function new(type:ScriptEventType, characterId:String):Void
  {
    super(type, false);
    this.characterId = characterId;
  }

  override public function toString():String
  {
    return 'CharacterSelectScriptEvent(type=' + type + ')';
  }
}

/**
 * An event that is fired when moving out of or into an FlxSubState.
 */
class SubStateScriptEvent extends ScriptEvent
{
  /**
   * The state the game is moving into.
   */
  public var targetState(default, null):FlxSubState;

  public function new(type:ScriptEventType, targetState:FlxSubState, cancelable:Bool = false):Void
  {
    super(type, cancelable);
    this.targetState = targetState;
  }

  override public function toString():String
  {
    return 'SubStateScriptEvent(type=' + type + ', targetState=' + targetState + ')';
  }
}

/**
 * An event which is called when the player attempts to pause the game.
 */
class PauseScriptEvent extends ScriptEvent
{
  /**
   * Whether to use the Gitaroo Man pause.
   */
  public var gitaroo(default, default):Bool;

  public function new(gitaroo:Bool):Void
  {
    super(PAUSE, true);
    this.gitaroo = gitaroo;
  }
}

/**
 * A customizable event for modding.
 */
class CustomScriptEvent extends ScriptEvent
{
  /**
   * The ID for this custom script event.
   */
  public var id(default, null):String;

  /**
   * Data for this custom script event.
   */
  public var data(default, default):Map<String, Dynamic>;

  public function new(id:String, cancelable:Bool = true):Void
  {
    super(CUSTOM, cancelable);

    this.id = id;
    this.data = [];
  }

  override public function toString():String
  {
    return 'CustomScriptEvent(id=' + id + ', data=Map(' + data.size() + ' keys), cancelable=' + cancelable + ')';
  }
}
