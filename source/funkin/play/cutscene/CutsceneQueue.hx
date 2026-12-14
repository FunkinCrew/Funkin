package funkin.play.cutscene;

import flixel.FlxCamera;
import flixel.util.FlxSignal;
import flixel.util.FlxDestroyUtil;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.IScriptedClass.ICutsceneQueueScriptedClass;
import funkin.modding.IScriptedClass.IEventHandler;
import funkin.data.dialogue.ConversationRegistry;
import funkin.play.cutscene.type.CutsceneType;

typedef QueueCutsceneParams =
{
  /**
   * Whether the cutscene must play in story mode only.
   */
  @:optional
  public var storyOnly:Bool;

  /**
   * Whether the cutscene must play in story mode only.
   */
  @:optional
  public var allowInCharting:Bool;

  /**
   * The asset path to a video for the cutscene.
   * Only for cutscenes with a `VIDEO` type.
   */
  @:optional
  public var videoAsset:AssetPath;
}

@:nullSafety
class CutsceneQueue implements ICutsceneQueueScriptedClass implements IEventHandler
{
  /**
   * ID of the queue.
   */
  public var id:String;

  /**
   * A list of cutscenes in needed order.
   */
  public var cutsceneList:Array<Cutscene> = [];

  /**
   * A cutscene that is currently playing.
   */
  public var currentCutscene(get, never):Cutscene;

  public function get_currentCutscene():Cutscene
  {
    return cutsceneList[currentCutsceneIndex];
  }

  /**
   * Whether the cutscene queue is playing.
   */
  public var playing:Bool = false;

  /**
   * Whether `endQueue` already ran, guards against double ending.
   */
  var ended:Bool = false;

  /**
   * Index of the currently played cutscene.
   */
  public var currentCutsceneIndex:Int = -1;

  /**
   * Called when the queue started.
   */
  public var onCutsceneQueueStarted:FlxSignal = new FlxSignal();

  /**
   * Called when the queue proceeds to a next cutscene.
   */
  public var onCutsceneQueueCycle:FlxSignal = new FlxSignal();

  /**
   * Called when the queue is ended.
   */
  public var onCutsceneQueueEnded:FlxSignal = new FlxSignal();

  /**
   * Produce a list of all the AssetPaths that this substate depends on to load.
   * This is used to ensure those assets are properly cached during the preceding loading screen.
   *
   * @param type The type of AssetPath to return a list of paths for.
   * @param cutsceneId The id of the cutscene script/entry to fetch the function from.
   * @param cutsceneType Type of the cutscene.
   * @return A list of AssetPaths of that type that the substate will use.
   */
  public static function queryAssets(type:AssetType,
    cutsceneId:String,
    cutsceneType:CutsceneType = CutsceneType.CUSTOM):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];

    switch (cutsceneType)
    {
      case CutsceneType.CUSTOM:
        results = Cutscene.queryAssets(cutsceneId, type);
      case CutsceneType.VIDEO:
        // nothing yet.
      case CutsceneType.CONVERSATION:
        results = ConversationRegistry.instance.queryAssets(type, cutsceneId);
    }

    return results;
  }

  public function new(id:String)
  {
    this.id = id;

    playing = false;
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
    return PlayState.instance != null && PlayState.instance.cutscenePlayer.currentCutscene == currentCutscene;
  }

  /**
   * Queue the cutscene
   */
  public function queueCutscene(id:String,
    cutsceneType:CutsceneType = CutsceneType.CUSTOM,
    ?params:QueueCutsceneParams):Void
  {
    var cutscene:Null<Cutscene>;

    switch (cutsceneType)
    {
      case CutsceneType.CUSTOM:
        final cutsceneClass:Null<String> = Cutscene.getScriptedCutsceneClass(id);
        cutscene = Cutscene.getScriptedCutscene(cutsceneClass);
      case CutsceneType.VIDEO:
        final videoAsset:Null<AssetPath> = params?.videoAsset;
        if (videoAsset == null)
        {
          throw 'Cutscene Queue: Video asset is null.';
        }

        cutscene = new VideoCutscene(id, videoAsset);
      case CutsceneType.CONVERSATION:
        cutscene = ConversationRegistry.instance.fetchEntry(id);
    }

    if (cutscene == null)
    {
      throw 'Cutscene Queue: Could not queue cutscene with id $id';
    }

    cutscene.storyOnly = params?.storyOnly ?? true;
    cutscene.allowInCharting = params?.allowInCharting ?? false;

    cutsceneList.push(cutscene);
  }

  /**
   * Starts the queue.
   */
  public function startQueue():Void
  {
    var event:CutsceneQueueScriptEvent = CutsceneQueueScriptEvent.get(CUTSCENE_QUEUE_START, this, true);
    dispatchEvent(event);
  }

  /**
   * Cycles the queue.
   */
  public function cycleQueue():Void
  {
    var event:CutsceneQueueScriptEvent = CutsceneQueueScriptEvent.get(CUTSCENE_QUEUE_CYCLE, this, true);
    dispatchEvent(event);
  }

  /**
   * Ends the queue.
   */
  public function endQueue():Void
  {
    var event:CutsceneQueueScriptEvent = CutsceneQueueScriptEvent.get(CUTSCENE_QUEUE_END, this, true);
    dispatchEvent(event);
  }

  function playCurrentCutscene():Void
  {
    if (PlayState.instance == null) return;

    final nextCutscene:Cutscene = cutsceneList[currentCutsceneIndex];

    if (nextCutscene == null || !nextCutscene.mayPlayCutscene())
    {
      cycleQueue();

      return;
    }

    if (nextCutscene.getType() != CutsceneType.CUSTOM && PlayState.instance != null)
    {
      var targetCamera:FlxCamera = PlayState.instance.camCutscene;
      if (targetCamera != null)
      {
        nextCutscene.cameras = [targetCamera];
      }
    }

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(nextCutscene, event);
    event.finish();

    nextCutscene.onCutsceneEnded.add(cycleQueue);
    nextCutscene.zIndex = 1000;
    PlayState.instance.add(nextCutscene);
    PlayState.instance.refresh();

    nextCutscene.startCutscene();
  }

  public function hasPlayableCutscenes():Bool
  {
    for (cutscene in cutsceneList)
    {
      if (cutscene != null && cutscene.mayPlayCutscene()) return true;
    }
    return false;
  }

  public function onCutsceneQueueStart(event:CutsceneQueueScriptEvent):Void
  {
    if (event.eventCanceled || cutsceneList.length == 0) return;

    final player:Null<CutscenePlayer> = PlayState.instance?.cutscenePlayer;
    if (player != null && player.currentCutsceneQueue != this)
    {
      player.currentCutsceneQueue = this;
    }

    PlayState.instance?.gameplayState.enterCutscene();

    playing = true;
    ended = false;

    onCutsceneQueueStarted.dispatch();

    currentCutsceneIndex = 0;

    playCurrentCutscene();
  }

  /**
   * Gets called when the current cutscene has ended.
   */
  public function onCutsceneQueueCycled(event:CutsceneQueueScriptEvent):Void
  {
    if (event.eventCanceled) return;

    if (ended) return;

    PlayState.instance?.remove(currentCutscene);

    currentCutsceneIndex++;

    if (currentCutsceneIndex >= cutsceneList.length)
    {
      endQueue();

      return;
    }

    playCurrentCutscene();

    onCutsceneQueueCycle.dispatch();
  }

  public function onCutsceneQueueEnd(event:CutsceneQueueScriptEvent):Void
  {
    if (event.eventCanceled) return;

    if (ended) return;

    ended = true;

    final cutscene:Null<Cutscene> = (currentCutsceneIndex >= 0 && currentCutsceneIndex < cutsceneList.length) ? cutsceneList[currentCutsceneIndex] : null;

    if (cutscene != null)
    {
      cutscene.onCutsceneEnded.remove(cycleQueue);

      PlayState.instance?.remove(cutscene);

      if (cutscene.playing) cutscene.skipCutscene();
    }

    playing = false;

    if (onCutsceneQueueEnded != null) onCutsceneQueueEnded.dispatch();

    destroy();
  }

  public function onScriptEvent(event:ScriptEvent)
  {
  }

  public function onCreate(event:ScriptEvent)
  {
  }

  public function onDestroy(event:ScriptEvent)
  {
  }

  public function onUpdate(event:UpdateScriptEvent)
  {
  }

  public function destroy()
  {
    FlxDestroyUtil.destroy(onCutsceneQueueStarted);
    FlxDestroyUtil.destroy(onCutsceneQueueCycle);
    FlxDestroyUtil.destroy(onCutsceneQueueEnded);
  }
}
