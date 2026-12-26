package funkin.play.cutscene;

import flixel.FlxState;
import funkin.play.song.Song;
import funkin.play.cutscene.type.CutsceneType;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;

/**
 * A class for playing cutscenes and queues in `PlayState` specifically.
 */
@:nullSafety
class CutscenePlayer implements IEventHandler
{
  /**
   * Which song states are allowed to be set for autoplay.
   */
  public static final SONG_STATE_WHITELIST:Array<SongState> = [SongState.Starting, SongState.Ending];

  /**
   * Parent state that is used to dispatch events.
   */
  public var parent(get, never):Null<IEventHandler>;

  public function get_parent():Null<IEventHandler>
  {
    if (!Std.isOfType(FlxG.state, IEventHandler))
    {
      return null;
    }

    return cast FlxG.state;
  }

  /**
   * A map of queues that has to be played automatically.
   */
  public var autoPlayQueues:Map<SongState, CutsceneQueue> = [];

  /**
   * Map of statuses of auto play playback.
   * The bool value is whether the queue can play.
   */
  public var autoPlayStatuses:Map<SongState, Bool> = [];

  /**
   * Helper for safe skipping, only queues one singular skip in cases like Pause menu.
   */
  public var skipQueued:Bool = false;

  /**
   * Current cutscene queue.
   */
  public var currentCutsceneQueue:Null<CutsceneQueue>;

  /**
   * Current cutscene thats playing in the current queue.
   */
  public var currentCutscene(get, never):Null<Cutscene>;

  public function get_currentCutscene():Null<Cutscene>
  {
    return currentCutsceneQueue?.currentCutscene;
  }

  /**
   * If a cutscene currently plays.
   */
  public var playing(get, never):Bool;

  public function get_playing():Bool
  {
    return currentCutsceneQueue?.playing ?? false;
  }

  public function new()
  {
    autoPlayQueues = [];
    autoPlayStatuses = [];

    for (songState in SONG_STATE_WHITELIST)
    {
      autoPlayStatuses.set(songState, true);
    }
  }

  /**
   * Set a queue for autoplay.
   * @param queue The queue to be set.
   * @param state A `SongState` that defines in which state the player must play the cutscene.
   */
  public function setAutoPlayQueue(queue:CutsceneQueue, state:SongState):Void
  {
    if (queue == null || !SONG_STATE_WHITELIST.contains(state)) return;

    autoPlayQueues.set(state, queue);
  }

  /**
   * Whether the auto play queue can play.
   * @param state The target `SongState`.
   */
  public function canPlayQueue(state:SongState):Bool
  {
    if (!(autoPlayStatuses.get(state) ?? false)) return false;

    final queue:Null<CutsceneQueue> = autoPlayQueues.get(state);
    return queue != null && queue.hasPlayableCutscenes();
  }

  /**
   * Starts the queue from autoplay based on the song state.
   * @param state The target `SongState` that decides when should it play the queue.
   * @param finishCallback The finish callback that should be fired once this queue ends.
   */
  public function startAutoPlayQueue(state:SongState, ?finishCallback:Void->Void):Void
  {
    if (!canPlayQueue(state) || !SONG_STATE_WHITELIST.contains(state)) return;

    if (currentCutsceneQueue != null && playing)
    {
      currentCutsceneQueue.endQueue();
      currentCutsceneQueue = null;
    }

    final queue:Null<CutsceneQueue> = autoPlayQueues.get(state);

    autoPlayStatuses.set(state, false);

    if (queue == null)
    {
      if (finishCallback != null)
      {
        finishCallback();
      }

      return;
    }

    if (finishCallback == null)
    {
      finishCallback = onCutsceneFinish;
    }

    final userCallback:Void->Void = finishCallback;
    var finished:Bool = false;
    queue.onCutsceneQueueEnded.add(() ->
    {
      if (finished) return;
      finished = true;

      autoPlayStatuses.set(state, false);
      userCallback();
    });

    currentCutsceneQueue = queue;

    queue.startQueue();
  }

  /**
   * Plays a queue you pass..
   * @param queue The target queue that is getting played.
   * @param finishCallback The finish callback that should be fired once this queue ends.
   * @param force If true, it will force stop the current queue if its playing.
   */
  public function playQueue(queue:CutsceneQueue, ?finishCallback:Void->Void, force:Bool = false):Void
  {
    if (queue == null) return;

    if (currentCutsceneQueue != null && playing && force)
    {
      currentCutsceneQueue.endQueue();
      currentCutsceneQueue = null;
    }

    queue.parent = this;

    if (finishCallback == null)
    {
      finishCallback = onCutsceneFinish;
    }

    if (queue == null)
    {
      if (finishCallback != null)
      {
        finishCallback();
      }

      return;
    }

    queue.onCutsceneQueueEnded.add(finishCallback);

    currentCutsceneQueue = queue;

    queue.startQueue();
  }

  /**
   * Play a queue with a single cutscene.
   * @param id ID of the cutscene.
   * @param finishCallback The finish callback that should be fired once this queue ends.
   * @param force If true, it will force stop the current queue if its playing.
   */
  public function playCutscene(id:String, ?finishCallback:Void->Void, force:Bool = false):Void
  {
    if (currentCutsceneQueue != null && force && playing)
    {
      currentCutsceneQueue.endQueue();
      currentCutsceneQueue = null;
    }

    var queue:CutsceneQueue = new CutsceneQueue(id);
    queue.parent = this;
    queue.queueCutscene(id, CutsceneType.CUSTOM);

    if (finishCallback == null)
    {
      finishCallback = onCutsceneFinish;
    }

    queue.onCutsceneQueueEnded.add(finishCallback);

    currentCutsceneQueue = queue;

    queue.startQueue();
  }

  /**
   * Play a queue with a single video cutscene.
   * @param id ID of the video cutscene.
   * @param assetPath Path to the video cutscene.
   * @param finishCallback The finish callback that should be fired once this queue ends.
   * @param force If true, it will force stop the current queue if its playing.
   */
  public function playVideoCutscene(id:String, assetPath:AssetPath, ?finishCallback:Void->Void, force:Bool = false):Void
  {
    if (currentCutsceneQueue != null && force && playing)
    {
      currentCutsceneQueue.endQueue();
      currentCutsceneQueue = null;
    }

    var queue:CutsceneQueue = new CutsceneQueue(id);
    queue.parent = this;
    queue.queueCutscene(id, CutsceneType.VIDEO, {
      videoAsset: assetPath
    });

    if (finishCallback == null)
    {
      finishCallback = onCutsceneFinish;
    }

    queue.onCutsceneQueueEnded.add(finishCallback);

    currentCutsceneQueue = queue;

    queue.startQueue();
  }

  /**
   * Play a queue with a single conversation.
   * @param id ID of the conversation.
   * @param finishCallback The finish callback that should be fired once this queue ends.
   * @param force If true, it will force stop the current queue if its playing.
   */
  public function playConversation(id:String, ?finishCallback:Void->Void, force:Bool = false):Void
  {
    if (currentCutsceneQueue != null && force && playing)
    {
      currentCutsceneQueue.endQueue();
      currentCutsceneQueue = null;
    }

    var queue:CutsceneQueue = new CutsceneQueue(id);
    queue.parent = this;
    queue.queueCutscene(id, CutsceneType.CONVERSATION);

    if (finishCallback == null)
    {
      finishCallback = onCutsceneFinish;
    }

    queue.onCutsceneQueueEnded.add(finishCallback);

    currentCutsceneQueue = queue;

    queue.startQueue();
  }

  /**
   * The default callback used when the cutscene/cutscene queue is finished.
   */
  static function onCutsceneFinish():Void
  {
    if (PlayState.instance == null || PlayState.instance.currentSong == null) return;

    switch (PlayState.instance.currentSong.songState.currentStateId)
    {
      case SongState.Idle:
        PlayState.instance.startCountdown();
      case SongState.Ending:
        PlayState.instance.endSong(true);
      default:
        // Do nothing.
    }
  }

  /**
   * Skips the current cutscene as soon as gameplay is unpaused.
   */
  public function queueSkip():Void
  {
    skipQueued = true;
  }

  /**
   * Runs a queued skip, if there is one. Call this only while the game is NOT paused.
   */
  public function processQueuedSkip():Void
  {
    if (!skipQueued) return;
    skipQueued = false;
    skipCutscene();
  }

  /**
   * Pauses the current cutscene.
   */
  public function pauseCutscene():Void
  {
    currentCutscene?.pauseCutscene();
  }

  /**
   * Resumes the current cutscene.
   */
  public function resumeCutscene():Void
  {
    currentCutscene?.resumeCutscene();
  }

  /**
   * Skips the current cutscene.
   */
  public function skipCutscene():Void
  {
    final queue:Null<CutsceneQueue> = currentCutsceneQueue;
    final cutscene:Null<Cutscene> = currentCutscene;

    if (queue == null || cutscene == null) return;

    cutscene.skipCutscene();

    if (queue.playing)
    {
      queue.endQueue();
    }
  }

  /**
   * Restarts the current cutscene.
   */
  public function restartCutscene():Void
  {
    currentCutscene?.restartCutscene();
  }

  /**
   * Dispatches an event in the current state if possible.
   */
  public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    if (parent != null)
    {
      parent?.dispatchEvent(event, false);

      return;
    }

    callEvent(event);

    if (finish) event.finish();
  }

  /**
   * Calls the events of the cutscene and queue.
   */
  public function callEvent(event:ScriptEvent)
  {
    // First, call the event on the queue.
    ScriptEventDispatcher.callEvent(currentCutsceneQueue, event);

    // Then, call it on the cutscene itself.
    ScriptEventDispatcher.callEvent(currentCutscene, event);
  }
}
