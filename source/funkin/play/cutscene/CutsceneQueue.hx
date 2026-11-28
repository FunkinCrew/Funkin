package funkin.play.cutscene;

import flixel.FlxCamera;

class CutsceneQueue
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
   * Index of the currently played cutscene.
   */
  public var currentCutsceneIndex:Int = -1;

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
        result = Cutscene.queryAssets(cutsceneId, type);
      case CutsceneType.VIDEO:
        result = VideoCutscene.queryAssets(cutsceneId, type);
      case CutsceneType.CONVERSATION:
        result = ConversationRegistry.instance.queryAssets(type, cutsceneId);
    }

    return results;
  }

  public function new(id:String)
  {
    this.id = id;
  }

  /**
   *
   */
  public function startQueue():Void
  {
    if (cutsceneList.length == 0) return;

    onCutsceneQueueCycle();
  }

  /**
   * Queue the cutscene
   */
  public function queueCutscene(id:String,
    cutsceneType:CutsceneType = CutsceneType.CUSTOM,
    ?videoAsset:AssetPath):Void
  {
    var cutscene:Cutscene;

    switch (cutsceneType)
    {
      case CutsceneType.CUSTOM:
        cutscene = Cutscene.getScriptedCutscene(cutsceneId);
      case CutsceneType.VIDEO:
        cutscene = VideoCutscene.getScriptedCutscene(cutsceneId);

        if (cutscene == null && videoAsset != null)
        {
          cutscene = new VideoCutscene(id, videoAsset);
        }
      case CutsceneType.CONVERSATION:
        cutscene = ConversationRegistry.instance.fetchEntry(cutsceneId);
    }

    if (cutscene == null)
    {
      throw 'Cutscene Queue: Could not queue cutscene with id $id';
    }

    if (cutsceneType != CutsceneType.CUSTOM && PlayState.instance != null)
    {
      var targetCamera:FlxCamera = PlayState.instance.camCutscene;
      if (targetCamera != null)
      {
        cutscene.cameras = [targetCamera];
      }
    }
    cutscene.onCutsceneEnded.add(onCutsceneQueueCycle);
    cutscene.zIndex = 1000;
    cutsceneList.push(cutscene);
  }

  /**
   * Gets called when the current cutscene has ended.
   */
  function onCutsceneQueueCycle():Void
  {
    currentCutsceneIndex++;

    if (currentCutsceneIndex >= cutsceneList.length)
    {
      onCutsceneQueueEnded.dispatch();

      return;
    }

    final nextCutscene:Cutscene = cutsceneList[currentCutsceneIndex];

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(nextCutscene, event);
    event.finish();

    nextCutscene.startCutscene();
  }
}
